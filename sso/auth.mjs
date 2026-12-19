import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';

const SESSION_COOKIE = 'ryugi_session';
const LOGIN_TTL = 5 * 60 * 1000;
const SESSION_TTL = 8 * 60 * 60 * 1000;
const random = () => randomBytes(32).toString('base64url');
const hash = (value) => createHash('sha256').update(value).digest('base64url');

function cookies(req) {
  return Object.fromEntries((req.headers.cookie || '').split(';').map((part) => {
    const index = part.indexOf('=');
    return index < 0 ? ['', ''] : [part.slice(0, index).trim(), part.slice(index + 1).trim()];
  }));
}

function same(a, b) {
  return typeof a === 'string' && typeof b === 'string' &&
    a.length === b.length && timingSafeEqual(Buffer.from(a), Buffer.from(b));
}

export function cleanText(value, max = 200) {
  // eslint-disable-next-line no-control-regex -- Control-character sanitization is intentional.
  return typeof value === 'string' ? value.replaceAll(/[\x00-\x1F\x7F]/g, '').trim().slice(0, max) : '';
}

export function safeReturnTo(value) {
  /* eslint-disable no-control-regex -- Control-character rejection is intentional. */
  if (typeof value !== 'string' || !value.startsWith('/') || value.startsWith('//') ||
      /[\\\x00-\x20\x7F]/.test(value)) return '/';
  /* eslint-enable no-control-regex */
  const url = new URL(value, 'http://return.invalid');
  if (url.origin !== 'http://return.invalid' || url.pathname.startsWith('//') ||
      url.pathname.startsWith('/oauth/')) return '/';
  url.searchParams.delete('as');
  url.searchParams.delete('key');
  return url.pathname + url.search + url.hash;
}

// A provider plugin throws this for an expected, user-facing rejection (tenant
// not allowed, missing email, ...). The message must be a fixed local string:
// it is rendered into HTML and must never contain provider responses or secrets.
export class SsoUserError extends Error {
  constructor(message, status = 403) {
    super(message);
    this.name = 'SsoUserError';
    this.status = status;
  }
}

