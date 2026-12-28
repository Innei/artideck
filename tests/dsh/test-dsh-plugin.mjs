import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { setTimeout as delay } from 'node:timers/promises';
import { fileURLToPath, pathToFileURL } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '../..');

test('dsh bundle manifest and cordis patch are valid', () => {
  const rootPkg = JSON.parse(fs.readFileSync(path.join(repoRoot, 'package.json'), 'utf8'));
  const dshPkg = JSON.parse(fs.readFileSync(path.join(repoRoot, '.dsh', 'package.json'), 'utf8'));
  const patch = fs.readFileSync(path.join(repoRoot, '.dsh', 'cordis.patch.yml'), 'utf8');

  assert.equal(dshPkg.name, 'dsh-plugin-adeck');
  assert.equal(dshPkg.version, rootPkg.version);
  assert.equal(dshPkg.dsh?.bundle?.patch, './cordis.patch.yml');
  assert.match(patch, /name:\s*dsh-plugin-adeck/);
});

test('dsh skill provider discovers all bundled ryugi skills and strips frontmatter', async () => {
  const mod = await import(pathToFileURL(path.join(repoRoot, '.dsh', 'index.mjs')).href);
  const provider = mod.createRyugiSkillProvider();
  const list = await provider.list();

  assert.ok(list.length >= 8, `expected >= 8 skills, got ${list.length}`);
  const names = list.map((s) => s.name);
  for (const n of names) {
    assert.match(n, /^[a-z0-9][a-z0-9-]*$/, `skill name must be DSH-valid kebab-case: ${n}`);
  }
  assert.ok(names.includes('adeck-route'));
  assert.ok(names.includes('adeck-brainstorming'));
  assert.ok(names.includes('adeck-artifacts'));

  const loaded = await provider.get({ name: 'adeck-brainstorming' });
  assert.ok(loaded);
  assert.equal(loaded.name, 'adeck-brainstorming');
  assert.ok(!loaded.content.startsWith('---'), 'frontmatter should be stripped');
  assert.ok(loaded.content.length > 100);
});

test('dsh apply registers skills provider, injects bootstrap once, reinjects after compaction, and skips subagents', async () => {
  const mod = await import(pathToFileURL(path.join(repoRoot, '.dsh', 'index.mjs')).href);

  const registeredProviders = [];
  let preStepHandler;
  const cleanups = [];

  const fakeCtx = {
    inject(services, cb) {
      if (services.includes('skills')) {
        cb({
          skills: {
            registerProvider(factory) {
              registeredProviders.push(factory());
            },
          },
        });
      }
    },
    on(event, handler) {
      if (event === 'agent/pre-step') preStepHandler = handler;
    },
    effect(fn) {
      cleanups.push(fn());
    },
  };

  mod.apply(fakeCtx, {});
  assert.equal(registeredProviders.length, 1);
  assert.equal(typeof preStepHandler, 'function');

  // 1. First step on a top-level session injects bootstrap
  let visibleMessages = [{ role: 'user', content: [{ type: 'text', text: 'hello' }] }];
  const agent = {
    id: 'session-test-1',
    session: {
      header: { id: 'session-test-1' },
      deriveMessages: () => visibleMessages,
    },
  };

  const first = await preStepHandler({ agent, signal: { aborted: false } }, async () => ({
    kind: 'continue',
    messages: visibleMessages,
  }));
  assert.equal(first.messages.length, 2);
  assert.equal(first.messages[0].role, 'user');
  assert.equal(first.messages[0].source.kind, 'plugin:adeck');
  assert.equal(first.messages[0].source.form, 'snapshot');
  assert.match(first.messages[0].content[0].text, /<EXTREMELY_IMPORTANT>/);
  assert.match(first.messages[0].content[0].text, /adeck:route bootstrap for dsh/);
  assert.match(first.messages[0].content[0].text, /`ask_user_question`/);
  assert.match(first.messages[0].content[0].text, /`todo_write`/);

  // 2. Subsequent turn when bootstrap is still visible does not duplicate
  visibleMessages = first.messages;
  const second = await preStepHandler({ agent, signal: { aborted: false } }, async () => ({
    kind: 'continue',
    messages: [{ role: 'user', content: [{ type: 'text', text: 'next' }] }],
  }));
  assert.equal(second.messages.length, 1);

  // 3. After compaction drops old visible messages, bootstrap reinjects automatically
  visibleMessages = [{ role: 'user', content: [{ type: 'text', text: 'after compaction' }] }];
  const compacted = await preStepHandler({ agent, signal: { aborted: false } }, async () => ({
    kind: 'continue',
    messages: visibleMessages,
  }));
  assert.equal(compacted.messages.length, 2);
  assert.equal(compacted.messages[0].source.kind, 'plugin:adeck');

  // 4. Delegated subagent sessions skip top-level bootstrap
  const childAgent = {
    id: 'session-child-1',
    session: {
      header: { id: 'session-child-1', parentId: 'session-test-1' },
      deriveMessages: () => [],
    },
  };
  const childRes = await preStepHandler(
    { agent: childAgent, signal: { aborted: false } },
    async () => ({
      kind: 'continue',
      messages: [{ role: 'user', content: [{ type: 'text', text: 'subtask' }] }],
    }),
  );
  assert.equal(childRes.messages.length, 1);

  for (const cleanup of cleanups) cleanup();
});

