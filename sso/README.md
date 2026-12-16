# SSO for a local Artideck web app

An optional, provider-pluggable SSO reverse proxy that sits in front of a local
Artideck hub (`adeck`). It gives the web app a real login with your identity
provider and displays that identity in the SSO-only badge. The hub keeps its
normal local comment attribution; the proxy does not change comment authors.

```text
browser -> sso proxy (OAuth login, session, same-origin checks) -> adeck hub
```

This is a standalone module. It does not change the hub, the viewer, or any agent
integration/sidecar, and nothing here is required for normal local use.

Ships with a **Feishu** provider plugin. Other providers can be added without
touching the core (see below).

## Configuration

All providers use the same OAuth client settings:

| Variable | Purpose |
| --- | --- |
| `SSO_PROVIDER` | Registered provider to use; defaults to `feishu` |
| `SSO_CLIENT_ID` | OAuth client ID |
| `SSO_CLIENT_SECRET` | OAuth client secret; prefer the file setting for local use |
| `SSO_CLIENT_SECRET_FILE` | File containing the client secret, used when `SSO_CLIENT_SECRET` is unset |
| `SSO_REDIRECT_URIS` | Comma-separated allowlist of OAuth callback URLs |

Switching between registered providers requires only `SSO_PROVIDER`, the matching
client credentials and any provider-specific authorization settings. Adding a new
provider still requires a provider module and registration as described below.

## Quick start (Feishu)

1. In the Feishu developer console, create an enterprise app with the **web app**
   capability, grant it `contact:user.email:readonly`, publish the version and
   make sure your test account is in the app's availability scope.
2. Add the redirect URL `http://127.0.0.1:27319/oauth/callback`.
3. Run the local launcher, which starts a hub on an internal loopback port and
   the SSO proxy on 27319:

```bash
SSO_CLIENT_ID=<your app id> \
SSO_CLIENT_SECRET_FILE=<path to a 0600 file with the app secret> \
node sso/local.mjs --project-dir /path/to/your/project
```

`SSO_CLIENT_SECRET` also works instead of the file. Never put the secret in a
file that is committed.

Open <http://127.0.0.1:27319/>: you are redirected to Feishu, authorized, and land
back in the artifact library. `/oauth/me` returns the verified identity,
`POST /oauth/logout` signs out. `Ctrl+C` stops both the proxy and the hub it
started.

### Identity badge, only on the SSO path

