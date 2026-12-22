'use strict';

const { execFileSync } = require('node:child_process');
const path = require('node:path');

const repo = path.resolve(__dirname, '../..');

// The watchers and launchers behind the hook can start a real hub, signed in as this machine, that
// outlives the test. A container (tests/docker/run.sh) or a CI runner takes them with it.
function requireContainer() {
  if (process.env.ADECK_TEST_CONTAINER === '1' || process.env.GITHUB_ACTIONS === 'true') return;
  const file = path.relative(repo, process.argv[1] ?? '');
  throw new Error(`Tests that run adeck-hook only run in a container: tests/docker/run.sh ${file}`);
}

function hookBin() {
  requireContainer();
  if (process.env.RYUGI_HOOK_BIN) return process.env.RYUGI_HOOK_BIN;
  execFileSync(
    'cargo',
    ['build', '--quiet', '--manifest-path', path.join(repo, 'hook/Cargo.toml')],
    {
      stdio: ['ignore', 'inherit', 'inherit'],
    },
  );
  process.env.RYUGI_HOOK_BIN = path.join(repo, 'hook/target/debug/adeck-hook');
  return process.env.RYUGI_HOOK_BIN;
}

module.exports = { hookBin, repo };
