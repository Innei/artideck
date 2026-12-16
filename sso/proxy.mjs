// SSO reverse proxy for a local Artideck web app (the adeck hub).
//   browser -> this proxy (OAuth login, session, same-origin checks) -> hub
// It is a standalone module: it does not involve or modify any agent sidecar.
// The hub itself is untouched and can stay on its own loopback port.
import { createHash } from "node:crypto";
import fs from "node:fs";
import http from "node:http";
import net from "node:net";
import os from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";

import { createAuth, safeReturnTo } from "./auth.mjs";
import { ssoFromEnv } from "./providers/index.mjs";

const WS_ACCEPT_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const IDENTITY_SCRIPT_PATH = "/__artideck_sso_identity.js";
const IDENTITY_SCRIPT = fs.readFileSync(new URL("./identity.js", import.meta.url), "utf8");
const DEFAULT_KEY_FILE = path.join(os.homedir(), ".artideck", "server", "key");

// The badge script is only served and injected by this proxy: a hub opened
// directly, without SSO, serves its original HTML and behaves exactly as before.
// Provider display names are data, not markup, and are escaped before injection.
function escapeHtmlAttribute(value) {
  return String(value).replaceAll(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[ch]);
}
function identityTag(auth) {
  return `<script src="${IDENTITY_SCRIPT_PATH}" data-sso-provider-name="${escapeHtmlAttribute(auth.provider.displayName || auth.provider.id)}"></script>`;
}

