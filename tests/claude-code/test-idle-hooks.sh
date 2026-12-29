#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d)"
tmp="$(cd "$tmp" && pwd -P)"
trap 'find "$tmp" -depth -delete' EXIT
export HOME="$tmp" RYUGI_HOOK_BIN="$tmp/hook" CALLS="$tmp/calls"
cat > "$RYUGI_HOOK_BIN" <<'STUB'
#!/bin/bash
echo "$*" >> "$CALLS"
echo feedback
STUB
chmod +x "$RYUGI_HOOK_BIN"
main="$tmp/main checkout"
mkdir -p "$main/.git" "$main/src" "$tmp/linked" "$main/.git/worktrees/linked"
echo "gitdir: $main/.git/worktrees/linked" > "$tmp/linked/.git"
echo ../.. > "$main/.git/worktrees/linked/commondir"
run_pair() {
  export CLAUDE_PROJECT_DIR="$1"
  : > "$CALLS"
  output="$(bash "$root/hooks/run-hook.cmd" after-tool </dev/null)"
  bash "$root/hooks/run-hook.cmd" agent-event </dev/null
  if [ "$2" = idle ]; then
    [ ! -s "$CALLS" ] && [ -z "$output" ] || exit 1
  else
    [ "$output" = feedback ]
    grep -Fxq "after-tool $main" "$CALLS"
    grep -Fxq "event claude $main" "$CALLS"
  fi
}
ln -s "$main" "$tmp/alias"
run_pair "$main" idle
for dir in .ryugi .artideck; do
  mkdir -p "$main/$dir/artifacts/.state"
  touch "$main/$dir/artifacts/.state/server-info"
  run_pair "$main" active
  run_pair "$tmp/alias" active
  run_pair "$main/src" active
  run_pair "$tmp/linked" active
done
echo PASS
