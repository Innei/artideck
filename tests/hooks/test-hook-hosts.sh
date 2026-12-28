#!/usr/bin/env bash
# Each harness that runs the plugin's after-tool and stop hooks is named to the hook binary, which
# answers in that harness's own format (hook/src/native.rs). Claude Code stays the default.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK="$REPO_ROOT/hooks/run-hook.cmd"

FAILURES=0
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

pass() { echo "  [PASS] $1"; }
fail() {
  echo "  [FAIL] $1"
  FAILURES=$((FAILURES + 1))
}

project="$TEST_ROOT/repo"
mkdir -p "$project/.git" "$project/.artideck/artifacts/.state" "$TEST_ROOT/bin"
printf '{"type":"server-started","url":"http://localhost:9/?key=k"}\n' > "$project/.artideck/artifacts/.state/server-info"
real_project="$(cd "$project" && pwd -P)"
printf '#!/bin/sh\nprintf "%%s " "$@" > "%s"\n' "$TEST_ROOT/args" > "$TEST_ROOT/bin/adeck-hook"
chmod +x "$TEST_ROOT/bin/adeck-hook"

# run <script> <expected args> <label> [VAR=value...]
run() {
  local script="$1" want="$2" label="$3"
  shift 3
  rm -f "$TEST_ROOT/args"
  printf '{"session_id":"s","cwd":"%s"}' "$project" |
    (cd "$project" && env -i PATH=/usr/bin:/bin HOME="$TEST_ROOT" RYUGI_HOOK_BIN="$TEST_ROOT/bin/adeck-hook" "$@" bash "$HOOK" "$script") > "$TEST_ROOT/out" || true
  local got
  got="$(cat "$TEST_ROOT/args" 2> /dev/null)"
  if [ "$got" = "$want" ]; then pass "$label"; else fail "$label: got '$got', want '$want'"; fi
}

echo "Hooks name their harness"
run after-tool "after-tool $real_project " "Claude Code's after-tool names no host" CLAUDE_PROJECT_DIR="$project"
run after-tool "after-tool $real_project zcode " "ZCode's after-tool names zcode" CLAUDE_PROJECT_DIR="$project" CLAUDE_PLUGIN_ROOT="$REPO_ROOT" ZCODE_PLUGIN_ROOT="$REPO_ROOT"
run after-tool "after-tool $real_project muse " "Muse's after-tool names muse" MUSE_PLUGIN_ROOT="$REPO_ROOT"
run after-tool "after-tool $real_project cursor " "Cursor's after-tool names cursor and its project" CURSOR_PLUGIN_ROOT="$REPO_ROOT" CURSOR_PROJECT_DIR="$project"
run after-tool "after-tool  antigravity " "Antigravity's after-tool names antigravity" ANTIGRAVITY_AGENT=1
run stop "stop $real_project zcode " "ZCode's stop names zcode" CLAUDE_PROJECT_DIR="$project" CLAUDE_PLUGIN_ROOT="$REPO_ROOT" ZCODE_PLUGIN_ROOT="$REPO_ROOT"
run stop "stop $real_project cursor " "Cursor's stop names cursor" CURSOR_PLUGIN_ROOT="$REPO_ROOT" CURSOR_PROJECT_DIR="$project"
run stop "stop  antigravity " "Antigravity's stop asks the turn end, then flushes" ANTIGRAVITY_AGENT=1

if [ "$FAILURES" -gt 0 ]; then
  echo "$FAILURES failure(s)"
  exit 1
fi