export function createProxy({ upstreamHost = "127.0.0.1", upstreamPort = 27319,
  upstreamOrigin, keyFile = DEFAULT_KEY_FILE, authOptions,
  trustProxyUpgradeHost = false, logUpgradeEvents = false, maxRewriteBytes = 16 * 1024 * 1024 }) {
  if (!Number.isSafeInteger(maxRewriteBytes) || maxRewriteBytes <= 0) {
    throw new TypeError("maxRewriteBytes must be a positive integer");
  }
  const UPSTREAM_HOST = upstreamHost;
  const UPSTREAM_PORT = upstreamPort;
  const internalUrl = upstreamOrigin ? new URL(upstreamOrigin) : null;
  const COOKIE_NAME = `ryugi_artifacts_${UPSTREAM_PORT}`;
  const auth = createAuth({ ...authOptions, onSessionEnd: (session) => {
    for (const close of session.connections || []) close();
  } });
  let cachedKey = "";
  let cachedMtime = -1;
  function readKey() {
    try {
      const st = fs.statSync(keyFile);
      if (st.mtimeMs !== cachedMtime) {
        cachedKey = fs.readFileSync(keyFile, "utf8").trim();
        cachedMtime = st.mtimeMs;
      }
    } catch { cachedKey = ""; cachedMtime = -1; }
    return cachedKey;
  }
  function upstreamHeaders(req, publicOrigin = auth.originFor(req)) {
    const headers = { ...req.headers };
    for (const name of Object.keys(headers)) {
      if (name.startsWith("x-ryugi-user") || name.startsWith("x-forwarded-") ||
          ["forwarded", "authorization", "cookie", "x-ryugi-cloud-token"].includes(name)) delete headers[name];
    }
    // The SSO proxy is the trust boundary: it has authenticated the session and
    // enforces same-origin writes and WebSocket upgrades itself. The hub's own
    // loopback protections would otherwise 403 the cross-site navigation that
    // ends an OAuth redirect chain (Sec-Fetch-Site: cross-site), and any link a
    // user opens from the provider's client. Reads carry no CSRF risk here, so a
    // cross-origin Origin header on a read is dropped instead of forwarded.
    // Judge the *client's* Origin, before the internal-origin rewrite below, and
    // never strip it from WebSocket upgrades: the hub still checks it there.
    const crossOriginRead = ["GET", "HEAD"].includes(req.method) && !req.headers.upgrade &&
      req.headers.origin && publicOrigin && req.headers.origin !== publicOrigin;
    // Public Host and Origin have already been checked by the SSO proxy.
    if (internalUrl) {
      headers.host = internalUrl.host;
      if (headers.origin && publicOrigin && headers.origin === publicOrigin) headers.origin = internalUrl.origin;
    }
    headers["sec-fetch-site"] = "same-origin";
    if (crossOriginRead) delete headers.origin;
    // Never forward browser session cookies or credentials to artifact content/backends.
    headers.cookie = `${COOKIE_NAME}=${readKey()}`;
    // Keep the hub's normal local comment attribution; do not invent an identity
    // header contract that the hub does not consume.
    return headers;
  }
const server = http.createServer((req, res) => {
  handleRequest(req, res).catch(() => {
    if (res.headersSent || res.destroyed) { res.destroy(); return; }
    res.writeHead(500);
    res.end("Authentication unavailable");
  });
});
async function handleRequest(req, res) {
  let urlObj;
  try { urlObj = new URL(req.url || "/", "http://proxy.internal"); }
  catch { res.writeHead(400); res.end("Bad request target"); return; }

  if (req.method === "GET" && urlObj.pathname === "/__health") {
    res.writeHead(readKey() ? 200 : 503, { "content-type": "application/json", "cache-control": "no-store" });
    res.end(JSON.stringify({ ok: Boolean(readKey()) }));
    return;
  }
  let user;
  const content = auth.contentFor(req, urlObj.pathname);
  try { user = content?.session.user || await auth.handle(req, res); }
  catch { res.writeHead(500); res.end("Authentication unavailable"); return; }
  if (!user) return;
  // Invalid scoped URLs must not fall through using a different browser session.
  if (urlObj.pathname.startsWith('/c/s_') && !content) {
    res.writeHead(401); res.end('Content session expired'); return;
  }
  // Served only to an authenticated session, like every other viewer asset.
  // The script itself holds no identity data: that comes from /oauth/me.
  if (req.method === "GET" && urlObj.pathname === IDENTITY_SCRIPT_PATH) {
    res.writeHead(200, { "content-type": "application/javascript; charset=utf-8", "cache-control": "no-store" });
    res.end(IDENTITY_SCRIPT);
    return;
  }
  const session = content?.session || auth.sessionFor(req);
  if (content) urlObj.pathname = content.upstreamPath;
  const scopePath = (pathname) => auth.contentPath(session, pathname);
  const scopeContent = (text) => text.replaceAll(
    /(?:[a-z][a-z0-9+.-]*:\/\/|https?:|mailto:|data:|\/\/)[^"'<>]*?\/c\/(?!s_)[\w-]+\/|(?<![^\s"'`(=])\/c\/(?!s_)[\w-]+\//gi,
    (match) => {
      // Absolute proxy URLs cannot be rebound to the hub's boardPort or a
      // content-origin <base> by viewer code.
      if (match.startsWith('/c/')) return session.origin + scopePath(match);
      let target;
      try { target = match.startsWith('//') ? new URL(match, session.origin) : new URL(match); }
      catch { return match; }
      // The hub serves sandboxed content from another port on the upstream host.
      // Bring only those trusted URLs back into the proxy; never rewrite external origins.
      const sameOrigin = target.origin === session.origin;
      const upstreamContent = !sameOrigin && ['http:', 'https:'].includes(target.protocol) &&
        target.hostname.toLowerCase() === upstreamHost.toLowerCase();
      if (!sameOrigin && !upstreamContent) return match;
      const scoped = scopePath(target.pathname);
      if (scoped === target.pathname) return match;
      // Use an absolute proxy URL because hub pages may set a content-origin base.
      if (upstreamContent) return session.origin + scoped;
      return (match.startsWith('//') ? `//${target.host}` : target.origin) + scoped;
    });
  // Also scope URLs supplied by live WebSocket updates before loading an opaque iframe.
  if (!content && urlObj.pathname.startsWith('/c/') && ['GET', 'HEAD'].includes(req.method)) {
    res.writeHead(302, { location: scopePath(urlObj.pathname) + urlObj.search, 'cache-control': 'no-store' });
    res.end(); return;
  }

  if (urlObj.searchParams.has("as") || urlObj.searchParams.has("key")) {
    urlObj.searchParams.delete("as");
    urlObj.searchParams.delete("key");
    if (req.method === "GET") {
      res.writeHead(302, { location: safeReturnTo(urlObj.pathname + urlObj.search), "cache-control": "no-store" });
      res.end();
      return;
    }
  }
  const headers = upstreamHeaders(req);

  // Viewer API responses carry contentBase; artifact HTML also embeds runtime URLs.
  delete headers["accept-encoding"];

  const upstreamReq = http.request(
    {
      hostname: UPSTREAM_HOST,
      port: UPSTREAM_PORT,
      path: urlObj.pathname + urlObj.search,
      method: req.method,
      headers,
    },
    (upstreamRes) => {
      const resHeaders = { ...upstreamRes.headers, "cache-control": "no-store", "referrer-policy": "no-referrer" };
      if (resHeaders["set-cookie"]) {
        const list = Array.isArray(resHeaders["set-cookie"])
          ? resHeaders["set-cookie"]
          : [resHeaders["set-cookie"]];
        const kept = list.filter((c) => !c.trim().startsWith(`${COOKIE_NAME}=`));
        if (kept.length) resHeaders["set-cookie"] = kept;
        else delete resHeaders["set-cookie"];
      }

      const contentType = String(resHeaders["content-type"] || "").toLowerCase();
      const rewriteContent = req.method === 'GET' && upstreamRes.statusCode === 200 &&
        !resHeaders['content-encoding'] && /^(?:application\/json|text\/html|text\/css|application\/javascript|text\/javascript)/.test(contentType);
      if (rewriteContent) {
        const chunks = [];
        let size = 0;
        let failed = false;
        const fail = (message) => {
          if (failed) return;
          failed = true;
          if (res.headersSent || res.destroyed) { res.destroy(); return; }
          res.writeHead(502, { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" });
          res.end(message);
        };
        upstreamRes.on("error", (err) => fail(`Upstream error: ${err.message}`));
        const declaredLength = Number(resHeaders["content-length"]);
        if (Number.isFinite(declaredLength) && declaredLength > maxRewriteBytes) {
          fail("Upstream response too large");
          upstreamRes.destroy();
          return;
        }
        upstreamRes.on("data", (chunk) => {
          if (failed) return;
          size += chunk.length;
          if (size > maxRewriteBytes) {
            fail("Upstream response too large");
            upstreamRes.destroy();
            return;
          }
          chunks.push(chunk);
        });
        upstreamRes.on("end", () => {
          if (failed) return;
          try {
            let html = Buffer.concat(chunks, size).toString("utf8");
            // Only the top-level viewer shell gets the badge. Sandboxed iframe
            // content is /c/ content and never receives it.
            if (!content && !urlObj.pathname.startsWith('/c/') && /^text\/html/.test(contentType)) {
              if (html.includes('<head>')) html = html.replace('<head>', `<head>${identityTag(auth)}`);
              else if (html.includes('<head ')) html = html.replace(/<head[^>]*>/, (tag) => `${tag}${identityTag(auth)}`);
            }
            const out = Buffer.from(scopeContent(html), "utf8");
            delete resHeaders["transfer-encoding"];
            delete resHeaders.etag;
            resHeaders["content-length"] = String(out.length);
            res.writeHead(200, resHeaders);
            res.end(out);
          } catch { fail("Upstream rewrite failed"); }
        });
        return;
      }

      res.writeHead(upstreamRes.statusCode || 502, resHeaders);
      upstreamRes.pipe(res);
    },
  );

  upstreamReq.on("error", (err) => {
    if (res.writableEnded || res.destroyed) return;
    if (!res.headersSent) {
      res.writeHead(502, { "content-type": "text/plain; charset=utf-8" });
    }
    res.end(`Upstream error: ${err.message}`);
  });

  req.on("aborted", () => upstreamReq.destroy());
  res.on("close", () => { if (!res.writableEnded) upstreamReq.destroy(); });
  req.pipe(upstreamReq);
}

function validWebSocketHandshake(req) {
  const key = typeof req.headers["sec-websocket-key"] === "string" ? req.headers["sec-websocket-key"].trim() : "";
  if (req.method !== "GET" || req.headers["sec-websocket-version"] !== "13" ||
      !/^[A-Z0-9+/]{22}==$/i.test(key)) return false;
  const decoded = Buffer.from(key, "base64");
  return decoded.length === 16 && decoded.toString("base64") === key;
}

function rejectUpgrade(req, clientSocket, statusCode) {
  if (validWebSocketHandshake(req)) {
    // Complete valid rejected handshakes locally so browser clients observe the
    // authentication close code instead of a generic handshake failure.
    const wsKey = req.headers["sec-websocket-key"].trim();
    const accept = createHash("sha1").update(wsKey + WS_ACCEPT_GUID).digest("base64");
    const closeCode = statusCode === 403 ? 4403 : 4401;
    const closeFrame = Buffer.from([0x88, 0x02, (closeCode >> 8) & 0xff, closeCode & 0xff]);
    clientSocket.write(
      `HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ${accept}\r\n\r\n`,
    );
    clientSocket.end(closeFrame);
    setTimeout(() => clientSocket.destroy(), 500).unref();
    return;
  }
  clientSocket.end(`HTTP/1.1 ${statusCode === 403 ? "403 Forbidden" : "401 Unauthorized"}\r\nConnection: close\r\nContent-Length: 0\r\n\r\n`);
}

const upgradedSockets = new Set();
function handleUpgrade(req, clientSocket, head) {
  const upgradeOptions = trustProxyUpgradeHost ? { allowUpgradeFallback: true } : undefined;
  const origin = auth.originFor(req, upgradeOptions);
  const url = new URL(req.url || "/", origin || "http://proxy.internal");
  const session = auth.sessionFor(req, upgradeOptions);
  const allowed = Boolean(session && origin && req.headers.origin === origin);
  if (logUpgradeEvents) {
    console.info(JSON.stringify({
      event: "ws_upgrade",
      decision: allowed ? "allow" : (session ? "reject_403" : "reject_401"),
      path: url.pathname.slice(0, 120),
    }));
  }
  if (!allowed) {
    rejectUpgrade(req, clientSocket, session ? 403 : 401);
    return;
  }
  url.searchParams.delete("key");
  url.searchParams.delete("as");
  const headers = upstreamHeaders(req, origin);
  const upstreamSocket = net.connect(UPSTREAM_PORT, UPSTREAM_HOST, () => {
    const lines = [`${req.method} ${url.pathname + url.search} HTTP/${req.httpVersion}`];
    for (const [name, value] of Object.entries(headers)) {
      if (value !== undefined) lines.push(`${name}: ${value}`);
    }
    upstreamSocket.write(`${lines.join("\r\n")}\r\n\r\n`);
    if (head?.length) upstreamSocket.write(head);
    upstreamSocket.pipe(clientSocket);
    clientSocket.pipe(upstreamSocket);
  });
  const cleanup = () => {
    clearTimeout(expiry);
    session.connections.delete(cleanup);
    clientSocket.destroy();
    upstreamSocket.destroy();
  };
  session.connections ||= new Set();
  session.connections.add(cleanup);
  const expiry = setTimeout(cleanup, Math.max(0, session.expires - Date.now()));
  expiry.unref();
  upstreamSocket.on("error", cleanup);
  clientSocket.on("error", cleanup);
  upstreamSocket.on("close", cleanup);
  clientSocket.on("close", cleanup);
}
server.on("upgrade", (req, clientSocket, head) => {
  upgradedSockets.add(clientSocket);
  clientSocket.once("close", () => upgradedSockets.delete(clientSocket));
  try { handleUpgrade(req, clientSocket, head); }
  catch { clientSocket.destroy(); }
});
const nativeClose = server.close.bind(server);
server.close = (callback) => {
  auth.close();
  for (const socket of upgradedSockets) socket.destroy();
  return nativeClose(callback);
};
server.on("close", () => auth.close());
return server;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const server = createProxy({
    upstreamHost: process.env.UPSTREAM_HOST || "127.0.0.1",
    upstreamPort: Number(process.env.UPSTREAM_PORT || 27319),
    keyFile: process.env.KEY_FILE || DEFAULT_KEY_FILE,
    authOptions: ssoFromEnv(process.env),
  });
  const listenPort = Number(process.env.LISTEN_PORT || 27319);
  // Loopback by default: exposing the workbench on 0.0.0.0 is an explicit choice.
  const listenHost = process.env.LISTEN_HOST || "127.0.0.1";
  server.listen(listenPort, listenHost, () => {
    console.info(`artideck SSO proxy listening on http://${listenHost}:${listenPort}`);
  });
}
