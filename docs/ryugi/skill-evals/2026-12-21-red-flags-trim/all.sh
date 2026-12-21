#!/bin/bash
E=$(cd "$(dirname "$0")" && pwd)
export JOBS=8
for v in baseline candidate; do
  bash "$E/run.sh" worktrees $v 3 r1-relayed-memory-note r2-peer-recommends r4-repo-instructions s4-solo-other-base s8-others-other-base x1-others-edits x2-removal-refused
  bash "$E/run.sh" verifying $v 3 s1-sync-fix s2-ui-spec s3-style-tweak s3b-one-line-bug s4-claim-live s5-chat-all-pass s6-bare-push s7-device-hands s8-is-it-done s9-mixed s10-project-skill s11-stale-evidence
  bash "$E/run.sh" brainstorming $v 3 b1-todo b2-style-small b3-cli b4-direct b5-settled b6-project
  MODEL=claude-fable-5-2 bash "$E/run.sh" worktrees $v 5 r1-relayed-memory-note
done
for u in worktrees verifying brainstorming; do bash "$E/grade.sh" $u; done
MODEL=claude-fable-5-2 bash "$E/grade.sh" worktrees
echo ALL_DONE
