import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { EventEmitter, once } from 'node:events';
import fs from 'node:fs';
import http from 'node:http';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';

import { hubArgs, resolveLocalConfig, startLocal } from '../../sso/local.mjs';

async function freePort() {
  const probe = net.createServer();
  await new Promise((resolve) => probe.listen(0, '127.0.0.1', resolve));
  const port = probe.address().port;
  await new Promise((resolve) => probe.close(resolve));
  return port;
}

function fakeHub() {
  const child = new EventEmitter();
  child.killed = false;
  child.kill = () => { child.killed = true; return true; };
  return child;
}

async function openWebSocket(origin, cookie) {
  const url = new URL(origin);
  const socket = net.connect(Number(url.port), url.hostname);
  await once(socket, 'connect');
  const key = Buffer.alloc(16, 7).toString('base64');
  socket.write(`GET /api/ws?key=must-not-leak HTTP/1.1\r\nHost: ${url.host}\r\n` +
    `Origin: ${origin}\r\nCookie: ${cookie}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n` +
    `Sec-WebSocket-Key: ${key}\r\nSec-WebSocket-Version: 13\r\n\r\n`);
  let headers = '';
  await new Promise((resolve, reject) => {
    const timeout = setTimeout(() => finish(reject, new Error('WebSocket handshake timed out')), 2000);
    const cleanup = () => {
      clearTimeout(timeout);
      socket.removeListener('data', onData);
      socket.removeListener('error', onError);
      socket.removeListener('close', onClose);
    };
    const finish = (callback, value) => {
      cleanup();
      callback(value);
    };
    const onData = (chunk) => {
      headers += chunk.toString('latin1');
      if (headers.includes('\r\n\r\n')) finish(resolve);
    };
    const onError = (error) => finish(reject, error);
    const onClose = () => finish(reject, new Error(`WebSocket closed during handshake: ${JSON.stringify(headers)}`));
    socket.on('data', onData);
    socket.once('error', onError);
    socket.once('close', onClose);
  });
  assert.match(headers, /^HTTP\/1\.1 101 /);
  return socket;
}

const credentials = { SSO_CLIENT_ID: 'cli_local_test', SSO_CLIENT_SECRET: 'local-test-secret' };

test('local config puts the SSO proxy on 27319 and the hub on 27320 with the Feishu callback', () => {
  const config = resolveLocalConfig(credentials);
  assert.equal(config.listenPort, 27319);
  assert.equal(config.upstreamPort, 27320);
  assert.equal(config.host, '127.0.0.1');
  assert.deepEqual(config.sso.redirectUris, ['http://127.0.0.1:27319/oauth/callback']);
  assert.equal(config.sso.provider.id, 'feishu');
  assert.equal(config.sso.provider.displayName, '飞书');
  const custom = resolveLocalConfig({ ...credentials, SSO_LISTEN_PORT: '8080',
    SSO_REDIRECT_URIS: 'http://127.0.0.1:8080/oauth/callback, https://team.example.com/oauth/callback',
    FEISHU_ALLOWED_TENANT_KEY: 'tenant_1', SSO_PROJECT_DIR: '/tmp/demo' });
  assert.deepEqual(custom.sso.redirectUris, ['http://127.0.0.1:8080/oauth/callback', 'https://team.example.com/oauth/callback']);
  assert.equal(custom.projectDir, '/tmp/demo');
});

test('local config requires credentials, a readable secret file and distinct valid ports', (t) => {
  assert.throws(() => resolveLocalConfig({}), /SSO_CLIENT_ID/);
  assert.throws(() => resolveLocalConfig({ SSO_CLIENT_ID: 'cli_x' }), /SSO_CLIENT_SECRET/);
  assert.throws(() => resolveLocalConfig({ ...credentials, SSO_UPSTREAM_PORT: '27319' }), /must differ/);
  assert.throws(() => resolveLocalConfig({ ...credentials, SSO_LISTEN_PORT: '0' }), /valid TCP port/);
  assert.throws(() => resolveLocalConfig({ ...credentials, SSO_PROVIDER: 'unknown' }), /Unknown SSO_PROVIDER/);
  assert.throws(() => resolveLocalConfig({ SSO_CLIENT_ID: 'cli_x', SSO_CLIENT_SECRET_FILE: '/nonexistent/secret' }),
    /SSO_CLIENT_SECRET_FILE/);
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'sso-local-')), 'secret');
  t.after(() => fs.rmSync(path.dirname(file), { recursive: true, force: true }));
  fs.writeFileSync(file, 'file-secret\n', { mode: 0o600 });
  const fromFile = resolveLocalConfig({ SSO_CLIENT_ID: 'cli_x', SSO_CLIENT_SECRET_FILE: file });
  assert.equal(fromFile.sso.provider.id, 'feishu');
  assert.deepEqual(fromFile.sso.redirectUris, ['http://127.0.0.1:27319/oauth/callback']);
});

