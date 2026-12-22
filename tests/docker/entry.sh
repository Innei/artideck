#!/usr/bin/env bash
# Runs inside the container run.sh starts: one file after another, all of them even after a failure.
set -u
limit=180
git init --quiet .

cargo build --quiet --locked --manifest-path hook/Cargo.toml || exit 1

run() {
  case $1 in
    *.sh) timeout --kill-after=5 "$limit" bash "$1" ;;
    *) timeout --kill-after=5 "$limit" node --test "$1" ;;
  esac
}

failed=0
if [ $# -gt 0 ]; then
  for file in "$@"; do
    run "$file" </dev/null || failed=1
  done
  exit "$failed"
fi

report() {
  local name=$1 started=$SECONDS
  shift
  if "$@" </dev/null >/tmp/output 2>&1; then
    echo "ok      $((SECONDS - started))s  $name"
  else
    failed=1
    echo "FAILED  $((SECONDS - started))s  $name"
    sed 's/^/    /' /tmp/output
  fi
}

report 'cargo test' cargo test --quiet --locked --manifest-path hook/Cargo.toml
for file in tests/hooks/test-*.cjs tests/dsh/test-*.mjs tests/pi/test-*.mjs tests/hooks/test-*.sh; do
  report "$file" run "$file"
done
exit "$failed"
