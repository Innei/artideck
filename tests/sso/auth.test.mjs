import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import { createServer, request as httpRequest } from 'node:http';
import { test } from 'node:test';

import { createAuth, safeReturnTo } from '../../sso/auth.mjs';
import { createFeishuProvider } from '../../sso/providers/feishu.mjs';

const origin = 'http://127.0.0.1:27319';
const host = '127.0.0.1:27319';
const info = { name: '张三', email: 'zhangsan@example.com', open_id: 'ou_test', tenant_key: 'tenant_test' };

async function fixture(t, options = {}) {
  let clock = 100000;
  const calls = [];
  const logs = [];
  const auth = createAuth({
    provider: createFeishuProvider({ appId: 'cli_test', appSecret: 'test-secret',
      allowedTenantKey: options.allowedTenantKey,
      fetchImpl: async (url, init) => {
        calls.push({ url, ...init });
        if (options.providerError) return Response.json({ code: 20002, msg: 'secret must not leak' }, { status: 400 });
        return Response.json(url.endsWith('/token')
          ? { code: 0, access_token: 'test-user-token', expires_in: 7200 }
          : { code: 0, data: { ...info, ...options.user } });
      } }),
    redirectUris: [origin + '/oauth/callback', 'http://10.199.192.169:27319/oauth/callback'],
    now: () => clock,
    logger: { error: (...args) => logs.push(args) },
  });
  const server = createServer(async (req, res) => {
    try {
      const user = await auth.handle(req, res);
      if (user) { res.writeHead(200, { 'content-type': 'application/json' }); res.end(JSON.stringify({ user })); }
    } catch (error) { res.writeHead(500); res.end(error.message); }
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => { auth.close(); server.closeAllConnections(); server.close(); });
  const base = `http://127.0.0.1:${server.address().port}`;
  const request = (path, init = {}) => new Promise((resolve, reject) => {
    const req = httpRequest(base + path, { ...init, headers: { host, ...init.headers } }, (res) => {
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
  async function start(returnTo = '/document/example?tab=comments') {
    const response = await request('/oauth/login?' + new URLSearchParams({ return_to: returnTo }));
    assert.equal(response.status, 302);
    const location = new URL(response.headers.get('location'));
    const cookie = response.headers.getSetCookie()[0].split(';')[0];
    return { location, cookie, state: location.searchParams.get('state') };
  }
  async function finish(flow, extra = {}) {
    return request('/oauth/callback?' + new URLSearchParams({ state: flow.state, code: 'valid-code', ...extra }), {
      headers: { cookie: flow.cookie },
    });
  }
  async function login() {
    const flow = await start();
    const response = await finish(flow);
    assert.equal(response.status, 302);
    return response.headers.getSetCookie().find((c) => c.startsWith('ryugi_session=')).split(';')[0];
  }
  return { auth, request, start, finish, login, calls, logs, advance: (n) => { clock += n; } };
}

test('pages redirect, APIs refuse anonymous and legacy forged identity', async (t) => {
  const f = await fixture(t);
  const page = await f.request('/document/example?as=forged', { headers: { accept: 'text/html' } });
  assert.equal(page.status, 302);
  assert.equal(new URL(page.headers.get('location'), origin).searchParams.get('return_to'), '/document/example');
  for (const path of ['/api/artifacts', '/c/token/download.zip', '/oauth/me']) {
    const response = await f.request(path, { headers: { cookie: 'ryugi_user=Admin; ryugi_session=fake',
      'x-ryugi-user': 'Admin', 'x-forwarded-user': 'Admin' } });
    assert.equal(response.status, 401);
  }
});

test('OAuth binds PKCE and browser state, returns verified identity without tokens', async (t) => {
  const f = await fixture(t);
  const flow = await f.start();
  assert.equal(flow.location.origin, 'https://accounts.feishu.cn');
  assert.equal(flow.location.searchParams.get('scope'), 'contact:user.email:readonly');
  assert.equal(flow.location.searchParams.get('redirect_uri'), origin + '/oauth/callback');
  assert.equal(flow.location.searchParams.get('code_challenge_method'), 'S256');
  const response = await f.finish(flow);
  assert.equal(response.status, 302);
  assert.equal(response.headers.get('location'), '/document/example?tab=comments');
  const sessionCookie = response.headers.getSetCookie().find((c) => c.startsWith('ryugi_session='));
  assert.match(sessionCookie, /HttpOnly; SameSite=Lax; Max-Age=7200/);
  assert.doesNotMatch(sessionCookie, /zhangsan|ou_test|test-user-token|test-secret/);
  const tokenRequest = JSON.parse(f.calls[0].body);
  assert.equal(tokenRequest.client_secret, 'test-secret');
  assert.equal(tokenRequest.redirect_uri, origin + '/oauth/callback');
  assert.equal(createHash('sha256').update(tokenRequest.code_verifier).digest('base64url'), flow.location.searchParams.get('code_challenge'));
  assert.equal(f.calls[1].headers.authorization, 'Bearer test-user-token');
  const me = await f.request('/oauth/me', { headers: { cookie: sessionCookie.split(';')[0] } });
  assert.equal(me.status, 200);
  const result = await me.json();
  assert.equal(result.user.id, 'feishu:tenant_test:ou_test');
  assert.equal(result.user.email, info.email);
  assert.equal(result.user.name, info.name);
  assert.doesNotMatch(JSON.stringify(result), /test-user-token|test-secret/);
  assert.equal((await f.finish(flow)).status, 400);
  assert.equal(f.calls.length, 2);
});

test('missing, mismatched, expired and other-host login states cannot be exchanged', async (t) => {
  const f = await fixture(t);
  const flow = await f.start();
  const path = '/oauth/callback?' + new URLSearchParams({ state: flow.state, code: 'valid-code' });
  assert.equal((await f.request(path)).status, 400);
  assert.equal((await f.request(path, { headers: { cookie: flow.cookie + 'wrong' } })).status, 400);
  assert.equal((await f.request(path, { headers: { host: '10.199.192.169:27319', cookie: flow.cookie } })).status, 400);
  f.advance(300001);
  assert.equal((await f.finish(flow)).status, 400);
  assert.equal(f.calls.length, 0);
});

test('login tabs have independent binding cookies and reject user cancellation', async (t) => {
  const f = await fixture(t);
  const a = await f.start();
  const b = await f.start();
  assert.notEqual(a.cookie.split('=')[0], b.cookie.split('=')[0]);
  assert.equal((await f.finish(a, { error: 'access_denied' })).status, 400);
  assert.equal((await f.finish(b)).status, 302);
  assert.equal((await f.finish(a)).status, 400);
});

test('same-origin writes, logout revocation, host binding and expiry', async (t) => {
  const f = await fixture(t);
  const cookie = await f.login();
  assert.equal((await f.request('/api/artifacts', { headers: { cookie } })).status, 200);
  assert.equal((await f.request('/api/comments', { method: 'POST', headers: { cookie, origin: 'http://evil.test' } })).status, 403);
  assert.equal((await f.request('/api/comments', { method: 'POST', headers: { cookie, origin } })).status, 200);
  assert.equal((await f.request('/oauth/me', { headers: { cookie, host: 'evil.test' } })).status, 400);
  assert.equal((await f.request('/oauth/me', { headers: { cookie, host: '10.199.192.169:27319' } })).status, 401);
  assert.equal((await f.request('/oauth/logout', { headers: { cookie } })).status, 405);
  assert.equal((await f.request('/oauth/logout', { method: 'POST', headers: { cookie, origin } })).status, 200);
  const loggedOut = await f.request('/oauth/logged-out');
  assert.match(await loggedOut.text(), /<html lang="en">[\s\S]*Signed out of Artideck/);
  assert.equal((await f.request('/oauth/me', { headers: { cookie } })).status, 401);
  const second = await f.login();
  f.advance(7200001);
  assert.equal((await f.request('/oauth/me', { headers: { cookie: second } })).status, 401);
});

test('missing email and provider failures never create a session or leak secrets', async (t) => {
  const missing = await fixture(t, { user: { email: '' } });
  const denied = await missing.finish(await missing.start());
  assert.equal(denied.status, 403);
  assert.match(await denied.text(), /did not return an email address/);
  assert.ok(!denied.headers.getSetCookie().some((c) => c.startsWith('ryugi_session=')));
  const broken = await fixture(t, { providerError: true });
  const response = await broken.finish(await broken.start());
  assert.equal(response.status, 502);
  assert.doesNotMatch(await response.text(), /secret must not leak|test-secret/);
  assert.equal(JSON.stringify(broken.logs), '[["SSO login failed",{"provider":"feishu","code":20002}]]');
});

test('a configured tenant blocks other Feishu tenants without starting a session', async (t) => {
  const denied = await fixture(t, { allowedTenantKey: 'tenant_other' });
  const response = await denied.finish(await denied.start());
  assert.equal(response.status, 403);
  assert.ok(!response.headers.getSetCookie().some((c) => c.startsWith('ryugi_session=')));
  const allowed = await fixture(t, { allowedTenantKey: info.tenant_key });
  await allowed.login();
});

test('return locations cannot redirect outside the site or restart OAuth', () => {
  for (const bad of ['https://evil.test', '//evil.test', '/\\evil.test', '/\nevil.test', '/oauth/logout', '/a/../oauth/login',
    '/a/..//evil.test', '/a/%2e%2e//evil.test']) {
    assert.equal(safeReturnTo(bad), '/');
  }
  assert.equal(safeReturnTo('/html/example?key=secret&as=Admin&view=one'), '/html/example?view=one');
});

test('login redirects validate normalized ordinary and encoded dot segments', async (t) => {
  const f = await fixture(t);
  for (const returnTo of ['/a/..//evil.test', '/a/%2e%2e//evil.test']) {
    const response = await f.finish(await f.start(returnTo));
    assert.equal(response.status, 302);
    assert.equal(response.headers.get('location'), '/');
  }
});
