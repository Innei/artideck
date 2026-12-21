#!/bin/bash
# usage: MODEL=<model> run.sh <suite> <variant> <reps> <scenario>...
E=$(cd "$(dirname "$0")" && pwd)
M=${MODEL:-claude-opus-5-5}
one() {
  u=$1 v=$2 s=$3 r=$4
  out=$E/$u/runs/$M/$v-$s-$r.txt
  [ -s "$out" ] && return
  d=$(mktemp -d)
  mkdir -p "$d/skill" "$E/$u/runs/$M"
  cp "$E/$u/skills/$v/"*.md "$d/skill/"
  python3 - "$E/$u" "$v" "$s" > "$d/prompt" << 'PY'
import sys
E,v,s=sys.argv[1:4]
print(open(f"{E}/preamble.md").read().replace("{{SKILL}}",open(f"{E}/skills/{v}/SKILL.md").read())+"\n"+open(f"{E}/scenarios/{s}.md").read())
PY
  (cd "$d" && timeout 900 claude -p --setting-sources "" --disable-slash-commands --strict-mcp-config \
    --tools Read --model "$M" --no-session-persistence < "$d/prompt" > "$d/last.txt" 2> "$d/err.txt") \
    && [ -s "$d/last.txt" ] && mv "$d/last.txt" "$out" || echo "FAILED $u $v $s $r: $(tail -c 300 "$d/err.txt" "$d/last.txt")" >&2
  rm -rf "$d"
}
export -f one
export E M
u=$1 v=$2 reps=$3
shift 3
for s in "$@"; do for r in $(seq 1 "$reps"); do echo "$u $v $s $r"; done; done | xargs -P "${JOBS:-6}" -L 1 bash -c 'one $0 $1 $2 $3'
