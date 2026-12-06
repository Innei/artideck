#!/bin/bash
# usage: RUNNER=codex|claude|omp MODEL=<model> run.sh <variant> <reps> <scenario>...
E=$(cd "$(dirname "$0")" && pwd)
H=${RYUGI_EVAL_CODEX_HOME:-/tmp/ryugi-eval-codex-home}
RUNNER=${RUNNER:-claude}
M=${MODEL:?set MODEL}
D=$(basename "$M")
[ "$RUNNER" = omp ] && D=omp-$D
mkdir -p "$E/runs/$D"
one() {
  v=$1 s=$2 r=$3
  out=$E/runs/$D/$v-$s-$r.txt
  [ -s "$out" ] && return
  d=$(mktemp -d)
  mkdir -p "$d/skill"
  cp "$E/skills/$v/"*.md "$d/skill/" 2> /dev/null
  python3 - "$E" "$v" "$s" > "$d/prompt" << 'PY'
import os,sys
E,v,s=sys.argv[1:4]
p=f"{E}/skills/{v}/SKILL.md"
pre=open(f"{E}/preamble-{v}.md").read().replace("{{SKILL}}",open(p).read() if os.path.exists(p) else "")
print(pre+"\n"+open(f"{E}/scenarios/{s}.md").read())
PY
  case $RUNNER in
    codex)
      (cd "$d" && CODEX_HOME=$H timeout 600 codex exec --skip-git-repo-check --ephemeral -s read-only \
        -m "$M" -c model_reasoning_effort='"medium"' --json -o "$d/last.txt" - < "$d/prompt" > "$d/events.jsonl" 2> "$d/err.txt")
      grep -o '"command":"[^"]*skill/[^"]*"' "$d/events.jsonl" | sort -u > "$d/reads"
      ;;
    claude)
      (cd "$d" && timeout 900 claude -p --setting-sources "" --disable-slash-commands --strict-mcp-config \
        --tools Read --model "$M" --no-session-persistence --output-format stream-json --verbose \
        < "$d/prompt" > "$d/events.jsonl" 2> "$d/err.txt")
      python3 - "$d/events.jsonl" "$d/last.txt" "$d/reads" << 'PY'
import sys,json
ev,out,reads=sys.argv[1:4]
res=None; rd=set()
for l in open(ev):
  try: o=json.loads(l)
  except Exception: continue
  if o.get("type")=="result" and o.get("subtype")=="success": res=o.get("result")
  if o.get("type")=="assistant":
    for c in o["message"].get("content",[]):
      if c.get("type")=="tool_use" and c.get("name")=="Read":
        p=c["input"].get("file_path","")
        if "/skill/" in p: rd.add("Read "+p.split("/skill/")[-1])
if res: open(out,"w").write(res)
open(reads,"w").write("\n".join(sorted(rd))+("\n" if rd else ""))
PY
      ;;
    omp)
      (cd "$d" && timeout 900 omp -p --no-session --no-skills --no-extensions --no-context-files --no-rules --no-lsp \
        --tools read --model "$M" --thinking high @prompt "Follow the instructions in the attached prompt file." 2> "$d/err.txt" | grep -v '^Working\.\.\.$' > "$d/last.txt")
      : > "$d/reads"
      ;;
  esac
  if [ -s "$d/last.txt" ]; then
    mv "$d/reads" "$E/runs/$D/$v-$s-$r.reads"
    mv "$d/last.txt" "$out"
  else
    echo "FAILED $v $s $r: $(tail -2 "$d/err.txt")" >&2
  fi
  rm -rf "$d"
}
export -f one
export E H M D RUNNER
v=$1 reps=$2
shift 2
for s in "$@"; do for r in $(seq 1 "$reps"); do echo "$v $s $r"; done; done | xargs -P 6 -L 1 bash -c 'one $0 $1 $2'
