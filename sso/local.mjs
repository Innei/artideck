#!/usr/bin/env node
// Local SSO mode for the Artideck webapp. No Antigravity involved:
//   browser -> SSO proxy (default 127.0.0.1:27319) -> Artideck hub (default 127.0.0.1:27320)
// The hub stays on its own loopback port; only the proxy performs /oauth/callback.
import { spawn } from "node:child_process";
import net from "node:net";
import os from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";

import { ssoFromEnv } from "./providers/index.mjs";
import { createProxy } from "./proxy.mjs";

function validPort(value, name) {
  const port = Number(value);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error(`${name} must be a valid TCP port`);
  return port;
}

export function resolveLocalConfig(env = process.env, { fetchImpl } = {}) {
  const listenPort = validPort(env.SSO_LISTEN_PORT || 27319, "SSO_LISTEN_PORT");
  const upstreamPort = validPort(env.SSO_UPSTREAM_PORT || 27320, "SSO_UPSTREAM_PORT");
  if (listenPort === upstreamPort) {
    throw new Error("SSO_LISTEN_PORT and SSO_UPSTREAM_PORT must differ: the SSO proxy and the Artideck hub cannot share a port");
  }
  const host = env.SSO_LISTEN_HOST || "127.0.0.1";
  // The provider plugin owns its own credentials; local mode only supplies the
  // default callback derived from the listen address.
  const sso = ssoFromEnv(env, {
    defaultRedirectUris: [`http://${host}:${listenPort}/oauth/callback`],
    fetchImpl,
  });
  return {
    listenPort,
    upstreamPort,
    host,
    sso,
    projectDir: env.SSO_PROJECT_DIR || process.cwd(),
    keyFile: env.SSO_KEY_FILE || path.join(
      env.RYUGI_SERVER_HOME || path.join(os.homedir(), ".artideck", "server"), "key"),
    adeckBin: env.ADECK_BIN || "adeck",
  };
}

export function hubArgs(config) {
  return ["start", "--foreground", "--no-open", "--host", "127.0.0.1", "--url-host", "127.0.0.1",
    "--port", String(config.upstreamPort), "--project-dir", config.projectDir];
}

function waitForPort(port, timeoutMs, signal) {
  const deadline = Date.now() + timeoutMs;
  return new Promise((resolve, reject) => {
    let settled = false;
    let socket;
    let retry;
    const cleanup = () => {
      clearTimeout(retry);
      signal.removeEventListener("abort", onAbort);
      socket?.destroy();
      socket = undefined;
    };
    const finish = (callback, value) => {
      if (settled) return;
      settled = true;
      cleanup();
      callback(value);
    };
    const onAbort = () => finish(reject, signal.reason);
    const probe = () => {
      if (settled) return;
      const attempt = net.connect(port, "127.0.0.1");
      socket = attempt;
      const onConnect = () => {
        attempt.removeListener("error", onError);
        finish(resolve);
      };
      const onError = () => {
        attempt.removeListener("connect", onConnect);
        attempt.destroy();
        if (socket === attempt) socket = undefined;
        if (settled) return;
        if (Date.now() >= deadline) {
          finish(reject, new Error(`Artideck hub did not start on 127.0.0.1:${port} within ${timeoutMs}ms`));
        } else {
          retry = setTimeout(probe, 200);
          retry.unref();
        }
      };
      attempt.once("connect", onConnect);
      attempt.once("error", onError);
    };
    signal.addEventListener("abort", onAbort, { once: true });
    if (signal.aborted) onAbort();
    else probe();
  });
}

async function verifyHub(port, signal) {
  // A bare TCP connect is not enough: the port could belong to an unrelated
  // process while our own hub already exited. The loopback hub answers this
  // route without a key.
  const response = await fetch(`http://127.0.0.1:${port}/api/artifacts`, {
    signal: AbortSignal.any([signal, AbortSignal.timeout(5000)]),
  });
  const data = await response.json().catch(() => null);
  if (!response.ok || typeof data?.project !== "string" || !Array.isArray(data?.artifacts)) {
    throw new Error("unexpected response");
  }
  return data;
}

function listenForProxy(server, port, host, signal) {
  return new Promise((resolve, reject) => {
    let settled = false;
    const cleanup = () => {
      signal.removeEventListener("abort", onAbort);
      server.removeListener("error", onError);
      server.removeListener("close", onClose);
    };
    const onError = (error) => {
      if (settled) cleanup();
      else {
        settled = true;
        cleanup();
        reject(error);
      }
    };
    const onClose = () => {
      if (settled) cleanup();
    };
    const onAbort = () => {
      if (settled) return;
      settled = true;
      signal.removeEventListener("abort", onAbort);
      reject(signal.reason);
      // Keep the error/close handlers until listen settles or close completes,
      // so a late listen error cannot become an uncaught EventEmitter error.
    };
    server.once("error", onError);
    server.once("close", onClose);
    signal.addEventListener("abort", onAbort, { once: true });
    if (signal.aborted) {
      onAbort();
      return;
    }
    server.listen(port, host, () => {
      if (settled) {
        cleanup();
        return;
      }
      settled = true;
      cleanup();
      resolve();
    });
  });
}

