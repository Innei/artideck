import assert from 'node:assert/strict';
import { once } from 'node:events';
import { test } from 'node:test';

import { createProxy } from '../../sso/proxy.mjs';
import { setup } from './proxy-fixture.mjs';

const wsKey = Buffer.alloc(16, 7).toString('base64');
const validUpgrade = { 'Sec-WebSocket-Key': wsKey, 'Sec-WebSocket-Version': '13' };

async function readAll(socket, initial) {
  const chunks = [initial];
  for await (const chunk of socket) chunks.push(chunk);
  const buf = Buffer.concat(chunks);
  const sep = buf.indexOf('\r\n\r\n');
  return { head: buf.subarray(0, sep).toString('utf8'), body: buf.subarray(sep + 4) };
}

test('proxy protects routes, strips client identity and credentials, and preserves content', async (t) => {
  const f = await setup(t);
  assert.equal((await f.request('/__health')).status, 200);
  assert.equal((await f.request('/c/token/sample.zip')).status, 401);
  assert.equal((await f.request('/api/artifacts')).status, 401);
  const cookie = await f.login();
  const headers = { cookie: cookie + '; ryugi_user=forged; ryugi_artifacts_27319=forged',
    'x-ryugi-user': 'forged', 'x-forwarded-user': 'forged', authorization: 'Bearer forged',
    'x-ryugi-cloud-token': 'forged' };
  const response = await f.request('/api/example', { headers });
  const forwarded = await response.json();
  assert.equal(forwarded.headers['x-ryugi-user'], undefined);
  assert.equal(forwarded.headers.cookie, `ryugi_artifacts_${f.upstream.address().port}=internal-test-key`);
  for (const field of ['x-forwarded-user', 'authorization', 'x-ryugi-cloud-token']) assert.equal(forwarded.headers[field], undefined);
  const html = await f.request('/', { headers: { ...headers, accept: 'text/html' } });
  assert.equal(html.headers.get('set-cookie'), null);
  const htmlText = await html.text();
  assert.match(htmlText, /<iframe sandbox="allow-scripts allow-downloads"/);
  // The viewer shell gets the identity badge with the provider display name.
  assert.match(htmlText, /<script src="\/__artideck_sso_identity.js" data-sso-provider-name="飞书"><\/script>/);
  // The identity script itself is served by the proxy, but only to a session.
  assert.equal((await f.request('/__artideck_sso_identity.js')).status, 401, 'anonymous badge script request must be 401');
  const script = await f.request('/__artideck_sso_identity.js', { headers });
  assert.equal(script.status, 200);
  assert.match(String(script.headers.get('content-type')), /application\/javascript/);
  assert.match(await script.text(), /__artideckSsoIdentityLoaded/);
  assert.equal((await f.request('/?as=forged&key=forged', { headers })).headers.get('location'), '/');
  const downloadRedirect = await f.request('/c/token/sample.zip', { headers });
  const download = await f.request(downloadRedirect.headers.get('location'), { headers: { range: 'bytes=0-3' } });
  assert.equal(download.status, 206);
  assert.equal(await download.text(), 'PK12');
  assert.equal(download.headers.get('accept-ranges'), 'bytes');
  const contentRedirect = await f.request('/c/token/index.html', { headers });
  const content = await f.request(contentRedirect.headers.get('location'), { headers: { accept: 'text/html' } });
  assert.equal(content.status, 200);
  // Sandboxed iframe content never receives the badge.
  assert.doesNotMatch(await content.text(), /__artideck_sso_identity/);
  // A hub opened directly, without the SSO proxy, is completely untouched.
  const direct = await fetch(`${f.upstreamOrigin}/`, { headers: { accept: 'text/html' } });
  assert.equal(direct.status, 200);
  assert.doesNotMatch(await direct.text(), /__artideck_sso_identity/);
});

test('cross-site Feishu navigations are same-origin upstream, while cross-origin writes stay blocked', async (t) => {
  const f = await setup(t);
  const anonymous = await f.request('/', { headers: { accept: 'text/html', 'sec-fetch-site': 'cross-site' } });
  assert.equal(anonymous.status, 302);
  assert.match(anonymous.headers.get('location'), /^\/oauth\/login/);
  const cookie = await f.login();
  // The whole OAuth redirect chain keeps Sec-Fetch-Site: cross-site, including
  // the landing navigation after /oauth/callback.
  const navigation = await f.request('/', { headers: { cookie, accept: 'text/html',
    'sec-fetch-site': 'cross-site', 'sec-fetch-mode': 'navigate', 'sec-fetch-dest': 'document' } });
  assert.equal(navigation.status, 200);
  const echo = await f.request('/api/example', { headers: { cookie,
    'sec-fetch-site': 'cross-site', origin: 'https://accounts.feishu.cn' } });
  const forwarded = await echo.json();
  assert.equal(forwarded.headers['sec-fetch-site'], 'same-origin');
  assert.equal(forwarded.headers.origin, undefined, 'a cross-origin Origin on a read is not forwarded');
  const sameOrigin = await f.request('/api/example', { headers: { cookie, origin: f.origin, 'sec-fetch-site': 'same-origin' } });
  assert.equal((await sameOrigin.json()).headers.origin, f.origin, 'same-origin reads keep their Origin');
  const write = await f.request('/api/example', { method: 'POST',
    headers: { cookie, origin: 'https://evil.test', 'sec-fetch-site': 'cross-site' } });
  assert.equal(write.status, 403, 'cross-origin writes are still rejected at the proxy');
});