const require = createRequire(import.meta.url);

async function until(check, explanation, timeout = 5000) {
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    if (check()) return;
    await delay(25);
  }
  assert.fail(explanation);
}

test('dsh comment watch runs in adeck-hook and wakes the session', async (t) => {
  const { fakeHub } = require('../hooks/fake-hub.cjs');
  const { seedFakeRelease } = require('../hooks/fake-artifacts-release.cjs');
  const hook = require('../hooks/hook-bin.cjs').hookBin();
  const hub = fakeHub(t);
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'ryugi-dsh-hook-'));
  t.after(() => fs.rmSync(scratch, { recursive: true, force: true }));
  const spawned = path.join(scratch, 'spawned.log');
  const wrapper = path.join(scratch, 'adeck-hook');
  fs.writeFileSync(wrapper, `#!/bin/sh\necho "$@" >> '${spawned}'\nexec '${hook}' "$@"\n`, {
    mode: 0o755,
  });
  // The watcher lists the comments of each event through the launcher; the released CLI would start
  // a real hub in the fake hub's home to answer.
  const cache = path.join(scratch, 'cache');
  seedFakeRelease(cache);
  const env = { ...hub.env, RYUGI_HOOK_BIN: wrapper, XDG_CACHE_HOME: cache };
  const saved = { ...process.env };
  Object.assign(process.env, env);
  t.after(() => {
    for (const key of Object.keys(env)) {
      if (saved[key] === undefined) delete process.env[key];
      else process.env[key] = saved[key];
    }
  });
  const root = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'ryugi-dsh-watch-')));
  fs.mkdirSync(path.join(root, '.git'));
  fs.mkdirSync(path.join(root, '.ryugi/artifacts'), { recursive: true });
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));

  const mod = await import(pathToFileURL(path.join(repoRoot, '.dsh', 'index.mjs')).href);
  const woken = [];
  const agent = {
    id: 'session-watch-1',
    status: 'idle',
    followup: (message) => woken.push(message),
    session: { header: { id: 'session-watch-1' }, deriveMessages: () => [] },
  };
  let preStep;
  const cleanups = [];
  mod.apply(
    {
      on: (event, handler) => event === 'agent/pre-step' && (preStep = handler),
      effect: (fn) => cleanups.push(fn()),
      agents: { get: () => agent },
    },
    { workspace: root },
  );
  t.after(() => cleanups.forEach((cleanup) => cleanup()));
  await preStep({ agent, signal: { aborted: false } }, async () => ({
    kind: 'continue',
    messages: [],
  }));

  const uuid = mod.toSessionUuid('session-watch-1');
  await until(() => hub.sessions.has(uuid), 'the dsh session never said hello to the hub');
  assert.equal(hub.hellos()[0].host, 'pi');
  assert.equal(hub.hellos()[0].agent, 'DeepSeek Harness');
  assert.match(fs.readFileSync(spawned, 'utf8'), new RegExp(`^watch dsh ${root} ${uuid}`));
  hub.send(uuid, {
    t: 'event',
    id: 1,
    event: {
      type: 'ryugi-comments',
      project: root,
      artifact: 'artboard/home',
      unread: 1,
      threads: [
        {
          thread: 't1',
          status: 'open',
          block: 'b1',
          messages: [
            { id: 'm1', at: '2026-11-03T10:00:01.000Z', name: 'human', text: 'Smaller header' },
          ],
        },
      ],
    },
  });
  await until(() => woken.length === 1, 'the hub event never woke the dsh agent');
  assert.match(JSON.stringify(woken[0]), /Comment list: artboard\/home · fake threads/);
  await until(() => hub.delivered().includes(1), 'the delivery was not acknowledged');
});

