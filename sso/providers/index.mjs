// SSO provider plugin registry. A plugin module exports a fromEnv function
// returning { provider, redirectUris }; the provider itself implements
//   authorizeUrl({ redirectUri, state, codeChallenge, origin }) -> string
//   authenticate({ code, redirectUri, codeVerifier, origin })
//     -> Promise<{ user: { id, name, email, ... }, expiresIn?: seconds }>
// and may throw SsoUserError(message, status) for user-facing rejections.
// To add another SSO (OIDC, WeCom, ...), drop a module in this directory and
// register it below. auth.mjs, proxy.mjs and local.mjs need no changes.
import { feishuFromEnv } from './feishu.mjs';

const plugins = { feishu: feishuFromEnv };

export function ssoFromEnv(env = process.env, options = {}) {
  const name = (env.SSO_PROVIDER || 'feishu').trim();
  const fromEnv = plugins[name];
  if (!fromEnv) throw new Error(`Unknown SSO_PROVIDER "${name}". Available: ${Object.keys(plugins).join(', ')}`);
  return fromEnv(env, options);
}
