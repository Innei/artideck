#!/bin/bash
# usage: MODEL=<model> run.sh <variant> <reps> <scenario>...
E=$(cd "$(dirname "$0")" && pwd)
M=${MODEL:-claude-opus-5-5}
one() {
  v=$1 s=$2 r=$3
  out=$E/runs/$v-$s-$r
  [ -f "$out.txt" ] && return
  d=$(mktemp -d)
  mkdir -p "$d/w/skill/app" && cp -R "$E/skills/$v/." "$d/w/skill/"
  python3 - "$E" "$v" "$s" > "$d/prompt" << 'PY'
import sys
E,v,s=sys.argv[1:4]
print(open(f"{E}/preamble.md").read().replace("{{SKILL}}",open(f"{E}/skills/{v}/SKILL.md").read().strip())+open(f"{E}/scenarios/{s}.md").read())
PY
  (cd "$d/w" && timeout 600 claude -p --setting-sources "" --disable-slash-commands --strict-mcp-config \
    --tools Read --model "$M" --no-session-persistence --output-format stream-json --verbose < "$d/prompt" > "$d/events.jsonl" 2> "$d/err.txt")
  python3 - "$d/events.jsonl" "$out" << 'PY'
import sys,json
reads=[];res=None
for l in open(sys.argv[1]):
  try:o=json.loads(l)
  except Exception:continue
  if o.get('type')=='assistant':
    for c in o['message'].get('content',[]):
      if c.get('type')=='tool_use' and c.get('name')=='Read':
        p=c['input'].get('file_path','')
        if 'skill/' in p: reads.append(p.split('skill/')[-1])
  if o.get('type')=='result': res=o.get('result')
if res:
  open(sys.argv[2]+'.reads','w').write('\n'.join(reads)+'\n')
  open(sys.argv[2]+'.txt','w').write(res)
PY
  [ -f "$out.txt" ] || echo "FAILED $v $s $r: $(tail -c 300 "$d/err.txt")" >&2
  rm -rf "$d"
}
export -f one
export E M
v=$1 reps=$2
shift 2
for s in "$@"; do for r in $(seq 1 "$reps"); do echo "$v $s $r"; done; done | xargs -P "${JOBS:-8}" -L 1 bash -c 'one $0 $1 $2'