test('dsh starts no comment watch for a workspace without artifacts', async (t) => {
  const hook = require('../hooks/hook-bin.cjs').hookBin();
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'ryugi-dsh-none-'));
  t.after(() => fs.rmSync(scratch, { recursive: true, force: true }));
  const workspace = path.join(scratch, 'workspace');
  fs.mkdirSync(path.join(workspace, '.git'), { recursive: true });
  const spawned = path.join(scratch, 'spawned.log');
  const wrapper = path.join(scratch, 'adeck-hook');
  fs.writeFileSync(wrapper, `#!/bin/sh\necho "$@" >> '${spawned}'\nexec '${hook}' "$@"\n`, {
    mode: 0o755,
  });
  const saved = process.env.RYUGI_HOOK_BIN;
  process.env.RYUGI_HOOK_BIN = wrapper;
  t.after(() => {
    if (saved === undefined) delete process.env.RYUGI_HOOK_BIN;
    else process.env.RYUGI_HOOK_BIN = saved;
  });
  const mod = await import(pathToFileURL(path.join(repoRoot, '.dsh', 'index.mjs')).href);
  const agent = {
    id: 'session-none-1',
    status: 'idle',
    followup: () => {},
    session: { header: { id: 'session-none-1' }, deriveMessages: () => [] },
  };
  let preStep;
  const cleanups = [];
  mod.apply(
    {
      on: (event, handler) => event === 'agent/pre-step' && (preStep = handler),
      effect: (fn) => cleanups.push(fn()),
      agents: { get: () => agent },
    },
    { workspace },
  );
  t.after(() => cleanups.forEach((cleanup) => cleanup()));
  for (let step = 0; step < 3; step++) {
    await preStep({ agent, signal: { aborted: false } }, async () => ({
      kind: 'continue',
      messages: [],
    }));
    await delay(150);
  }
  assert.equal(
    fs.existsSync(spawned),
    false,
    fs.existsSync(spawned) ? fs.readFileSync(spawned, 'utf8') : '',
  );
});

test('hasArtifacts detects .artideck and .ryugi stores, hookBin resolves ~/.artideck/hook, and spawns set windowsHide', async (t) => {
  const pkg = JSON.parse(fs.readFileSync(path.join(repoRoot, 'package.json'), 'utf8'));
  const dshSource = fs.readFileSync(path.join(repoRoot, '.dsh', 'index.mjs'), 'utf8');
  assert.match(dshSource, /detached:\s*true,\s*stdio:\s*'ignore',\s*windowsHide:\s*true/);

  const mod = await import(pathToFileURL(path.join(repoRoot, '.dsh', 'index.mjs')).href);
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'ryugi-dsh-store-'));
  const savedHookBin = process.env.RYUGI_HOOK_BIN;
  delete process.env.RYUGI_HOOK_BIN;
  t.after(() => {
    if (savedHookBin === undefined) delete process.env.RYUGI_HOOK_BIN;
    else process.env.RYUGI_HOOK_BIN = savedHookBin;
    fs.rmSync(scratch, { recursive: true, force: true });
  });

  const artideckProject = path.join(scratch, 'proj-artideck');
  fs.mkdirSync(path.join(artideckProject, '.artideck', 'artifacts'), { recursive: true });
  assert.equal(mod.hasArtifacts(artideckProject), true);

  const legacyProject = path.join(scratch, 'proj-legacy');
  fs.mkdirSync(path.join(legacyProject, '.ryugi', 'artifacts'), { recursive: true });
  assert.equal(mod.hasArtifacts(legacyProject), true);

  const emptyProject = path.join(scratch, 'proj-empty');
  fs.mkdirSync(emptyProject, { recursive: true });
  assert.equal(mod.hasArtifacts(emptyProject), false);

  const fakeHome = path.join(scratch, 'home');
  const binName = process.platform === 'win32' ? 'adeck-hook.exe' : 'adeck-hook';
  const legacyDir = path.join(fakeHome, '.ryugi', 'hook', pkg.version);
  fs.mkdirSync(legacyDir, { recursive: true });
  const legacyBin = path.join(legacyDir, binName);
  fs.writeFileSync(legacyBin, 'fake', { mode: 0o755 });
  assert.equal(mod.hookBin(fakeHome), legacyBin);

  const artideckDir = path.join(fakeHome, '.artideck', 'hook', pkg.version);
  fs.mkdirSync(artideckDir, { recursive: true });
  const artideckBin = path.join(artideckDir, binName);
  fs.writeFileSync(artideckBin, 'fake', { mode: 0o755 });
  assert.equal(mod.hookBin(fakeHome), artideckBin);

  const moved = path.join(fakeHome, 'share', 'artideck');
  const movedBin = path.join(moved, 'hook', pkg.version, binName);
  fs.mkdirSync(path.dirname(movedBin), { recursive: true });
  fs.writeFileSync(movedBin, 'fake', { mode: 0o755 });
  const config = process.env.XDG_CONFIG_HOME;
  delete process.env.XDG_CONFIG_HOME;
  t.after(() => {
    if (config !== undefined) process.env.XDG_CONFIG_HOME = config;
  });
  const record = path.join(fakeHome, '.config', 'ryugi', 'dirs.json');
  fs.mkdirSync(path.dirname(record), { recursive: true });
  fs.writeFileSync(record, JSON.stringify({ version: 1, data: moved, state: moved, home: fakeHome }));
  assert.equal(mod.hookBin(fakeHome), movedBin);
});

