// Feishu SSO provider plugin. Everything Feishu-specific lives here:
// authorize/token/user-info endpoints, the email scope, tenant lock and the
// open_id/tenant_key identity mapping. auth.mjs knows nothing about Feishu.
import fs from 'node:fs';

import { cleanText,SsoUserError } from '../auth.mjs';

const AUTHORIZE_URL = 'https://accounts.feishu.cn/open-apis/authen/v1/authorize';
// Feishu v3 currently rejects valid confidential-client PKCE exchanges with
// 20049; v2 accepts the same RFC 7636 flow. Keep PKCE until the upstream bug is fixed.
// https://github.com/larksuite/oapi-sdk-go/issues/230
const TOKEN_URL = 'https://open.feishu.cn/open-apis/authen/v2/oauth/token';
const USER_INFO_URL = 'https://open.feishu.cn/open-apis/authen/v1/user_info';
const SCOPE = 'contact:user.email:readonly';

export function createFeishuProvider({ appId, appSecret, allowedTenantKey, fetchImpl = fetch }) {
  if (!appId || !appSecret) throw new Error('Missing Feishu SSO configuration: appId and appSecret are required');
  async function api(url, options) {
    const response = await fetchImpl(url, { ...options, signal: AbortSignal.timeout(15000), redirect: 'error' });
    const result = await response.json();
    if (!response.ok || result.code !== 0) {
      const error = new Error('Feishu API failed');
      error.providerCode = Number.isInteger(result.code) ? result.code : response.status;
      throw error;
    }
    return result;
  }
  return {
    id: 'feishu',
    displayName: '飞书',
    authorizeUrl({ redirectUri, state, codeChallenge }) {
      const url = new URL(AUTHORIZE_URL);
      url.search = new URLSearchParams({ client_id: appId, response_type: 'code',
        redirect_uri: redirectUri, scope: SCOPE, state,
        code_challenge: codeChallenge, code_challenge_method: 'S256' }).toString();
      return url.href;
    },
    async authenticate({ code, redirectUri, codeVerifier }) {
      const token = await api(TOKEN_URL, {
        method: 'POST', headers: { 'content-type': 'application/json; charset=utf-8' },
        body: JSON.stringify({ grant_type: 'authorization_code', client_id: appId,
          client_secret: appSecret, code, redirect_uri: redirectUri, code_verifier: codeVerifier }),
      });
      if (typeof token.access_token !== 'string' || !token.access_token ||
          !Number.isFinite(token.expires_in) || token.expires_in < 1) throw new Error('Invalid token response');
      const { data } = await api(USER_INFO_URL, {
        headers: { authorization: `Bearer ${token.access_token}` },
      });
      const openId = cleanText(data?.open_id);
      const tenantKey = cleanText(data?.tenant_key);
      if (!openId || !tenantKey) throw new Error('Missing Feishu identity');
      if (allowedTenantKey && tenantKey !== allowedTenantKey) {
        throw new SsoUserError('This Feishu tenant is not allowed to access Artideck.');
      }
      const email = cleanText(data?.email);
      if (!email) {
        throw new SsoUserError('Feishu did not return an email address. Publish the email-read permission and ensure the account has an email address.');
      }
      return {
        user: { id: `feishu:${tenantKey}:${openId}`, name: cleanText(data.name) || email, email, openId, tenantKey },
        expiresIn: token.expires_in,
      };
    },
  };
}

// Reads shared OAuth configuration from the environment and applies the
// Feishu-specific authorization settings. Returns the { provider, redirectUris }
// pair that createAuth()/createProxy() consume.
export function feishuFromEnv(env = process.env, { defaultRedirectUris, defaultSecretFile, fetchImpl } = {}) {
  const appId = env.SSO_CLIENT_ID?.trim();
  let appSecret = env.SSO_CLIENT_SECRET?.trim();
  const secretFile = env.SSO_CLIENT_SECRET_FILE?.trim() || (!appSecret ? defaultSecretFile : undefined);
  if (!appSecret && secretFile) {
    try {
      appSecret = fs.readFileSync(secretFile, 'utf8').trim();
    } catch {
      throw new Error(`Cannot read SSO_CLIENT_SECRET_FILE: ${secretFile}`);
    }
  }
  if (!appId || !appSecret) {
    throw new Error('Set SSO_CLIENT_ID and SSO_CLIENT_SECRET (or SSO_CLIENT_SECRET_FILE) to your OAuth client credentials');
  }
  const configured = (env.SSO_REDIRECT_URIS || '').split(',').map((value) => value.trim()).filter(Boolean);
  return {
    provider: createFeishuProvider({
      appId,
      appSecret,
      allowedTenantKey: env.FEISHU_ALLOWED_TENANT_KEY?.trim() || undefined,
      fetchImpl,
    }),
    redirectUris: configured.length ? configured : defaultRedirectUris,
  };
}
