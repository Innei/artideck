import assert from 'node:assert/strict';
import { once } from 'node:events';
import fs from 'node:fs';
import { createServer } from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';

import { createAuth,SsoUserError } from '../../sso/auth.mjs';
import { feishuFromEnv } from '../../sso/providers/feishu.mjs';
import { ssoFromEnv } from '../../sso/providers/index.mjs';

function dummyProvider(overrides = {}) {
  return {
    id: 'dummy',
    displayName: 'Dummy IdP',
    calls: [],
    authorizeUrl({ redirectUri, state, codeChallenge }) {
      const url = new URL('https://idp.example.test/authorize');
      url.search = new URLSearchParams({ client_id: 'dummy-client', redirect_uri: redirectUri,
        state, code_challenge: codeChallenge, code_challenge_method: 'S256' }).toString();
      return url.href;
    },
    async authenticate({ code, redirectUri, codeVerifier }) {
      this.calls.push({ code, redirectUri, codeVerifier });
      return { user: { id: 'dummy:subject-1', name: 'Generic User', email: 'generic@example.test', sub: 'subject-1' },
        expiresIn: 3600 };
    },
    ...overrides,
  };
}

async function fixture(t, provider) {
  let auth;
  const server = createServer(async (req, res) => {
    const user = await auth.handle(req, res);
    if (user) { res.writeHead(200, { 'content-type': 'application/json' }); res.end(JSON.stringify({ user })); }
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const origin = `http://127.0.0.1:${server.address().port}`;
  auth = createAuth({ provider, redirectUris: [origin + '/oauth/callback'] });
  t.after(() => { auth.close(); server.close(); });
  const request = (path, init = {}) => fetch(origin + path, { redirect: 'manual', ...init });
  async function begin() {
    const response = await request('/oauth/login');
    return {
      response,
      state: new URL(response.headers.get('location')).searchParams.get('state'),
      binding: response.headers.getSetCookie()[0].split(';')[0],
    };
  }
  const callback = ({ state, binding }) => request('/oauth/callback?' + new URLSearchParams({ state, code: 'dummy-code' }),
    { headers: { cookie: binding } });
  return { origin, request, begin, callback };
}

test('a non-Feishu provider plugin runs the whole login flow through the shared core', async (t) => {
  const provider = dummyProvider();
  const f = await fixture(t, provider);
  const begin = await f.begin();
  assert.equal(begin.response.status, 302);
  const authorize = new URL(begin.response.headers.get('location'));
  assert.equal(authorize.origin + authorize.pathname, 'https://idp.example.test/authorize');
  assert.equal(authorize.searchParams.get('client_id'), 'dummy-client');
  assert.equal(authorize.searchParams.get('redirect_uri'), `${f.origin}/oauth/callback`);
  assert.equal(authorize.searchParams.get('code_challenge_method'), 'S256');
  assert.equal(authorize.searchParams.get('code_challenge').length, 43);

  const done = await f.callback(begin);
  assert.equal(done.status, 302);
  const session = done.headers.getSetCookie().find((value) => value.startsWith('ryugi_session=')).split(';')[0];
  assert.equal(provider.calls.length, 1);
  assert.equal(provider.calls[0].code, 'dummy-code');
  assert.equal(provider.calls[0].redirectUri, `${f.origin}/oauth/callback`);
  assert.equal(provider.calls[0].codeVerifier.length, 43);

  const me = await (await f.request('/oauth/me', { headers: { cookie: session } })).json();
  assert.equal(me.user.id, 'dummy:subject-1');
  assert.equal(me.user.email, 'generic@example.test');
  assert.equal(me.user.sub, 'subject-1', 'provider-specific claims are preserved');
  assert.ok(me.expiresAt > Date.now() + 3500 * 1000 && me.expiresAt <= Date.now() + 3600 * 1000,
    'the provider token lifetime caps the session');
  const api = await f.request('/api/artifacts', { headers: { cookie: session } });
  assert.equal(api.status, 200);
  assert.equal((await api.json()).user.name, 'Generic User');
});

test('a provider can reject a user with its own message and status', async (t) => {
  const provider = dummyProvider({ authenticate: async () => { throw new SsoUserError('该账号不在白名单内。', 403); } });
  const f = await fixture(t, provider);
  const response = await f.callback(await f.begin());
  assert.equal(response.status, 403);
  const body = await response.text();
  assert.match(body, /该账号不在白名单内。/);
  assert.match(body, /Dummy IdP/);
  assert.ok(!response.headers.getSetCookie().some((value) => /^ryugi_session=[\w-]{43}/.test(value)));
});

test('provider failures become a generic 502 without leaking provider details', async (t) => {
  const provider = dummyProvider({ authenticate: async () => {
    const error = new Error('token endpoint answered with super-secret-value');
    error.providerCode = 999;
    throw error;
  } });
  const f = await fixture(t, provider);
  const response = await f.callback(await f.begin());
  assert.equal(response.status, 502);
  const body = await response.text();
  assert.match(body, /Dummy IdP sign-in is temporarily unavailable/);
  assert.match(body, /<html lang="en">[\s\S]*Unable to sign in/);
  assert.doesNotMatch(body, /super-secret-value/);
});

test('createAuth validates the plugin interface and redirect URIs', () => {
  assert.throws(() => createAuth({ provider: {}, redirectUris: ['http://127.0.0.1:27319/oauth/callback'] }),
    /authorizeUrl\(\) and authenticate\(\)/);
  assert.throws(() => createAuth({ provider: dummyProvider(), redirectUris: [] }), /redirect URI/);
  assert.throws(() => createAuth({ provider: dummyProvider(), redirectUris: ['https://a.example/not-callback'] }),
    /Invalid OAuth redirect URI/);
});

test('ssoFromEnv uses generic OAuth configuration, redirect URIs and provider selection', () => {
  const fallback = ['http://127.0.0.1:27319/oauth/callback'];
  const selected = ssoFromEnv({ SSO_CLIENT_ID: 'cli_x', SSO_CLIENT_SECRET: 'secret' }, { defaultRedirectUris: fallback });
  assert.equal(selected.provider.id, 'feishu');
  assert.equal(selected.provider.displayName, '飞书');
  assert.deepEqual(selected.redirectUris, fallback);
  const explicit = ssoFromEnv({ SSO_PROVIDER: 'feishu', SSO_CLIENT_ID: 'cli_x', SSO_CLIENT_SECRET: 'secret',
    SSO_REDIRECT_URIS: ' https://a.example/oauth/callback, https://b.example/oauth/callback ' },
  { defaultRedirectUris: fallback });
  assert.deepEqual(explicit.redirectUris, ['https://a.example/oauth/callback', 'https://b.example/oauth/callback']);
  assert.throws(() => ssoFromEnv({ SSO_PROVIDER: 'wechat' }), /Unknown SSO_PROVIDER "wechat".*feishu/);
});

test('the Feishu plugin sends its own credentials, PKCE verifier and user token', async (t) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'feishu-plugin-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const secretFile = path.join(dir, 'secret');
  fs.writeFileSync(secretFile, 'file-secret\n', { mode: 0o600 });
  const calls = [];
  const { provider } = feishuFromEnv({ SSO_CLIENT_ID: 'cli_file', SSO_CLIENT_SECRET_FILE: secretFile }, {
    fetchImpl: async (url, init) => {
      calls.push({ url, init });
      return Response.json(url.endsWith('/token')
        ? { code: 0, access_token: 'file-token', expires_in: 7200 }
        : { code: 0, data: { name: '文件', email: 'file@example.test', open_id: 'ou_file', tenant_key: 'tenant_file' } });
    },
  });
  const authorize = new URL(provider.authorizeUrl({ redirectUri: 'http://127.0.0.1:27319/oauth/callback',
    state: 'state-1', codeChallenge: 'challenge-1' }));
  assert.equal(authorize.origin + authorize.pathname, 'https://accounts.feishu.cn/open-apis/authen/v1/authorize');
  assert.equal(authorize.searchParams.get('client_id'), 'cli_file');
  assert.equal(authorize.searchParams.get('scope'), 'contact:user.email:readonly');
  assert.equal(authorize.searchParams.get('code_challenge'), 'challenge-1');

  const result = await provider.authenticate({ code: 'code-1', redirectUri: 'http://127.0.0.1:27319/oauth/callback',
    codeVerifier: 'verifier-1' });
  const tokenBody = JSON.parse(calls[0].init.body);
  assert.equal(calls[0].url, 'https://open.feishu.cn/open-apis/authen/v2/oauth/token');
  assert.equal(tokenBody.grant_type, 'authorization_code');
  assert.equal(tokenBody.client_id, 'cli_file');
  assert.equal(tokenBody.client_secret, 'file-secret', 'the secret file content reaches the token exchange');
  assert.equal(tokenBody.code_verifier, 'verifier-1');
  assert.equal(calls[1].init.headers.authorization, 'Bearer file-token');
  assert.equal(result.expiresIn, 7200);
  assert.deepEqual(result.user, { id: 'feishu:tenant_file:ou_file', name: '文件', email: 'file@example.test',
    openId: 'ou_file', tenantKey: 'tenant_file' });
});
