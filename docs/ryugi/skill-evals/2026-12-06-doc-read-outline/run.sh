#!/bin/bash
# usage: run.sh <arm:base|cand> <scenario> <rep>
arm=$1 s=$2 r=$3
E=/tmp/docread-eval
case $arm in base) W=/Users/innei/git/innei-repo/ryugi/.worktrees/doc-read-base;; cand) W=/Users/innei/git/innei-repo/ryugi/.worktrees/doc-read-outline;; esac
out=$E/runs/$arm-$s-$r.jsonl
[ -s "$out" ] && exit 0
A=(); while IFS= read -r l || [ -n "$l" ]; do A+=("$l"); done < $E/allowed.txt
cd /tmp/docread-proj && timeout 1200 claude -p --plugin-dir "$W" --setting-sources "" --strict-mcp-config \
  --model ${MODEL:-claude-opus-5-5} --no-session-persistence --output-format stream-json --verbose --max-turns 45 \
  --allowedTools "${A[@]}" < $E/scenarios/$s.md > "$out.tmp" 2> $E/runs/$arm-$s-$r.err
mv "$out.tmp" "$out"
