#!/bin/bash
# usage: run.sh <reps> <scenario>...   (arms: base = origin/main skills, cand = this working tree)
set -u
E=$(cd "$(dirname "$0")" && pwd)
W=$(cd "$E/../../../.." && pwd)
X=${EVAL_DIR:-/tmp/adeck-route-small-eval}
M=${MODEL:-gpt-6.1-sol}
EFFORT=${EFFORT:-medium}
F=$(cd "$E/../2026-12-08-codex-route-inject/fixtures" && pwd)
mkdir -p "$X/runs"
cargo build --quiet --release --manifest-path "$W/hook/Cargo.toml"
for arm in base cand; do
  P=$X/market-$arm
  if [ ! -d "$P/plugin" ]; then
    mkdir -p "$P/.agents/plugins" "$P/plugin"
    if [ "$arm" = base ]; then
      git -C "$W" archive origin/main | tar -x -C "$P/plugin"
    else
      rsync -a --exclude node_modules --exclude .git --exclude 'hook/target' "$W/" "$P/plugin/"
    fi
    rm -rf "$P/plugin/ios" "$P/plugin/docs" "$P/plugin/tests"
    printf '%s' "{\"name\":\"adeck-$arm\",\"owner\":{\"name\":\"eval\"},\"plugins\":[{\"name\":\"adeck\",\"source\":{\"source\":\"local\",\"path\":\"./plugin\"},\"policy\":{\"installation\":\"AVAILABLE\",\"authentication\":\"ON_INSTALL\"}}]}" > "$P/.agents/plugins/marketplace.json"
  fi
  H=$X/home-$arm
  if [ ! -f "$H/auth.json" ]; then
    mkdir -p "$H" && cp ~/.codex/auth.json "$H/"
    CODEX_HOME=$H codex plugin marketplace add "$P" > /dev/null
    CODEX_HOME=$H codex plugin add "adeck@adeck-$arm" > /dev/null
  fi
done
one() {
  arm=$1 s=$2 r=$3
  out=$X/runs/$arm-$s-$r
  [ -s "$out.events.jsonl" ] && return
  d=$(mktemp -d)
  fx=$s
  [ -d "$E/fixtures/$s" ] && fx=$E/fixtures/$s || fx=$F/$s
  cp -R "$fx/." "$d/" 2> /dev/null
  git -C "$d" init -q && git -C "$d" add -A && git -C "$d" -c user.name=e -c user.email=e@e commit -qm init --allow-empty
  [ -d "$E/dirty/$s" ] && cp -R "$E/dirty/$s/." "$d/"
  (cd "$d" && RYUGI_HOOK_BIN=$W/hook/target/release/adeck-hook CODEX_HOME=$X/home-$arm timeout 300 codex exec --skip-git-repo-check --dangerously-bypass-hook-trust \
    -s read-only -m "$M" -c model_reasoning_effort="\"$EFFORT\"" --json -o "$out.last.txt" - < "$E/scenarios/$s.md" > "$out.events.jsonl" 2> "$out.err.txt")
  rm -rf "$d"
}
export -f one
export E W X M EFFORT F
reps=$1
shift
for s in "$@"; do for r in $(seq 1 "$reps"); do for arm in base cand; do echo "$arm $s $r"; done; done; done | xargs -P 6 -L 1 bash -c 'one $0 $1 $2'