export async function startLocal(config, options = {}) {
  const { spawnImpl = spawn, proxyFactory = createProxy, readyTimeoutMs = 30000, onHubExit } = options;
  const hubEnv = { ...process.env, RYUGI_NO_UPDATE_CHECK: "1" };
  // The hub never needs the OAuth client secret; do not leak it into its environment.
  delete hubEnv.SSO_CLIENT_SECRET;
  const hub = spawnImpl(config.adeckBin, hubArgs(config), {
    stdio: ["ignore", "inherit", "inherit"],
    env: hubEnv,
  });
  const startupController = new AbortController();
  let rejectStartupFailure;
  const startupFailure = new Promise((_, reject) => { rejectStartupFailure = reject; });
  let server;
  let closePromise;
  let stopped = false;
  let childFailure = null;
  let handedOff = false;
  const stopHub = () => {
    if (stopped) return;
    stopped = true;
    if (!hub.killed && typeof hub.kill === "function") hub.kill("SIGTERM");
  };
  const closeServer = () => {
    if (!server) return Promise.resolve();
    if (closePromise) return closePromise;
    server.closeAllConnections?.();
    closePromise = new Promise((resolve) => server.close(resolve));
    return closePromise;
  };
  const throwIfChildFailed = () => {
    if (childFailure) throw childFailure;
  };
  // These listeners own the hub from spawn until the running handle is
  // returned. No probe, verification, or listen stage can lose a failure.
  const onChildFailure = (error, code) => {
    if (childFailure) return;
    childFailure = error;
    stopHub();
    if (!handedOff) {
      rejectStartupFailure(childFailure);
      startupController.abort(childFailure);
      void closeServer();
      return;
    }
    const reason = code === undefined ? `failed (${error.message})` : `exited (code ${code})`;
    console.error(`Artideck hub ${reason}; closing the SSO proxy`);
    void closeServer().then(() => onHubExit?.(code));
  };
  const onExit = (code) => onChildFailure(new Error(`Artideck hub exited before becoming ready (code ${code})`), code);
  const onError = (error) => onChildFailure(error);
  hub.once("exit", onExit);
  hub.once("error", onError);
  const whileStarting = (promise) => Promise.race([promise, startupFailure]);
  try {
    await whileStarting(waitForPort(config.upstreamPort, readyTimeoutMs, startupController.signal));
    throwIfChildFailed();
    try {
      await whileStarting(verifyHub(config.upstreamPort, startupController.signal));
    } catch (error) {
      if (error === childFailure) throw error;
      throw new Error(`127.0.0.1:${config.upstreamPort} is listening but is not an Artideck hub ` +
        "(expected GET /api/artifacts to return project/artifacts). Pick a free SSO_UPSTREAM_PORT.", { cause: error });
    }
    throwIfChildFailed();
    server = proxyFactory({
      upstreamHost: "127.0.0.1",
      upstreamPort: config.upstreamPort,
      keyFile: config.keyFile,
      logUpgradeEvents: true,
      authOptions: config.sso,
    });
    throwIfChildFailed();
    await whileStarting(listenForProxy(server, config.listenPort, config.host, startupController.signal));
    throwIfChildFailed();
    // Local diagnostics: log only status >= 400 and the path, never query
    // strings (OAuth codes, state) or cookies.
    server.prependListener("request", (req, res) => {
      const writeHead = res.writeHead;
      res.writeHead = function (status, ...rest) {
        if (status >= 400) console.warn(`[sso] ${status} ${req.method} ${String(req.url || "/").split("?")[0]}`);
        return writeHead.call(this, status, ...rest);
      };
    });
    throwIfChildFailed();
    const origin = `http://${config.host}:${config.listenPort}`;
    const running = {
      origin,
      server,
      hub,
      close: async () => {
        hub.removeListener("exit", onExit);
        hub.removeListener("error", onError);
        try {
          await closeServer();
        } finally {
          stopHub();
        }
      },
    };
    handedOff = true;
    return running;
  } catch (error) {
    startupController.abort(error);
    try {
      await closeServer();
    } finally {
      stopHub();
    }
    if (error?.code === "EADDRINUSE") {
      throw new Error(`Port ${config.listenPort} is already in use. Stop the process listening on it first ` +
        `(lsof -nP -iTCP:${config.listenPort} -sTCP:LISTEN); the SSO callback must be served by this proxy.`, { cause: error });
    }
    throw error;
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const env = { ...process.env };
  const args = process.argv.slice(2);
  for (let i = 0; i < args.length; i++) {
    if (args[i] === "--project-dir") env.SSO_PROJECT_DIR = args[++i];
    else if (args[i] === "--port") env.SSO_LISTEN_PORT = args[++i];
    else if (args[i] === "--upstream-port") env.SSO_UPSTREAM_PORT = args[++i];
    else {
      console.error(`Unknown argument: ${args[i]}\nUsage: node local.mjs [--project-dir DIR] [--port 27319] [--upstream-port 27320]`);
      process.exit(2);
    }
  }
  let running;
  try {
    const config = resolveLocalConfig(env);
    running = await startLocal(config, { onHubExit: () => process.exit(1) });
    const providerName = config.sso.provider.displayName || config.sso.provider.id;
    console.warn(`${providerName} SSO local test ready (no Antigravity involved)
  Open in browser: ${running.origin}/
  OAuth callback:  ${running.origin}/oauth/callback
  Provider:        ${config.sso.provider.id}
  Artideck hub:    127.0.0.1:${config.upstreamPort} (internal, loopback only)
  Project:         ${config.projectDir}
Stop with Ctrl+C.`);
  } catch (error) {
    console.error(`ryugi-sso local: ${error.message}`);
    process.exit(1);
  }
  const shutdown = async () => {
    await running.close();
    process.exit(0);
  };
  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);
}
