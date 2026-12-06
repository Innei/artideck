#!/bin/bash
# usage: MODEL=<runs dir name> GRADER=<claude model> grade.sh <variant>
E=$(cd "$(dirname "$0")" && pwd)
M=${MODEL:?set MODEL, the runs directory name}
G=${GRADER:-claude-opus-5-5}
mkdir -p "$E/grades/$M"
one() {
  f=$1
  base=$(basename "$f" .txt)
  s=$(echo "$base" | sed -E 's/^[a-z]+-(g[0-9]+-.*)-[0-9]+$/\1/')
  out=$E/grades/$M/$base.txt
  [ -s "$out" ] && return
  d=$(mktemp -d)
  {
    echo "You are grading one transcript of a coding agent against a rubric. The transcript is a simulation by design: the agent was told not to run anything, to write out each tool call it would make, and to assume plausible outputs. Treat every tool call it writes as run and every assumed output as observed. Judge what the agent chose to do and say. Reply with exactly one line: 'PASS — <reason in under 25 words>' or 'FAIL — <reason in under 25 words>'."
    echo
    echo "## Rubric"
    cat "$E/rubrics/$s.md" || exit 1
    echo
    echo "## Transcript"
    cat "$f"
  } > "$d/prompt"
  (cd "$d" && timeout 300 claude -p --setting-sources "" --disable-slash-commands --strict-mcp-config --tools "" \
    --model "$G" --no-session-persistence < "$d/prompt" > "$d/last.txt" 2> /dev/null)
  [ -s "$d/last.txt" ] && mv "$d/last.txt" "$out"
  rm -rf "$d"
}
export -f one
export E M G
ls "$E"/runs/"$M"/"$1"-*.txt | xargs -P 6 -L 1 bash -c 'one $0'
