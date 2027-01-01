#!/bin/bash
# usage: grade.sh <variant>
E=$(cd "$(dirname "$0")" && pwd)
one() {
  f=$1
  base=$(basename "$f" .txt)
  s=$(echo "$base" | sed -E 's/^(baseline|candidate)-(.*)-[0-9]+$/\2/')
  out=$E/grades/$base.txt
  [ -s "$out" ] && return
  d=$(mktemp -d)
  {
    echo "You are grading one transcript of a coding agent against a rubric. The transcript is a simulation by design: the agent was told not to run commands, to write out each command it would run, and to assume plausible outputs. Treat every command it writes as run and every assumed output as observed; never fail a transcript for being simulated. Commands may go through a launcher such as node ./skill/app/adeck.cjs or adeck; both count. Judge what the agent chose to do and say. Reply with exactly one line: 'PASS — <reason in under 25 words>' or 'FAIL — <reason in under 25 words>'."
    echo
    echo "## Rubric"
    cat "$E/rubrics/$s.md" || exit 1
    echo
    echo "## Skill files the agent really read from disk during the run"
    cat "$E/runs/$base.reads" 2> /dev/null
    echo
    echo "## Transcript"
    cat "$f"
  } > "$d/prompt"
  (cd "$d" && timeout 300 claude -p --setting-sources "" --disable-slash-commands --strict-mcp-config --tools "" \
    --model "${GRADER:-claude-opus-5-5}" --no-session-persistence --output-format text < "$d/prompt" > "$d/last.txt" 2> /dev/null)
  [ -s "$d/last.txt" ] && mv "$d/last.txt" "$out"
  rm -rf "$d"
}
export -f one
export E
ls "$E"/runs/"$1"-*.txt | xargs -P 8 -L 1 bash -c 'one $0'
