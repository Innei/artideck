#!/bin/bash
# usage: MODEL=<model> run.sh <variant> <reps> <scenario>...
E=$(cd "$(dirname "$0")" && pwd)
M=${MODEL:-claude-opus-5-5}
one() {
  v=$1 s=$2 r=$3
  t=${s%%-*}
  out=$E/runs/$v-$s-$r
  [ -f "$out/done" ] && return
  d=$(mktemp -d)
  mkdir -p "$d/w/.guide" "$d/w/assets"
  cp "$E/guides/$v/$t-topics/"*.md "$d/w/.guide/" 2> /dev/null
  python3 - "$E" "$v" "$s" "$t" > "$d/prompt" << 'PY'
import sys
E,v,s,t=sys.argv[1:5]
print(open(f"{E}/preamble.md").read().replace("{{GUIDE}}",open(f"{E}/guides/{v}/{t}.md").read())+open(f"{E}/scenarios/{s}.md").read())
PY
  (cd "$d/w" && timeout 900 claude -p --setting-sources "" --disable-slash-commands --strict-mcp-config \
    --tools Read,Write,Edit --permission-mode acceptEdits --model "$M" --no-session-persistence \
    --output-format stream-json --verbose < "$d/prompt" > "$d/events.jsonl" 2> "$d/err.txt")
  rm -rf "$out" && mkdir -p "$out"
  python3 - "$d/events.jsonl" "$out/info.json" << 'PY'
import sys,json
topics=[];res=None;usage=None
for l in open(sys.argv[1]):
  try:o=json.loads(l)
  except Exception:continue
  if o.get('type')=='assistant':
    for c in o['message'].get('content',[]):
      if c.get('type')=='tool_use' and c.get('name')=='Read':
        p=c['input'].get('file_path','')
        if '.guide/' in p: topics.append(p.split('.guide/')[-1])
  if o.get('type')=='result': res=o.get('result');usage={k:o.get(k) for k in('num_turns','duration_ms')}
json.dump({'topics':sorted(set(topics)),'final':res,'usage':usage},open(sys.argv[2],'w'),ensure_ascii=False,indent=1)
PY
  rm -rf "$d/w/.guide" && cp -R "$d/w/." "$out/" && touch "$out/done" || echo "FAILED $v $s $r: $(tail -c 300 "$d/err.txt")" >&2
  rm -rf "$d"
}
export -f one
export E M
v=$1 reps=$2
shift 2
for s in "$@"; do for r in $(seq 1 "$reps"); do echo "$v $s $r"; done; done | xargs -P "${JOBS:-8}" -L 1 bash -c 'one $0 $1 $2'
