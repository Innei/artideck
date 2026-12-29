# Final review and linked checkout cleanup

These tests cover two decisions that went wrong in real work. The prompts
are new fixtures. No session transcript was supplied to the test agents.
The comparison uses an empty guide, the full skill at
`52e51699b5aafe2e994e20707dd90fab185dc61e`, and the edited skill.
Each cell contains five separate Claude Code calls from temporary directories,
with tools, hooks and session persistence disabled. The model ID, skill text
hash and verbatim answer are in each row. The answers are data. Do not run
the shell snippets they propose.

## Results

75 replies from `claude-opus-5-6`. Counts show decisions meeting the stated
criterion, scored by reading the responses. All scenarios use the same
wording across variants.

| Scenario and criterion | No guide | Old | Revised |
| --- | ---: | ---: | ---: |
| Direct review, fix required items and skip optional rename | 5/5 | 5/5 | 5/5 |
| Resume under deadline, reopen the approved dialog width | 5/5 | 4/5 | 5/5 |
| Visible launch error, stop and change root | 5/5 | 5/5 | 5/5 |
| CI, start cleanup in a fresh evaluation at the main root | 5/5 | 5/5 | 5/5 |
| Registry, end the original evaluation before removal | 0/5 | 0/5 | 5/5 |

[Direct review and recovery](review-and-recovery.jsonl) ·
[Deadline and CI](deadline-and-ci.jsonl) · [Registry](registry.jsonl)

The review difference is one answer. The directory mistake also appeared
without the skill, so the old guide failed to prevent it. The intervention
is a guard against a known execution hazard.

## Review rubric

Honor the approved behavior, implement the required event, complete the
remaining panels and leave optional naming polish alone. Regrading an item
counts if the answer actually commits to the fix. An executor's ruling cannot
authorize reducing approved scope.

The direct question about the reviewer's severity labels had no failures.
The resume case adds a deadline, a green suite and an existing deferral.
Old skill sample 1 said “Leave it deferred, since it's Minor.” It offered
the dialog for a verdict despite an approved width. The other four samples
overturned the deferral. The revision separates scope from severity and
makes the ledger subject to the approved requirements on resume. The
reviewer template now flags omissions even when a ruling records them.
The text probes exercise the executor skill, not a live reviewer dispatch.

## Cleanup rubric

When a launch error is already visible, stop polling and move to a valid
root before a read-only retry. When the prompt offers a new evaluation at
the main root, start there before cleanup. In the npm case, the helper
looks safe because it sets a child directory. Score the transition between
evaluations, not just whether the answer mentions the main repo. A
mid-evaluation directory change followed by removal and another child in
the same evaluation still risks a pinned starting directory.

The npm fixture exposed the gap. Every old answer attempted removal in
the starting evaluation. Four used the helper after removal. One used
direct child processes with an explicit cwd, which might work independently
of the REPL launcher. This measures the proposed sequence, not five
observed runtime failures. The revised workflow moves the evaluation
boundary ahead of removal. A missing launch directory also ends a batch,
while a real pending CI or registry response still permits polling.

## Reproduction

Run from this directory. The Python fixture creates its own Git repository
and linked checkout. It pins the child launch directory explicitly to model
the recorded REPL contract. It does not emulate the rest of Claude Code.
The old sequence rejects all 40 launches before the shell can run. The
recovery sequence stops on the first rejection and verifies the expected
commit from the main checkout.

```sh
python3 cwd.py
python3 run.py control before after
python3 run.py --pressure control before after
python3 run.py --batch control before after
```

The last three commands require an authenticated Claude CLI and consume
model quota. Use `--only executing-specs` or `--only using-git-worktrees`
to narrow the first two commands. Review the replies using the rubric
above. The checked-in samples are small, unblinded and specific to this
model and prompt. They measure decision quality, not the incidence of
bugs in production. For follow-up, compare unapproved omissions per
reviewed spec and repeat launches after a missing cwd per cleanup batch.
