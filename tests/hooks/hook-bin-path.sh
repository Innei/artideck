# shellcheck shell=bash
test_hook_bin() {
  # As in hook-bin.cjs: what the hook starts can outlive the test.
  if [ "${ADECK_TEST_CONTAINER:-}" != 1 ] && [ "${GITHUB_ACTIONS:-}" != true ]; then
    echo "Tests that run adeck-hook only run in a container: tests/docker/run.sh tests/hooks/$(basename "$0")" >&2
    return 1
  fi
  if [ -n "${RYUGI_HOOK_BIN:-}" ]; then
    printf '%s\n' "$RYUGI_HOOK_BIN"
    return
  fi
  cargo build --quiet --manifest-path "$1/hook/Cargo.toml" >&2 || return 1
  printf '%s\n' "$1/hook/target/debug/adeck-hook"
}