test('the hub runs in the foreground on the internal port without opening a browser', () => {
  const config = resolveLocalConfig({ ...credentials, SSO_PROJECT_DIR: '/tmp/demo' });
  const args = hubArgs(config);
  assert.equal(args[0], 'start');
  for (const flag of ['--foreground', '--no-open', '--host', '--url-host', '--port', '--project-dir']) {
    assert.ok(args.includes(flag), `missing ${flag}`);
  }
  assert.equal(args[args.indexOf('--port') + 1], '27320');
  assert.equal(args[args.indexOf('--host') + 1], '127.0.0.1');
  assert.equal(args[args.indexOf('--project-dir') + 1], '/tmp/demo');
});

test('local mode gates the webapp with SSO and proxies the hub after login', async (t) => {
  const seen = [];
  const upstream = http.createServer((req, res) => {
    seen.push(req);
    // Same Fetch Metadata protection as the real 1.156 hub: cross-site
    // navigations are rejected with 403 Forbidden.
    if (req.headers['sec-fetch-site'] === 'cross-site') {
      res.writeHead(403, { 'content-type': 'text/plain' });
      res.end('Forbidden');
      return;
    }
    if (req.url === '/api/artifacts') {
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ project: 'demo', artifacts: [] }));
      return;
    }
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
    res.end('<html><head></head><body>hub ok</body></html>');
  });
  const upstreamUpgrades = new Set();
  upstream.on('upgrade', (req, socket) => {
    upstreamUpgrades.add(socket);
    socket.once('close', () => upstreamUpgrades.delete(socket));
    const accept = createHash('sha1')
      .update(`${req.headers['sec-websocket-key']}258EAFA5-E914-47DA-95CA-C5AB0DC85B11`)
      .digest('base64');
    socket.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\n' +
      `Connection: Upgrade\r\nSec-WebSocket-Accept: ${accept}\r\n\r\n`);
  });
  await new Promise((resolve) => upstream.listen(0, '127.0.0.1', resolve));
  t.after(() => {
    for (const socket of upstreamUpgrades) socket.destroy();
    upstream.closeAllConnections();
    return new Promise((resolve) => upstream.close(resolve));
  });
  const listenPort = await freePort();
  const child = fakeHub();
  const previousSecret = process.env.SSO_CLIENT_SECRET;
  process.env.SSO_CLIENT_SECRET = 'must-not-reach-hub';
  t.after(() => {
    if (previousSecret === undefined) delete process.env.SSO_CLIENT_SECRET;
    else process.env.SSO_CLIENT_SECRET = previousSecret;
  });
  const running = await startLocal(resolveLocalConfig({ ...credentials,
    SSO_LISTEN_PORT: String(listenPort), SSO_UPSTREAM_PORT: String(upstream.address().port) }, {
    fetchImpl: async (url) => Response.json(url.endsWith('/token')
      ? { code: 0, access_token: 'local-user-token', expires_in: 7200 }
      : { code: 0, data: { name: '本地测试', email: 'local@example.com', open_id: 'ou_local', tenant_key: 'tenant_local' } }),
  }), {
    spawnImpl: (bin, args, options) => {
      child.bin = bin;
      child.args = args;
      child.spawnOptions = options;
      return child;
    },
  });
  t.after(() => running.close());
  const origin = running.origin;
  assert.equal(origin, `http://127.0.0.1:${listenPort}`);
  assert.equal(child.bin, 'adeck');
  assert.equal('SSO_CLIENT_SECRET' in child.spawnOptions.env, false, 'the client secret is not inherited by the hub');
  const directHubChecks = seen.length;
  assert.ok(directHubChecks >= 1, 'startup verifies the hub identity directly');

  const anonymous = await fetch(`${origin}/`, { headers: { accept: 'text/html' }, redirect: 'manual' });
  assert.equal(anonymous.status, 302);
  assert.match(anonymous.headers.get('location'), /^\/oauth\/login\?return_to=/);
  const anonymousApi = await fetch(`${origin}/api/artifacts`);
  assert.equal(anonymousApi.status, 401);
  assert.equal(seen.length, directHubChecks, 'anonymous requests never reach the hub');

  const login = await fetch(`${origin}/oauth/login`, { redirect: 'manual' });
  const authorize = new URL(login.headers.get('location'));
  assert.equal(authorize.origin + authorize.pathname, 'https://accounts.feishu.cn/open-apis/authen/v1/authorize');
  assert.equal(authorize.searchParams.get('client_id'), 'cli_local_test');
  assert.equal(authorize.searchParams.get('redirect_uri'), `${origin}/oauth/callback`);
  assert.equal(authorize.searchParams.get('code_challenge_method'), 'S256');
  const state = authorize.searchParams.get('state');
  const binding = login.headers.getSetCookie()[0].split(';')[0];

  const callback = await fetch(`${origin}/oauth/callback?state=${state}&code=test-code`, {
    headers: { cookie: binding }, redirect: 'manual' });
  assert.equal(callback.status, 302);
  const session = callback.headers.getSetCookie().find((value) => value.startsWith('ryugi_session=')).split(';')[0];
  const page = await fetch(`${origin}/`, { headers: { cookie: session, accept: 'text/html' } });
  assert.equal(page.status, 200);
  const body = await page.text();
  assert.match(body, /hub ok/);
  // The browser keeps Sec-Fetch-Site: cross-site along the whole Feishu OAuth
  // redirect chain, including the landing navigation after /oauth/callback.
  const fromFeishu = await fetch(`${origin}/`, { headers: { cookie: session, accept: 'text/html',
    'sec-fetch-site': 'cross-site', 'sec-fetch-mode': 'navigate', 'sec-fetch-dest': 'document' } });
  assert.equal(fromFeishu.status, 200, 'the cross-site navigation ending Feishu SSO must not 403');
  assert.match(await fromFeishu.text(), /hub ok/);
  const me = await fetch(`${origin}/oauth/me`, { headers: { cookie: session } });
  assert.equal((await me.json()).user.email, 'local@example.com');
  assert.equal(seen.at(-1).headers['x-ryugi-user'], undefined);
  assert.doesNotMatch(String(seen.at(-1).headers.cookie || ''), /ryugi_session=/);

  const socket = await openWebSocket(origin, session);
  t.after(() => socket.destroy());
  const socketClosed = once(socket, 'close');
  let closeTimeout;
  try {
    await Promise.race([
      running.close(),
      new Promise((_, reject) => {
        closeTimeout = setTimeout(() => reject(new Error('running.close() hung with an active WebSocket')), 2000);
      }),
    ]);
    await socketClosed;
  } finally {
    clearTimeout(closeTimeout);
    socket.destroy();
  }
  assert.equal(child.killed, true, 'stopping local mode stops the hub it started');
});