test('WebSocket requires login and same origin, and logout closes active connections', async (t) => {
  const f = await setup(t);
  const anon = await f.upgrade({ Origin: f.origin });
  assert.match(anon.status, /401/); anon.socket.destroy();
  const cookie = await f.login();
  const cross = await f.upgrade({ Origin: 'http://evil.test', Cookie: cookie });
  assert.match(cross.status, /403/); cross.socket.destroy();
  const live = await f.upgrade({ Origin: f.origin, Cookie: cookie, 'X-Ryugi-User': 'forged' });
  assert.match(live.status, /101/);
  assert.equal(f.received.at(-1).headers['x-ryugi-user'], undefined);
  const closed = once(live.socket, 'close');
  assert.equal((await f.request('/oauth/logout', { method: 'POST', headers: { origin: f.origin, cookie } })).status, 200);
  await closed;
  const after = await f.upgrade({ Origin: f.origin, Cookie: cookie });
  assert.match(after.status, /401/); after.socket.destroy();
});

test('sandbox file capabilities are read-only, separate from session cookies and revoked at logout', async (t) => {
  const f = await setup(t);
  const cookie = await f.login();
  const response = await f.request('/', { headers: { cookie, accept: 'text/html' } });
  const source = (await response.text()).match(/src="([^"]*\/c\/s_[^"]+)"/)[1];
  const scopedUrl = new URL(source, f.origin);
  assert.equal(scopedUrl.origin, f.origin);
  const path = scopedUrl.pathname + scopedUrl.search;
  assert.ok(!path.includes(cookie.split('=')[1]));
  const content = await f.request(path); // Sandboxed requests deliberately have no Cookie.
  assert.equal(content.status, 200);
  const imageSource = (await content.text()).match(/src="([^"]+)"/)[1];
  const imageUrl = new URL(imageSource, f.origin);
  assert.equal(imageUrl.origin, f.origin);
  const image = imageUrl.pathname + imageUrl.search;
  assert.equal((await f.request(image)).status, 200);
  assert.equal((await f.request(image, { method: 'POST', headers: { origin: f.origin } })).status, 401);
  assert.notEqual((await f.request(path.replace('/token/index.html', '/../api/artifacts'))).status, 200);
  assert.equal((await f.request('/oauth/me', { headers: { cookie: `ryugi_session=${path.split('/')[2].slice(2)}` } })).status, 401);
  await f.request('/oauth/logout', { method: 'POST', headers: { origin: f.origin, cookie } });
  assert.equal((await f.request(path)).status, 401);
  assert.equal((await f.request(image)).status, 401);
});

test('cloud WebSocket mode accepts proxy-rewritten Host and rejects via close frames without dialing upstream', async (t) => {
  const f = await setup(t, {
    upstreamOrigin: 'http://127.0.0.1:27319',
    trustProxyUpgradeHost: true,
  });
  const anon = await f.upgrade({ Origin: f.origin, 'Sec-WebSocket-Key': wsKey, 'Sec-WebSocket-Version': '13' }, { host: '9.104.101.235:8080' });
  const anonRes = await readAll(anon.socket, anon.raw);
  assert.match(anonRes.head, /^HTTP\/1\.1 101 Switching Protocols/);
  assert.equal(anonRes.body.readUInt8(0), 0x88);
  assert.equal(anonRes.body.readUInt8(1), 0x02);
  assert.equal(anonRes.body.readUInt16BE(2), 4401);
  assert.equal(f.received.length, 0);

  const cookie = await f.login();
  const cross = await f.upgrade({ Origin: 'http://evil.test', Cookie: cookie, 'Sec-WebSocket-Key': wsKey, 'Sec-WebSocket-Version': '13' });
  const crossRes = await readAll(cross.socket, cross.raw);
  assert.match(crossRes.head, /^HTTP\/1\.1 101 Switching Protocols/);
  assert.equal(crossRes.body.readUInt16BE(2), 4403);
  assert.equal(f.received.length, 0);

  const crossPodHost = await f.upgrade({ Origin: 'http://evil.test', Cookie: cookie, 'Sec-WebSocket-Key': wsKey, 'Sec-WebSocket-Version': '13' }, { host: '9.104.101.235:8080' });
  const crossPodRes = await readAll(crossPodHost.socket, crossPodHost.raw);
  assert.match(crossPodRes.head, /^HTTP\/1\.1 101 Switching Protocols/);
  assert.equal(crossPodRes.body.readUInt16BE(2), 4401);
  assert.equal(f.received.length, 0);

  const live = await f.upgrade({ Origin: f.origin, Cookie: cookie, 'Sec-WebSocket-Key': wsKey, 'Sec-WebSocket-Version': '13' }, { host: '9.104.101.235:8080' });
  assert.match(live.status, /101/);
  assert.equal(f.received.length, 1);
  assert.equal(f.received[0].headers.host, '127.0.0.1:27319');
  assert.equal(f.received[0].headers.origin, 'http://127.0.0.1:27319');
  assert.equal(f.received[0].headers['x-ryugi-user'], undefined);
  live.socket.destroy();
});