// A stand-in adeck-hook that answers `check <kind> pi <workspace>` with the JSON in answers[kind].
// DSH's sessions reach the hub as pi sessions (see the comment watch above), so the check asks as pi.
function dshWithChecks(t, answers) {
  const scratch = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'ryugi-dsh-checks-')));
  fs.mkdirSync(path.join(scratch, '.git'));
  fs.mkdirSync(path.join(scratch, '.artideck/artifacts'), { recursive: true });
  const log = path.join(scratch, 'checks.log');
  const bin = path.join(scratch, 'adeck-hook');
  const lines = Object.entries(answers)
    .map(([kind, answer]) => `  ${kind}) echo '${JSON.stringify(answer)}' ;;`)
    .join('\n');
  fs.writeFileSync(
    bin,
    `#!/bin/sh\n[ "$1" = check ] || exit 0\nprintf '%s | %s\\n' "$*" "$(cat)" >> '${log}'\ncase "$2" in\n${lines}\nesac\n`,
    { mode: 0o755 },
  );
  const saved = process.env.RYUGI_HOOK_BIN;
  process.env.RYUGI_HOOK_BIN = bin;
  t.after(() => {
    if (saved === undefined) delete process.env.RYUGI_HOOK_BIN;
    else process.env.RYUGI_HOOK_BIN = saved;
    fs.rmSync(scratch, { recursive: true, force: true });
  });
  return { scratch, calls: () => (fs.existsSync(log) ? fs.readFileSync(log, 'utf8').trim().split('\n') : []) };
}

async function applyDsh(workspace) {
  const mod = await import(pathToFileURL(path.join(repoRoot, '.dsh', 'index.mjs')).href);
  const handlers = new Map();
  mod.apply({ on: (event, handler) => handlers.set(event, handler), effect: () => {} }, { workspace });
  return { mod, handlers };
}

test('after a DSH tool, what the hub found in the edited documents rides along as context', async (t) => {
  const { scratch, calls } = dshWithChecks(t, { 'after-tool': { context: 'checked document/a: clean' } });
  const { mod, handlers } = await applyDsh(scratch);
  const agent = { id: 'session-check-1', session: { header: { id: 'session-check-1' } } };
  const decision = await handlers.get('tools/post-execute')({ name: 'write_file', agent }, {}, async () => ({ kind: 'accept' }));
  assert.equal(decision.kind, 'accept');
  assert.equal(decision.additionalContexts.length, 1);
  assert.match(JSON.stringify(decision.additionalContexts[0]), /checked document\/a: clean/);
  const uuid = mod.toSessionUuid('session-check-1');
  assert.match(calls()[0], new RegExp(`^check after-tool pi ${scratch} \\| .*"session_id":"${uuid}"`));
});

test('a DSH turn that ends with document errors is steered on with them, once', async (t) => {
  const { scratch, calls } = dshWithChecks(t, { 'turn-end': { block: 'document/a: bad block' } });
  const { handlers } = await applyDsh(scratch);
  const steered = [];
  const agent = { id: 'session-check-2', session: { header: { id: 'session-check-2' } }, steer: (m) => steered.push(m) };
  const stopping = handlers.get('agent/turn-stopping');
  await stopping({ agent, signal: new AbortController().signal });
  assert.equal(steered.length, 1);
  assert.match(JSON.stringify(steered[0]), /document\/a: bad block/);
  await stopping({ agent, signal: new AbortController().signal });
  assert.equal(steered.length, 1, 'the continued turn is not steered again');
  assert.match(calls()[1], /"stop_hook_active":true/);
});
