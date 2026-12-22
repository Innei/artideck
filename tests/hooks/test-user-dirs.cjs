'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { after, test } = require('node:test');

const cases = require('../user-dirs-cases.json');

const root = path.resolve(__dirname, '../..');
const lib = path.join(root, 'skills/artifacts/app/hook-bin.sh');
const { userDirsOf } = require(path.join(root, 'skills/artifacts/app/output-bootstrap.cjs'));
const DEAD_PID = 2 ** 30;

const scratch = [];
after(() => scratch.forEach((dir) => fs.rmSync(dir, { recursive: true, force: true })));

function setUp(given) {
  const top = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'user-dirs-')));
  scratch.push(top);
  const home = path.join(top, 'home');
  const runtime = path.join(top, 'run');
  const at = (value) => value.replace('$T', top).replace(/^~/, home);
  const mkdir = (dir) => fs.mkdirSync(dir, { recursive: true });
  const save = (file, value) => {
    mkdir(path.dirname(file));
    fs.writeFileSync(file, `${JSON.stringify({ version: 1, ...value }, null, 2)}\n`);
  };
  mkdir(home);
  fs.mkdirSync(runtime, { mode: 0o700 });
  for (const dir of given.dirs ?? []) mkdir(at(dir));
  const env = { HOME: home, RYUGI_RUNTIME_DIR: runtime };
  for (const [name, value] of Object.entries(given.env ?? {})) env[name] = at(value);
  if (given.recorded) {
    const { data, home: owner, missing, state } = given.recorded;
    if (!missing) mkdir(at(data));
    const config = env.XDG_CONFIG_HOME ?? path.join(home, '.config');
    save(path.join(config, 'ryugi/dirs.json'), { data: at(data), state: at(state), home: at(owner) });
  }
  for (const dir of given.planted ?? [])
    save(path.join(at(dir), 'dirs.json'), { data: at(dir), state: at(dir), home });
  for (const [link, target] of Object.entries(given.links ?? {})) fs.symlinkSync(at(target), at(link));
  if (given.hub)
    save(path.join(runtime, 'dirs.json'), {
      data: at(given.hub.data),
      state: at(given.hub.state),
      home: at(given.hub.home),
      pid: given.hub.pid === 'alive' ? process.pid : DEAD_PID,
    });
  if (given.runtimeMode) fs.chmodSync(runtime, parseInt(given.runtimeMode, 8));
  return {
    at,
    cwd: given.cwd ? at(given.cwd) : top,
    env,
    home,
    top,
    want: { data: at(given.want.data), state: at(given.want.state) },
  };
}

// The environment is only these variables, so PATH is empty as in some Claude Code hooks.
function ask(shell, { cwd, env }) {
  const script = '. "$1"; ryugi_user_dirs; printf "%s\\n%s\\n" "$ryugi_data_dir" "$ryugi_state_dir"';
  const run = spawnSync(shell, ['-c', `set -eu; ${script}`, '_', lib], { cwd, env, encoding: 'utf8' });
  assert.equal(run.stderr, '');
  assert.equal(run.status, 0);
  const [data, state] = run.stdout.split('\n');
  return { data, state };
}

const shells = ['/bin/bash', '/bin/zsh'].filter((shell) => fs.existsSync(shell));

for (const given of cases) {
  test(`the launcher's bundle: ${given.name}`, () => {
    const { cwd, env, home, want } = setUp(given);
    const before = process.cwd();
    process.chdir(cwd);
    try {
      assert.deepEqual(userDirsOf(home, { env }), want);
    } finally {
      process.chdir(before);
    }
  });
  // Shell builtins cannot read a directory's mode; hook-bin.sh asks who owns the record instead.
  if (given.runtimeMode) continue;
  for (const shell of shells)
    test(`${path.basename(shell)}: ${given.name}`, () => {
      const place = setUp(given);
      assert.deepEqual(ask(shell, place), place.want);
    });
}

test('a runtime directory that is a symlink says nothing to the shell', () => {
  const heard = cases.find((given) => given.hub?.pid === 'alive' && given.hub.home === '~' && !given.env);
  const place = setUp(heard);
  const link = path.join(place.top, 'run-link');
  fs.symlinkSync(place.env.RYUGI_RUNTIME_DIR, link);
  const env = { ...place.env, RYUGI_RUNTIME_DIR: link };
  const plain = { data: place.at('~/.artideck'), state: place.at('~/.artideck') };
  for (const shell of shells) assert.deepEqual(ask(shell, { ...place, env }), plain);
});