// Provider-agnostic OAuth 2.0 authorization-code core. The provider plugin
// (see providers/) supplies only:
//   id: string
//   displayName: string                  -> used in the built-in pages
//   authorizeUrl({ redirectUri, state, codeChallenge, origin }) -> string
//   authenticate({ code, redirectUri, codeVerifier, origin })
//     -> Promise<{ user: { id, name, email, ... }, expiresIn?: seconds }>
// Everything else (PKCE, one-time state, browser binding, sessions, content
// grants, same-origin enforcement) stays here and is shared by every provider.
export function createAuth({ provider, redirectUris, now = Date.now,
  logger = console, maxEntries = 10000, onSessionEnd = () => {} }) {
  if (!provider || typeof provider.authorizeUrl !== 'function' || typeof provider.authenticate !== 'function') {
    throw new Error('An SSO provider plugin must implement authorizeUrl() and authenticate()');
  }
  if (!redirectUris?.length) throw new Error('Missing SSO redirect URI configuration');
  const displayName = cleanText(provider.displayName) || 'SSO';
  const providerId = cleanText(provider.id) || 'unknown';
  const origins = new Map(redirectUris.map((value) => {
    const url = new URL(value);
    if (!['http:', 'https:'].includes(url.protocol) || url.pathname !== '/oauth/callback' ||
        url.search || url.hash || url.username || url.password) throw new Error('Invalid OAuth redirect URI');
    return [url.host, url.origin];
  }));
  const allowedOrigins = new Set(origins.values());
  const pending = new Map();
  const sessions = new Map();
  const contentSessions = new Map();
  function revoke(key) {
    const session = sessions.get(key);
    sessions.delete(key);
    if (session) {
      for (const token of session.contentGrants.values()) contentSessions.delete(token);
      onSessionEnd(session);
    }
  }

  function prune() {
    for (const [key, value] of pending) if (value.expires <= now()) pending.delete(key);
    for (const [key, value] of sessions) if (value.expires <= now()) revoke(key);
  }
  const timer = setInterval(prune, 60000);
  timer.unref();

  function originFor(req, { allowUpgradeFallback = false } = {}) {
    const byHost = origins.get(req.headers.host);
    if (byHost) return byHost;
    if (!allowUpgradeFallback) return undefined;
    const forwardedHost = String(req.headers['x-forwarded-host'] || '').split(',')[0].trim();
    if (forwardedHost && origins.has(forwardedHost)) return origins.get(forwardedHost);
    if (req.headers.origin && allowedOrigins.has(req.headers.origin)) return req.headers.origin;
    return undefined;
  }
  function cookie(name, value, seconds, origin, path = '/') {
    return `${name}=${value}; Path=${path}; HttpOnly; SameSite=Lax; Max-Age=${seconds}${origin.startsWith('https:') ? '; Secure' : ''}`;
  }
  function send(res, status, body, headers = {}) {
    res.writeHead(status, { 'cache-control': 'no-store', 'referrer-policy': 'no-referrer',
      'x-content-type-options': 'nosniff', ...headers });
    res.end(body);
  }
  function json(res, status, value, headers = {}) {
    send(res, status, JSON.stringify(value), { 'content-type': 'application/json; charset=utf-8', ...headers });
  }
  function redirect(res, location, setCookies = []) {
    send(res, 302, '', { location, ...(setCookies.length ? { 'set-cookie': setCookies } : {}) });
  }
  function failure(res, message, status = 400, setCookies = []) {
    // Only fixed local messages are rendered; provider responses never enter HTML or logs.
    send(res, status, `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${displayName} sign-in</title><body><h1>Unable to sign in</h1><p>${message}</p><p><a href="/oauth/login">Continue with ${displayName}</a></p></body></html>`, {
      'content-type': 'text/html; charset=utf-8',
      'content-security-policy': "default-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'",
      ...(setCookies.length ? { 'set-cookie': setCookies } : {}),
    });
  }
  function sessionFor(req, options) {
    const origin = originFor(req, options);
    const token = cookies(req)[SESSION_COOKIE];
    if (!origin || !token || !/^[\w-]{43}$/.test(token)) return null;
    const session = sessions.get(hash(token));
    if (!session || session.expires <= now() || session.origin !== origin) return null;
    return session;
  }
  function contentPath(session, upstreamPath) {
    const match = /^\/c\/(?!s_)([\w-]+)\/(.*)$/.exec(upstreamPath);
    if (!match || !session.contentGrants) return upstreamPath;
    const root = `/c/${match[1]}/`;
    let token = session.contentGrants.get(root);
    if (!token) {
      token = random();
      session.contentGrants.set(root, token);
      contentSessions.set(token, { sessionKey: session.key, root });
    }
    return `/c/s_${token}/${match[1]}/${match[2]}`;
  }
  function contentFor(req, path) {
    if (!['GET', 'HEAD'].includes(req.method)) return null;
    const match = /^\/c\/s_([\w-]{43})\/([\w-]+)\/(.*)$/.exec(path);
    if (!match) return null;
    const grant = contentSessions.get(match[1]);
    const session = sessions.get(grant?.sessionKey);
    if (!grant || grant.root !== `/c/${match[2]}/` || !session || session.expires <= now() ||
        session.origin !== originFor(req)) return null;
    return { session, upstreamPath: `/c/${match[2]}/${match[3]}` };
  }
  async function handle(req, res) {
    const origin = originFor(req);
    if (!origin) { json(res, 400, { error: 'unrecognized_host' }); return null; }
    const url = new URL(req.url, origin);
    const session = sessionFor(req);
    const isRead = req.method === 'GET' || req.method === 'HEAD';
    if (url.pathname === '/oauth/logged-out' && isRead) {
      send(res, 200, `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Signed out</title><body><h1>Signed out of Artideck</h1><p><a href="/oauth/login">Sign in with ${displayName}</a></p></body></html>`, {
        'content-type': 'text/html; charset=utf-8',
        'content-security-policy': "default-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'",
      });
      return null;
    }
    if (url.pathname === '/oauth/login') {
      if (req.method !== 'GET') { json(res, 405, { error: 'method_not_allowed' }); return null; }
      const returnTo = safeReturnTo(url.searchParams.get('return_to') || '/');
      if (session) { redirect(res, returnTo); return null; }
      prune();
      if (pending.size >= maxEntries) { failure(res, 'Too many sign-in attempts. Please try again later.', 503); return null; }
      const state = random();
      const binding = random();
      const verifier = random();
      const redirectUri = origin + '/oauth/callback';
      pending.set(state, { binding: hash(binding), verifier, origin, returnTo, expires: now() + LOGIN_TTL });
      const authorize = new URL(provider.authorizeUrl({ redirectUri, state, codeChallenge: hash(verifier), origin }));
      redirect(res, authorize.href, [cookie(`ryugi_oauth_${state}`, binding, LOGIN_TTL / 1000, origin, '/oauth/callback')]);
      return null;
    }
    if (url.pathname === '/oauth/callback') {
      if (req.method !== 'GET') { json(res, 405, { error: 'method_not_allowed' }); return null; }
      const state = url.searchParams.get('state') || '';
      const flow = pending.get(state);
      const binding = cookies(req)[`ryugi_oauth_${state}`];
      if (!flow || flow.expires <= now() || flow.origin !== origin || !binding || !same(flow.binding, hash(binding))) {
        failure(res, 'Your sign-in state is invalid or expired. Please try again.'); return null;
      }
      pending.delete(state); // Consume before network calls; callback replay cannot create another session.
      const clearFlow = cookie(`ryugi_oauth_${state}`, '', 0, origin, '/oauth/callback');
      if (url.searchParams.has('error')) { failure(res, `${displayName} authorization was cancelled. You can try again.`, 400, [clearFlow]); return null; }
      const code = url.searchParams.get('code');
      if (!code || code.length > 2048) { failure(res, 'A valid authorization code was not received. Please try again.', 400, [clearFlow]); return null; }
      try {
        const { user: identity, expiresIn } = await provider.authenticate({
          code, redirectUri: origin + '/oauth/callback', codeVerifier: flow.verifier, origin });
        const id = cleanText(identity?.id);
        const email = cleanText(identity?.email);
        if (!id) throw new Error('SSO provider returned no user id');
        // The SSO badge requires a stable email from every provider.
        // Plugins should raise a more specific SsoUserError
        // when they can explain how to fix it.
        if (!email) throw new SsoUserError('The identity provider did not return the required email address.');
        const user = { ...identity, id, email, name: cleanText(identity.name) || email };
        prune();
        if (sessions.size >= maxEntries) { failure(res, 'Too many active sessions. Please try again later.', 503, [clearFlow]); return null; }
        const sessionToken = random();
        const ttl = Math.floor(Math.min(SESSION_TTL / 1000,
          Number.isFinite(expiresIn) && expiresIn > 0 ? expiresIn : SESSION_TTL / 1000));
        const previous = cookies(req)[SESSION_COOKIE];
        if (previous) revoke(hash(previous));
        const sessionKey = hash(sessionToken);
        sessions.set(sessionKey, { key: sessionKey, user, origin, expires: now() + ttl * 1000, contentGrants: new Map() });
        redirect(res, flow.returnTo, [clearFlow, cookie(SESSION_COOKIE, sessionToken, ttl, origin), cookie('ryugi_user', '', 0, origin)]);
      } catch (error) {
        if (error instanceof SsoUserError) {
          failure(res, error.message, error.status, [clearFlow]);
          return null;
        }
        logger.error('SSO login failed', { provider: providerId, code: error.providerCode || 'provider_unavailable' });
        failure(res, `${displayName} sign-in is temporarily unavailable. Please try again later.`, 502, [clearFlow]);
      }
      return null;
    }
    // Reject cross-origin writes, even with a valid session or forged identity headers.
    if ((!isRead || req.headers.upgrade) && req.headers.origin !== origin) {
      json(res, 403, { error: 'same_origin_required' }); return null;
    }
    if (url.pathname === '/oauth/logout') {
      if (req.method !== 'POST') { json(res, 405, { error: 'method_not_allowed' }); return null; }
      const token = cookies(req)[SESSION_COOKIE];
      if (token) revoke(hash(token));
      json(res, 200, { ok: true }, { 'set-cookie': cookie(SESSION_COOKIE, '', 0, origin) });
      return null;
    }
    if (!session) {
      const interactive = req.method === 'GET' && !url.pathname.startsWith('/api/') &&
        !url.pathname.startsWith('/oauth/') && (req.headers.accept || '').includes('text/html');
      if (interactive) redirect(res, '/oauth/login?' + new URLSearchParams({ return_to: safeReturnTo(req.url) }));
      else json(res, 401, { error: 'login_required', login_url: '/oauth/login' });
      return null;
    }
    if (url.pathname === '/oauth/me') {
      if (!isRead) { json(res, 405, { error: 'method_not_allowed' }); return null; }
      json(res, 200, { user: session.user, expiresAt: session.expires });
      return null;
    }
    if (url.pathname.startsWith('/oauth/')) { json(res, 404, { error: 'not_found' }); return null; }
    return session.user;
  }
  return { provider, handle, sessionFor, contentFor, contentPath, originFor, close: () => {
    clearInterval(timer);
    for (const key of sessions.keys()) revoke(key);
  } };
}