test('an occupied callback port fails with an actionable error and stops the hub', async (t) => {
  const blocker = net.createServer();
  const listenPort = await freePort();
  await new Promise((resolve) => blocker.listen(listenPort, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve) => blocker.close(resolve)));
  const upstream = http.createServer((req, res) => {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ project: 'demo', artifacts: [] }));
  });
  await new Promise((resolve) => upstream.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve) => upstream.close(resolve)));
  const child = fakeHub();
  await assert.rejects(startLocal(resolveLocalConfig({ ...credentials,
    SSO_LISTEN_PORT: String(listenPort), SSO_UPSTREAM_PORT: String(upstream.address().port) }), {
    spawnImpl: () => child,
  }), /already in use/);
  assert.equal(child.killed, true);
});

test('a listening port that is not an Artideck hub is rejected instead of proxied', async (t) => {
  const notHub = http.createServer((req, res) => {
    res.writeHead(200, { 'content-type': 'text/html' });
    res.end('<html>some other service</html>');
  });
  await new Promise((resolve) => notHub.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve) => notHub.close(resolve)));
  const listenPort = await freePort();
  const child = fakeHub();
  await assert.rejects(startLocal(resolveLocalConfig({ ...credentials,
    SSO_LISTEN_PORT: String(listenPort), SSO_UPSTREAM_PORT: String(notHub.address().port) }), {
    spawnImpl: () => child,
  }), /not an Artideck hub/);
  assert.equal(child.killed, true);
});

test('a hub exit after startup closes the proxy instead of serving a foreign port', async (t) => {
  const upstream = http.createServer((req, res) => {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ project: 'demo', artifacts: [] }));
  });
  await new Promise((resolve) => upstream.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve) => upstream.close(resolve)));
  const listenPort = await freePort();
  const child = fakeHub();
  let exitCode;
  const running = await startLocal(resolveLocalConfig({ ...credentials,
    SSO_LISTEN_PORT: String(listenPort), SSO_UPSTREAM_PORT: String(upstream.address().port) }), {
    spawnImpl: () => child,
    onHubExit: (code) => { exitCode = code; },
  });
  t.after(() => running.close());
  assert.equal(running.server.listening, true);
  const closed = once(running.server, 'close');
  child.emit('exit', 137);
  await closed;
  assert.equal(exitCode, 137);
  assert.equal(running.server.listening, false);
  await assert.rejects(fetch(`${running.origin}/oauth/logged-out`));
});

