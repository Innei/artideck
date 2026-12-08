'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');

const { hookBin } = require('./hook-bin.cjs');

const hook = hookBin();
const session = '01a18caa-a157-7071-ac28-96aa9066af5f';

function fixture(t, { route = true, rootVar = 'PLUGIN_ROOT' } = {}) {
  const root = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adeck-codex-route-')));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  const plugin = path.join(root, 'plugin');
  const project = path.join(root, 'project');
  const loose = path.join(root, 'loose');
  const body = `route body ${crypto.randomUUID()}`;
  fs.mkdirSync(path.join(project, '.git'), { recursive: true });
  fs.mkdirSync(loose);
  if (route) {
    fs.mkdirSync(path.join(plugin, 'skills/route'), { recursive: true });
    fs.writeFileSync(path.join(plugin, 'skills/route/SKILL.md'), body);
  } else {
    fs.mkdirSync(path.join(plugin, 'skills/artifacts'), { recursive: true });
  }
  const env = {
    ...process.env,
    HOME: root,
    XDG_CACHE_HOME: path.join(root, 'cache'),
    XDG_CONFIG_HOME: path.join(root, 'config'),
    [rootVar]: plugin,
    PLUGIN_DATA: path.join(root, 'data'),
  };
  if (rootVar !== 'PLUGIN_ROOT') delete env.PLUGIN_ROOT;
  delete env.CODEX_APP_TOOLS_PIPE_PATH;
  delete env.CODEX_MCP_NODE_PATH;
  const bind = (fields, cwd = project) => {
    const run = spawnSync(hook, ['codex-bind'], {
      env,
      input: JSON.stringify({ session_id: session, cwd, ...fields }),
      encoding: 'utf8',
    });
    assert.equal(run.status, 0, run.stderr);
    const out = run.stdout.trim();
    return out ? JSON.parse(out).hookSpecificOutput.additionalContext : '';
  };
  return { body, bind, loose };
}

for (const source of ['startup', 'clear', 'compact']) {
  test(`SessionStart from ${source} carries the route skill`, (t) => {
    const f = fixture(t);
    assert.ok(f.bind({ hook_event_name: 'SessionStart', source }).includes(f.body));
  });
}

for (const source of ['resume', 'fork']) {
  test(`SessionStart from ${source} leaves the route skill out`, (t) => {
    const f = fixture(t);
    assert.ok(!f.bind({ hook_event_name: 'SessionStart', source }).includes(f.body));
  });
}

test('UserPromptSubmit leaves the route skill out', (t) => {
  const f = fixture(t);
  assert.ok(!f.bind({ hook_event_name: 'UserPromptSubmit', prompt: 'hi' }).includes(f.body));
});

test('an artifacts-only install has no route skill to inject', (t) => {
  const f = fixture(t, { route: false });
  const context = f.bind({ hook_event_name: 'SessionStart', source: 'startup' });
  assert.ok(!context.includes('route body'));
});

test('the plugin root exported by the codex-hook wrapper is enough', (t) => {
  const f = fixture(t, { rootVar: 'RYUGI_PLUGIN_ROOT' });
  assert.ok(f.bind({ hook_event_name: 'SessionStart', source: 'startup' }).includes(f.body));
});

test('a session outside any git project still gets the route skill', (t) => {
  const f = fixture(t);
  assert.ok(f.bind({ hook_event_name: 'SessionStart', source: 'startup' }, f.loose).includes(f.body));
});

test('the route skill and the bound launcher arrive in one context', (t) => {
  const f = fixture(t);
  const context = f.bind({ hook_event_name: 'SessionStart', source: 'startup' });
  assert.ok(context.includes(f.body));
  assert.match(context, /--ryugi-session [a-f0-9-]+/);
});
