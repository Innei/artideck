import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdtempSync, rmSync,writeFileSync } from 'node:fs';
import { createServer, request as httpRequest } from 'node:http';
import net from 'node:net';
import { tmpdir } from 'node:os';

import { createFeishuProvider } from '../../sso/providers/feishu.mjs';
import { createProxy } from '../../sso/proxy.mjs';

export async function setup(t, proxyOptions = {}, upstreamHandler) {
  const dir = mkdtempSync(tmpdir() + '/ryugi-sso-test-');
  writeFileSync(dir + '/key', 'internal-test-key');
  const received = [];
  const upstream = createServer((req, res) => {
    received.push({ path: req.url, headers: req.headers });
    if (upstreamHandler?.(req, res)) return;
    if (req.url === '/c/token/index.html') {
      res.writeHead(200, { 'content-type': 'text/html', 'content-security-policy': "sandbox allow-scripts allow-downloads" });
      res.end('<html><body>embedded content<img src="/c/token/image.svg"><a href="/c/token/sample.zip" download>download</a></body></html>');
    } else if (req.url === '/c/token/image.svg') {
      res.writeHead(200, { 'content-type': 'image/svg+xml' });
      res.end('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10" fill="red"/></svg>');
    } else if (req.url === '/c/token/sample.zip') {
      res.writeHead(req.headers.range ? 206 : 200, { 'content-type': 'application/octet-stream',
        'accept-ranges': 'bytes', ...(req.headers.range ? { 'content-range': 'bytes 0-3/4' } : {}) });
      res.end('PK12');
    } else if (req.url.startsWith('/api/')) {
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end(JSON.stringify(received.at(-1)));
    } else {
      res.writeHead(200, { 'content-type': 'text/html', 'set-cookie': `ryugi_artifacts_${upstream.address().port}=internal-test-key; HttpOnly` });
      res.end('<html><head></head><body><iframe sandbox="allow-scripts allow-downloads" src="/c/token/index.html"></iframe></body></html>');
    }
  });
  const wsPeers = new Set();
  upstream.on('upgrade', (req, socket) => {
    received.push({ path: req.url, headers: req.headers });
    wsPeers.add(socket);
    socket.on('error', () => {});
    socket.on('close', () => wsPeers.delete(socket));
    socket.write('HTTP/1.1 101 Switching Protocols\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n\r\n');
  });
  upstream.listen(0, '127.0.0.1');
  await once(upstream, 'listening');
  let origin;
  // Reserve and release an ephemeral address before configuring its fixed callback URI.
  const reservation = net.createServer().listen(0, '127.0.0.1');
  await once(reservation, 'listening');
  const port = reservation.address().port;
  await new Promise((resolve) => reservation.close(resolve));
  origin = `http://127.0.0.1:${port}`;
  const { authOptions: authOverrides, ...proxyOverrides } = proxyOptions;
  const proxy = createProxy({ upstreamHost: '127.0.0.1', upstreamPort: upstream.address().port, keyFile: dir + '/key',
    authOptions: {
      provider: createFeishuProvider({ appId: 'cli_test', appSecret: 'test-secret',
        fetchImpl: async (url) => Response.json(url.endsWith('/token')
          ? { code: 0, access_token: 'test-token', expires_in: 7200 }
          : { code: 0, data: { name: '张三', email: 'zhangsan@example.com', open_id: 'ou_test', tenant_key: 'tenant_test' } }) }),
      redirectUris: [origin + '/oauth/callback'],
      ...authOverrides,
    },
    ...proxyOverrides,
  });
  proxy.listen(port, '127.0.0.1');
  await once(proxy, 'listening');
  const shutdown = () => {
    proxy.closeAllConnections(); proxy.close();
    for (const peer of wsPeers) peer.destroy();
    upstream.closeAllConnections(); upstream.close();
    rmSync(dir, { force: true, recursive: true });
  };
  t?.after(shutdown);
  const request = (path, init = {}) => fetch(origin + path, { redirect: 'manual', ...init });
  const rawRequest = (path, init = {}) => new Promise((resolve, reject) => {
    const req = httpRequest({ host: '127.0.0.1', port, path, method: init.method,
      headers: { host: `127.0.0.1:${port}`, ...init.headers } }, (res) => {
      const chunks = [];
      res.on('data', (chunk) => chunks.push(chunk));
      res.on('end', () => {
        const headers = new Headers();
        for (let i = 0; i < res.rawHeaders.length; i += 2) headers.append(res.rawHeaders[i], res.rawHeaders[i + 1]);
        resolve(new Response(Buffer.concat(chunks), { status: res.statusCode, headers }));
      });
    });
    req.on('error', reject);
    req.end(init.body);
  });
  async function login() {
    const begin = await request('/oauth/login');
    const cookie = begin.headers.getSetCookie()[0].split(';')[0];
    const state = new URL(begin.headers.get('location')).searchParams.get('state');
    const end = await request('/oauth/callback?' + new URLSearchParams({ state, code: 'test-code' }), { headers: { cookie } });
    assert.equal(end.status, 302);
    return end.headers.getSetCookie().find((c) => c.startsWith('ryugi_session=')).split(';')[0];
  }
  async function upgrade(headers = {}, { host = `127.0.0.1:${port}`, path = '/ws' } = {}) {
    const socket = net.connect(port, '127.0.0.1');
    socket.on('error', () => {});
    await once(socket, 'connect');
    socket.write(`GET ${path} HTTP/1.1\r\nHost: ${host}\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n${Object.entries(headers).map(([k,v]) => `${k}: ${v}\r\n`).join('')}\r\n`);
    const data = await new Promise((resolve, reject) => {
      socket.once('data', resolve);
      socket.once('close', () => resolve(null));
      socket.once('error', reject);
    });
    return { socket, status: data ? data.toString().split('\r\n')[0] : '', raw: data || Buffer.alloc(0) };
  }
  return { proxy, upstream, request, rawRequest, login, upgrade, received, origin,
    upstreamOrigin: `http://127.0.0.1:${upstream.address().port}`, shutdown };
}