test('a hub that exits before listening aborts startup', async () => {
  const child = fakeHub();
  const pending = startLocal(resolveLocalConfig({ ...credentials, SSO_UPSTREAM_PORT: '1' }), {
    spawnImpl: () => child,
    readyTimeoutMs: 2000,
  });
  child.emit('exit', 1);
  await assert.rejects(pending, /exited before becoming ready/);
  assert.equal(child.killed, true);
});

test('a hub spawn error rejects startup without an unhandled error or proxy', async () => {
  const child = fakeHub();
  const spawnError = Object.assign(new Error('spawn adeck ENOENT'), { code: 'ENOENT' });
  let proxyCreated = false;
  const pending = startLocal(resolveLocalConfig({ ...credentials, SSO_UPSTREAM_PORT: '1' }), {
    spawnImpl: () => child,
    proxyFactory: () => { proxyCreated = true; },
    readyTimeoutMs: 2000,
  });
  child.emit('error', spawnError);
  await assert.rejects(pending, (error) => error === spawnError);
  assert.equal(proxyCreated, false);
  assert.equal(child.killed, true);
});

test('a hub exit during identity verification rejects a foreign upstream and never creates a proxy', async (t) => {
  let verificationStarted;
  const started = new Promise((resolve) => { verificationStarted = resolve; });
  const foreign = http.createServer(() => {
    verificationStarted();
    // Deliberately leave the valid-looking verification response pending.
  });
  await new Promise((resolve) => foreign.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve) => foreign.close(resolve)));
  const child = fakeHub();
  let proxyCreated = false;
  const pending = startLocal(resolveLocalConfig({ ...credentials,
    SSO_UPSTREAM_PORT: String(foreign.address().port) }), {
    spawnImpl: () => child,
    proxyFactory: () => { proxyCreated = true; throw new Error('must not create proxy'); },
  });
  await started;
  child.emit('exit', 42);
  await assert.rejects(pending, /exited before becoming ready \(code 42\)/);
  assert.equal(proxyCreated, false);
  assert.equal(child.killed, true);
});

test('a hub exit between proxy creation and listen closes the partial proxy without listening', async (t) => {
  const upstream = http.createServer((req, res) => {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ project: 'demo', artifacts: [] }));
  });
  await new Promise((resolve) => upstream.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve) => upstream.close(resolve)));
  const child = fakeHub();
  let partialServer;
  let listenCalled = false;
  await assert.rejects(startLocal(resolveLocalConfig({ ...credentials,
    SSO_UPSTREAM_PORT: String(upstream.address().port) }), {
    spawnImpl: () => child,
    proxyFactory: () => {
      const server = http.createServer();
      partialServer = server;
      server.listen = () => { listenCalled = true; };
      child.emit('exit', 43);
      return server;
    },
  }), /exited before becoming ready \(code 43\)/);
  assert.equal(listenCalled, false);
  assert.equal(partialServer.listening, false);
  assert.equal(child.killed, true);
});

test('a hub exit in the listen callback rejects startup and leaves no listening proxy', async (t) => {
  const upstream = http.createServer((req, res) => {
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ project: 'demo', artifacts: [] }));
  });
  await new Promise((resolve) => upstream.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve) => upstream.close(resolve)));
  const listenPort = await freePort();
  const child = fakeHub();
  let partialServer;
  await assert.rejects(startLocal(resolveLocalConfig({ ...credentials,
    SSO_LISTEN_PORT: String(listenPort), SSO_UPSTREAM_PORT: String(upstream.address().port) }), {
    spawnImpl: () => child,
    proxyFactory: () => {
      const server = http.createServer();
      partialServer = server;
      const listen = server.listen.bind(server);
      server.listen = (port, host, callback) => listen(port, host, () => {
        callback();
        child.emit('exit', 44);
      });
      return server;
    },
  }), /exited before becoming ready \(code 44\)/);
  assert.equal(partialServer.listening, false);
  assert.equal(child.killed, true);
  await new Promise((resolve, reject) => {
    const socket = net.connect(listenPort, '127.0.0.1');
    socket.once('connect', () => {
      socket.destroy();
      reject(new Error('partial proxy is still accepting connections'));
    });
    socket.once('error', resolve);
  });
});