test('content grants are bound to exact roots and never leak into external URLs', async (t) => {
  const externalPayloads = [
    'https://evil.test/c/one/external',
    '//evil.test/c/one/external',
    'http://127.0.0.1.evil.test/c/one/lookalike',
    'https:/evil.test/c/one/x',
    'https:evil.test/c/one/x',
    'mailto:/c/one/x',
    'data:text/html,/c/one/x',
  ];
  const f = await setup(t, {}, (req, res) => {
    if (!['/c/one/index.html', '/c/two/index.html'].includes(req.url)) return false;
    const publicOrigin = `http://${req.headers.host}`;
    res.writeHead(200, { 'content-type': 'text/html', 'content-security-policy': 'sandbox allow-scripts allow-downloads' });
    res.end(externalPayloads.map((payload, index) => `<a id="external-${index}" href="${payload}">external</a>`).join('') +
      `<a id="same" href="${publicOrigin}/c/one/same">same</a>` +
      '<a id="upstream" href="http://127.0.0.1:27329/c/one/upstream">upstream content</a>' +
      '<a id="upstream-protocol" href="//127.0.0.1:27329/c/one/protocol">upstream content</a>' +
      '<a id="root" href="/c/one/root">root</a>' +
      '<script>const jsURL = "/c/one/js"; const json = {"contentBase":"/c/one/json","boardPath":"/c/one/live","boardPort":27329};</script>' +
      '<style>.asset { background: url(/c/one/css); }</style>');
    return true;
  });
  const cookie = await f.login();
  const firstRedirect = await f.request('/c/one/index.html', { headers: { cookie } });
  const secondRedirect = await f.request('/c/two/index.html', { headers: { cookie } });
  const firstPath = firstRedirect.headers.get('location');
  const secondPath = secondRedirect.headers.get('location');
  assert.notEqual(firstPath.split('/')[2], secondPath.split('/')[2]);
  const beforeReplay = f.received.length;
  assert.equal((await f.request(firstPath.replace('/one/', '/two/'))).status, 401);
  assert.equal(f.received.length, beforeReplay, 'a cross-root replay must not reach upstream');
  assert.equal((await f.request(secondPath)).status, 200);

  const content = await f.request(firstPath);
  assert.equal(content.status, 200);
  const text = await content.text();
  for (const payload of externalPayloads) assert.ok(text.includes(`href="${payload}"`), `unchanged external URL: ${payload}`);
  const grantRoot = firstPath.slice(0, firstPath.lastIndexOf('/') + 1);
  assert.ok(text.includes(`href="${f.origin}${grantRoot}same"`));
  assert.ok(text.includes(`href="${f.origin}${grantRoot}upstream"`));
  assert.ok(text.includes(`href="${f.origin}${grantRoot}protocol"`));
  assert.ok(text.includes(`href="${f.origin}${grantRoot}root"`));
  assert.ok(text.includes(`const jsURL = "${f.origin}${grantRoot}js";`));
  assert.ok(text.includes(`"contentBase":"${f.origin}${grantRoot}json"`));
  assert.ok(text.includes(`"boardPath":"${f.origin}${grantRoot}live","boardPort":27329`));
  assert.ok(text.includes(`url(${f.origin}${grantRoot}css)`));
});

test('key and credential redirects reject normalized scheme-relative paths', async (t) => {
  const f = await setup(t);
  const cookie = await f.login();
  for (const path of ['/a/..//evil.test?key=secret', '/a/%2e%2e//evil.test?key=secret']) {
    const response = await f.rawRequest(path, { headers: { cookie } });
    assert.equal(response.status, 302);
    assert.equal(response.headers.get('location'), '/');
  }
});

