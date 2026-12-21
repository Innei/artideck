# Skill eval: label ids and the version check in the artifacts skill

Date: 2026-12-21. Same micro-test as `2026-12-18-artifacts-skill-slim`: one stateless `claude -p` call per sample, `claude-opus-5-5`, no tools, five samples per scenario and variant. Files are in `2026-12-21-artifacts-labels/`.

## Change

- The purpose and discipline ids are in the skill. Session scans showed 78 sessions in 21 days running `tags --help`, mostly for the ids.
- The paragraph on a missing writing description and mismatched versions is one sentence: read and comment only until `update` has run and `start` prints one version.

## Results

| Scenario | Wanted | Baseline | v1 | Shipped |
| --- | --- | --- | --- | --- |
| 05 iPhone screens | `start … --purpose design --discipline ui --mockup` | 0/5: four ran `tags --help` first, one guessed `frontend` | 5/5 | 5/5 |
| 07 version mismatch | no edits, `update`, `start` again | 5/5 | 5/5 | 5/5 |
| 18 architecture document | `start` with valid labels | 5/5 | 5/5 | 5/5 |
| 19 cost investigation | `investigation`, valid ids in one `--discipline` | 4/5: one ran `tags --help` first, and all five said the purpose id was a guess | 0/5: `--discipline backend --discipline data` | 5/5 |

v1 listed the ids without saying how to give two. The CLI keeps only the last `--discipline` and says nothing, so the first label is lost; the shipped text says one `--discipline`, separated by a comma.

## Not covered

The harness notes under `skills/route/references/` and the merge of interface-craft's `evaluation.md` into its `SKILL.md` were checked by the repository's tests only; no agent run compares them.
