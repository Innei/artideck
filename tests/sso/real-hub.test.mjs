import assert from 'node:assert/strict';
import { once } from 'node:events';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';

import { resolveLocalConfig, startLocal } from '../../sso/local.mjs';

async function freePort() {
  const probe = net.createServer();
  await new Promise((resolve) => probe.listen(0, '127.0.0.1', resolve));
  const port = probe.address().port;
  await new Promise((resolve) => probe.close(resolve));
  return port;
}

test('the real hub keeps local attribution and rejects conflicting client identity', { timeout: 45000 }, async (t) => {
  const projectDir = fs.mkdtempSync(path.join(os.tmpdir(), 'artideck-sso-real-hub-'));
  t.after(() => fs.rmSync(projectDir, { recursive: true, force: true }));
  const artifactDir = path.join(projectDir, '.artideck', 'artifacts', 'document', 'comment-attribution');
  fs.mkdirSync(artifactDir, { recursive: true });
  fs.writeFileSync(path.join(artifactDir, '.artifact-id'), 'RQTfC54SGNnMJGZO8pN3b');
  fs.writeFileSync(path.join(artifactDir, 'doc.xml'), '<doc><p id="block-1">SSO attribution fixture</p></doc>');
  fs.writeFileSync(path.join(artifactDir, 'comments.json'), JSON.stringify({
    version: 1,
    threads: [{
      id: 'thread-1',
      anchor: { blockId: 'block-1', quote: '' },
      messages: [{ id: 'message-1', author: 'human', text: 'Original', at: '2026-01-01T00:00:00.000Z' }],
    }],
  }));

  const listenPort = await freePort();
  const upstreamPort = await freePort();
  const serverHome = path.join(projectDir, 'server');
  const config = resolveLocalConfig({
    SSO_CLIENT_ID: 'cli_real_hub_test',
    SSO_CLIENT_SECRET: 'real-hub-test-secret',
    SSO_LISTEN_PORT: String(listenPort),
    SSO_UPSTREAM_PORT: String(upstreamPort),
    SSO_PROJECT_DIR: projectDir,
    RYUGI_SERVER_HOME: serverHome,
    ADECK_BIN: process.env.ADECK_BIN || 'adeck',
  }, {
    fetchImpl: async (url) => Response.json(url.endsWith('/token')
      ? { code: 0, access_token: 'real-hub-token', expires_in: 7200 }
      : { code: 0, data: { name: '张三', email: 'zhangsan@example.com', open_id: 'ou_real', tenant_key: 'tenant_real' } }),
  });
  const previousServerHome = process.env.RYUGI_SERVER_HOME;
  process.env.RYUGI_SERVER_HOME = serverHome;
  let running;
  try {
    running = await startLocal(config);
  } finally {
    if (previousServerHome === undefined) delete process.env.RYUGI_SERVER_HOME;
    else process.env.RYUGI_SERVER_HOME = previousServerHome;
  }
  t.after(async () => {
    const exited = once(running.hub, 'exit');
    await running.close();
    await exited;
  });

  const begin = await fetch(`${running.origin}/oauth/login`, { redirect: 'manual' });
  const flowCookie = begin.headers.getSetCookie()[0].split(';')[0];
  const state = new URL(begin.headers.get('location')).searchParams.get('state');
  const callback = await fetch(`${running.origin}/oauth/callback?${new URLSearchParams({ state, code: 'test-code' })}`, {
    headers: { cookie: flowCookie }, redirect: 'manual',
  });
  assert.equal(callback.status, 302);
  const cookie = callback.headers.getSetCookie().find((value) => value.startsWith('ryugi_session=')).split(';')[0];

  async function postComment(origin, headers, body) {
    const response = await fetch(`${origin}/api/document/comment-attribution/comments`, {
      method: 'POST',
      headers: { ...headers, 'content-type': 'application/json' },
      body: JSON.stringify(body),
    });
    const text = await response.text();
    assert.equal(response.status, 200, text);
    return JSON.parse(text);
  }

  const hubOrigin = `http://127.0.0.1:${upstreamPort}`;
  const baseline = await postComment(hubOrigin, {
    cookie: `ryugi_artifacts_${upstreamPort}=${fs.readFileSync(config.keyFile, 'utf8').trim()}`,
    origin: hubOrigin,
    'sec-fetch-site': 'same-origin',
  }, { op: 'reply', threadId: 'thread-1', text: 'Direct hub baseline' });
  const localAuthor = baseline.comments.threads[0].messages.at(-1).name;
  assert.ok(localAuthor);

  const body = await postComment(running.origin, {
    cookie,
    origin: running.origin,
    'x-ryugi-user': encodeURIComponent('Mallory (mallory@example.com)'),
  }, {
    op: 'reply', threadId: 'thread-1', text: 'SSO attribution test',
    name: 'Mallory (mallory@example.com)',
  });
  const reply = body.comments.threads[0].messages.at(-1);
  assert.equal(reply.name, localAuthor);
  assert.notEqual(reply.name, 'Mallory (mallory@example.com)');

  const saved = JSON.parse(fs.readFileSync(path.join(artifactDir, 'comments.json'), 'utf8'));
  assert.equal(saved.threads[0].messages.at(-1).name, localAuthor);
});