When you arrive through the proxy, the viewer gets a small badge in the
bottom-left corner: the signed-in user, their email on hover, a **Sign out**
button, and an expired state once the session ends (API 401 or the WebSocket
closing with the proxy's 4401 code). If you open the hub directly instead, its
HTML is served completely untouched — no script, no badge, no behavior change.

- The proxy injects `<script src="/__artideck_sso_identity.js" data-sso-provider-name="…">`
  only into the top-level viewer HTML. Sandboxed `/c/...` iframe content never
  receives it. The hub's own `script-src 'self'` CSP already allows the script.
- The script route requires a session too (anonymous requests get 401), like any
  other viewer asset. It contains no identity data and is `no-store`; the
  identity itself always comes from `/oauth/me`.
- Wording comes from the plugin's `displayName`; the value is HTML-escaped, and
  `identity.js` itself contains no provider-specific code.

### Local launcher settings

| Variable | Default | Purpose |
| --- | --- | --- |
| `SSO_PROVIDER` | `feishu` | Which registered provider plugin to use |
| `SSO_LISTEN_PORT` | `27319` | Proxy port; must match the provider's redirect URL |
| `SSO_UPSTREAM_PORT` | `27320` | Internal hub port; must differ from the proxy port |
| `SSO_PROJECT_DIR` | cwd | Project whose artifacts are served |
| `SSO_REDIRECT_URIS` | `http://127.0.0.1:27319/oauth/callback` | Comma-separated allowed callbacks |
| `FEISHU_ALLOWED_TENANT_KEY` | unset | Optional provider-specific Feishu tenant lock |
| `SSO_KEY_FILE` | `~/.artideck/server/key` | Hub key used for the upstream cookie |
| `ADECK_BIN` | `adeck` | Hub executable |

The launcher refuses to start when the callback port is taken, verifies that the
upstream port really is an Artideck hub, and closes the proxy if the hub exits.
Responses with status >= 400 are logged as `[sso] <status> <method> <path>` —
never with query strings or cookies.

### Running the proxy yourself

```bash
SSO_CLIENT_ID=... SSO_CLIENT_SECRET=... SSO_REDIRECT_URIS=https://team.example.com/oauth/callback \
UPSTREAM_HOST=127.0.0.1 UPSTREAM_PORT=27320 LISTEN_HOST=127.0.0.1 LISTEN_PORT=27319 \
node sso/proxy.mjs
```

`LISTEN_HOST` defaults to loopback. Binding `0.0.0.0` is an explicit choice; use
HTTPS in front when you expose it beyond your machine. Public deployments must
apply per-client rate limiting at a trusted edge, including login and WebSocket
requests; this local-first module does not infer client IPs from proxy headers.

`createProxy({ maxRewriteBytes })` bounds buffered HTML, CSS, JavaScript and JSON
rewrites. The default is `16 * 1024 * 1024` (16 MiB). An oversized buffered
response fails with 502 before rewritten output is sent; smaller responses keep
their existing rewriting and identity injection behavior.

## Provider plugins

The core in `auth.mjs` owns PKCE S256, one-time state, browser binding, sessions,
sandboxed content grants and same-origin enforcement. A provider only turns an
authorization code into a normalized identity:

```js
{
  id: 'feishu',                 // used in logs
  displayName: 'Feishu',        // used in the built-in login/logout/error pages
  authorizeUrl({ redirectUri, state, codeChallenge, origin }) -> string,
  authenticate({ code, redirectUri, codeVerifier, origin })
    -> Promise<{ user: { id, name, email, ... }, expiresIn?: seconds }>
}
```

- Throw `SsoUserError(message, status)` for an expected, user-facing rejection
  (tenant not allowed, missing email, ...). The message must be a fixed local
  string: it is rendered into HTML and must not contain provider responses.
- Any other error becomes a generic 502. Logs carry only the provider id and an
  error code, never the provider response or your secret.
- `user.id` and `user.email` are required for the session identity; `name` falls
  back to the email. `expiresIn` caps the session lifetime at the provider token
  lifetime.
- To add a provider, create `sso/providers/<name>.mjs` exporting
  `<name>FromEnv(env, { defaultRedirectUris, ... })` returning
  `{ provider, redirectUris }`, and register it in `sso/providers/index.mjs`.
  `auth.mjs`, `proxy.mjs` and `local.mjs` stay unchanged.

## Security model

- Only explicitly configured redirect URIs are accepted; `X-Forwarded-Host` is
  never trusted for the browser flow.
- PKCE S256, one-time state and a browser-binding cookie protect the login.
- Sessions are in-memory only, capped at 8 hours and at the provider token
  lifetime; OAuth access/refresh tokens are never persisted.
- The session cookie is `HttpOnly; SameSite=Lax` (`Secure` on HTTPS origins) and
  is stripped before proxying, as are client-supplied identity headers.
- Artifact content is served through session-scoped, read-only `/c/s_<grant>/...`
  URLs for sandboxed iframes, revoked on logout/expiry.
- Writes and WebSocket upgrades require a same-origin `Origin`. The proxy then
  normalizes `Sec-Fetch-Site` to `same-origin` for authenticated requests: an
  OAuth redirect chain is cross-site, and the hub would otherwise reject the
  landing navigation with 403. Cross-origin `Origin` on reads is dropped, except
  for WebSocket upgrades.
- Cookies set by the hub for its own key are not leaked back to the browser.

Note on embedding: if you load the web app inside a provider client's iframe,
`SameSite=Lax` cookies are not sent cross-site. That deployment needs HTTPS and a
deliberate cookie/CSP policy; plain-HTTP loopback is only supported in a normal
browser.

## Tests

```bash
node --test tests/sso/*.test.mjs   # or tests/sso/run-tests.sh
```

The suite covers core OAuth flows, the provider plugin contract (including a
non-Feishu dummy provider), generic environment and secret-file configuration,
proxy routing/content grants/WebSocket rules, bounded response rewriting, the
cross-site landing regression, and local launcher startup/shutdown behavior.
Provider HTTP calls are mocked; no Feishu credentials are needed.
