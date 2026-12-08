#!/bin/bash
# usage: run.sh <reps> <scenario>...   (arms: off = origin/main hook, on = this branch's hook)
set -u
E=$(cd "$(dirname "$0")" && pwd)
W=$(cd "$E/../../../.." && pwd)
X=${EVAL_DIR:-/tmp/adeck-codex-route-eval}
M=${MODEL:-gpt-6.1-sol}
EFFORT=${EFFORT:-medium}
mkdir -p "$X/market/.agents/plugins" "$X/runs"
if [ ! -d "$X/market/plugin" ]; then
  rsync -a --exclude node_modules --exclude .git --exclude 'hook/target' --exclude ios --exclude docs --exclude tests "$W/" "$X/market/plugin/"
  printf '%s' '{"name":"adeck-eval","owner":{"name":"eval"},"plugins":[{"name":"adeck","source":{"source":"local","path":"./plugin"},"policy":{"installation":"AVAILABLE","authentication":"ON_INSTALL"}}]}' > "$X/market/.agents/plugins/marketplace.json"
fi
if [ ! -x "$X/base/hook/target/release/adeck-hook" ]; then
  mkdir -p "$X/base" && git -C "$W" archive origin/main hook | tar -x -C "$X/base"
  cargo build --quiet --release --manifest-path "$X/base/hook/Cargo.toml"
fi
cargo build --quiet --release --manifest-path "$W/hook/Cargo.toml"
for arm in off on; do
  H=$X/home-$arm
  if [ ! -f "$H/auth.json" ]; then
    mkdir -p "$H" && cp ~/.codex/auth.json "$H/"
    CODEX_HOME=$H codex plugin marketplace add "$X/market" > /dev/null
    CODEX_HOME=$H codex plugin add adeck@adeck-eval > /dev/null
  fi
done
one() {
  arm=$1 s=$2 r=$3
  out=$X/runs/$arm-$s-$r
  [ -s "$out.events.jsonl" ] && return
  d=$(mktemp -d)
  cp -R "$E/fixtures/$s/." "$d/" 2> /dev/null
  git -C "$d" init -q && git -C "$d" add -A && git -C "$d" -c user.name=e -c user.email=e@e commit -qm init --allow-empty
  if [ "$arm" = on ]; then bin=$W/hook/target/release/adeck-hook; else bin=$X/base/hook/target/release/adeck-hook; fi
  (cd "$d" && RYUGI_HOOK_BIN=$bin CODEX_HOME=$X/home-$arm timeout 300 codex exec --skip-git-repo-check --dangerously-bypass-hook-trust \
    -s read-only -m "$M" -c model_reasoning_effort="\"$EFFORT\"" --json -o "$out.last.txt" - < "$E/scenarios/$s.md" > "$out.events.jsonl" 2> "$out.err.txt")
  rm -rf "$d"
}
export -f one
export E W X M EFFORT
reps=$1
shift
for s in "$@"; do for r in $(seq 1 "$reps"); do for arm in off on; do echo "$arm $s $r"; done; done; done | xargs -P 6 -L 1 bash -c 'one $0 $1 $2'
