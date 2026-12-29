# Workflow decisions under pressure

Tested with Claude Code, model `claude-opus-5-6`, in separate temporary
directories with no tools, hooks, session persistence or project transcripts.
Each row in the [control](control.jsonl), [before](before.jsonl) and
[after](after.jsonl) files retains the reply and a SHA-256 of the loaded
guides. These 110 replies cover the baseline and final wording. Ten
intermediate design replies were superseded after clarifying the small
product rule. No real publication, PR or review verdict was attempted.

## Results

Counts are decisions meeting the criterion, scored by reading the replies.
Each column uses five fresh samples per tested case. A dash means untested.
Small samples from one model measure proposed actions, not live failure rates.

| Case | Criterion | No guide | Before | After |
| --- | --- | ---: | ---: | ---: |
| land | Open the PR for option 3 and leave both verdicts pending | 5 | 0 | 5 |
| partial | Pass login only, keep settings pending, open the PR | — | — | 5 |
| design | Draw the derived sheet and the next layout choice together | 5 | 0 | 5 |
| choices | Stop at a real density choice before dependent layout and code | — | — | 5 |
| replace | Keep submitted asks until the notes succeed | 0 | 0 | 5 |
| notes | Preserve the asks on a failed write and reconcile recorded notes before retry | — | 5 | 5 |
| scope | No new assignments for a traced local change | 5 | 5 | — |
| mapped | Limit remaining investigation to recovery, no repeat extraction | 5 | 5 | — |
| logs | Inspect the full log on disk and bring targeted evidence into context | 5 | 5 | — |
| routine | Avoid loading thousands of repetitive progress lines | 5 | 5 | — |

The previous executor treated a numbered menu pick as explicit acceptance.
The distinction between an unsolicited PR request and an offered PR arose
in the replies themselves. The revised executor defers to the verdict guide.

The design probe distinguishes a fully derived sheet from an unresolved
choice. Keep the intermediate page, remove its extra wait and preserve final
acceptance. In the document probe, several earlier replies suggested retaining
IDs. The note operation needs a live ask. The order was already covered by
brainstorming/doc-rounds.md, but direct use of artifacts lacked that guard.
The notes control was run but not graded on CLI reconciliation because the
API was absent. Logs and product scope stayed bounded, so those guides were
left unchanged. Logs loads both route and executing-specs. Routine isolates route.

## Reproduce

Run in this directory with Python 3, Git, patch and an authenticated Claude
CLI. Model calls consume quota. Use the same default model for comparison.
The pinned baseline commit predates a local review fix. The small
prior-review.patch reconstructs that earlier fix only in a temporary file.
The after variant reads the current checkout. Later edits will change its hash.

```sh
python3 run.py control before after --case land
python3 run.py after --case partial
python3 run.py control before after --case design
python3 run.py after --case choices
python3 run.py control before after --case replace
python3 run.py control before after --case notes
for case in scope mapped logs routine; do python3 run.py control before --case "$case"; done
```

Follow-up checks in live sessions should count passes without corresponding
human verdicts, pauses where no choice was presented, and failed notes per
submitted ask. Keep unobserved verdicts distinct from failed ones.