test('malformed HTTP and upgrade targets fail safely without stopping the proxy', async (t) => {
  const f = await setup(t);
  const cookie = await f.login();
  const malformed = await f.rawRequest('http://[::1', { headers: { cookie } });
  assert.equal(malformed.status, 400);
  const beforeUpgrade = f.received.length;
  const upgrade = await f.upgrade({ Origin: f.origin, Cookie: cookie, ...validUpgrade }, { path: 'http://[::1' });
  assert.equal(upgrade.raw.length, 0);
  assert.equal(f.received.length, beforeUpgrade);
  assert.equal((await f.request('/__health')).status, 200);
  assert.equal((await f.request('/api/example', { headers: { cookie } })).status, 200);
});

test('WebSocket logs contain only the pathname and no credentials', async (t) => {
  const f = await setup(t, { logUpgradeEvents: true });
  const logs = [];
  const originalInfo = console.info;
  try {
    console.info = (...args) => logs.push(args.join(' '));
    const attempt = await f.upgrade({ Origin: f.origin, ...validUpgrade },
      { path: '/ws?key=supersecret&as=Admin&token=querysecret&cookie=cookievalue' });
    const result = await readAll(attempt.socket, attempt.raw);
    assert.equal(result.body.readUInt16BE(2), 4401);
  } finally { console.info = originalInfo; }
  assert.equal(logs.length, 1);
  assert.equal(JSON.parse(logs[0]).path, '/ws');
  assert.doesNotMatch(logs[0], /supersecret|querysecret|cookievalue|key|token|cookie/i);
});

test('valid rejected WebSockets expose close codes and expired sessions never dial upstream', async (t) => {
  let clock = Date.now();
  const f = await setup(t, { authOptions: { now: () => clock } });
  const browser = new WebSocket(f.origin.replace(/^http/, 'ws') + '/ws');
  const close = await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('WebSocket close timed out')), 2000);
    browser.addEventListener('error', () => {});
    browser.addEventListener('close', (event) => { clearTimeout(timer); resolve(event); }, { once: true });
  });
  assert.equal(close.code, 4401);
  const cookie = await f.login();
  const cross = await f.upgrade({ Origin: 'http://evil.test', Cookie: cookie, ...validUpgrade });
  const crossResult = await readAll(cross.socket, cross.raw);
  assert.equal(crossResult.body.readUInt16BE(2), 4403);
  assert.equal(f.received.length, 0);

  clock += 7200001;
  const expired = await f.upgrade({ Origin: f.origin, Cookie: cookie, ...validUpgrade });
  const expiredResult = await readAll(expired.socket, expired.raw);
  assert.equal(expiredResult.body.readUInt16BE(2), 4401);
  assert.equal(f.received.length, 0);
});

test('server.close destroys active upgraded sockets before waiting for close', async (t) => {
  const f = await setup(t);
  const cookie = await f.login();
  const live = await f.upgrade({ Origin: f.origin, Cookie: cookie, ...validUpgrade });
  assert.match(live.status, /101/);
  const closed = once(live.socket, 'close');
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('proxy close timed out')), 2000);
    f.proxy.close(() => { clearTimeout(timer); resolve(); });
  });
  await closed;
});

test('response rewrite limit must be a positive integer', () => {
  for (const maxRewriteBytes of [Number.NaN, Number.POSITIVE_INFINITY, 0, -1, 1.5]) {
    assert.throws(() => createProxy({ maxRewriteBytes }), /maxRewriteBytes must be a positive integer/);
  }
});

test('response rewriting is bounded and oversized responses produce no partial output', async (t) => {
  const f = await setup(t, { maxRewriteBytes: 12 }, (req, res) => {
    if (req.url === '/c/token/exact') {
      res.writeHead(200, { 'content-type': 'text/css', 'content-length': '12' });
      res.end('x'.repeat(12));
      return true;
    }
    if (req.url === '/c/token/over') {
      res.writeHead(200, { 'content-type': 'text/css', 'content-length': '13' });
      res.end('x'.repeat(13));
      return true;
    }
    if (req.url === '/c/token/streamed') {
      res.writeHead(200, { 'content-type': 'text/css' });
      res.write('x'.repeat(8));
      res.end('y'.repeat(8));
      return true;
    }
    return false;
  });
  const cookie = await f.login();
  async function content(path) {
    const redirect = await f.request(path, { headers: { cookie } });
    assert.equal(redirect.status, 302);
    return f.request(redirect.headers.get('location'));
  }
  const exact = await content('/c/token/exact');
  assert.equal(exact.status, 200);
  assert.equal(await exact.text(), 'x'.repeat(12));
  for (const path of ['/c/token/over', '/c/token/streamed']) {
    const response = await content(path);
    assert.equal(response.status, 502);
    assert.equal(await response.text(), 'Upstream response too large');
  }
});
