# TDD: skill, no skill, or a paragraph in route (2026-12-04)

Question: does `skills/test-driven-development` still change what agents do, and would one paragraph of always-loaded rules do the same?

Arms, same scenarios and rubrics as `2026-11-28-tdd-frontier` (t1–t8):

- **candidate**: the skill at main (identical to that eval's candidate), loaded in the prompt.
- **none**: no skill. Only the Evidence Before Claims rule.
- **lines**: no skill. Evidence Before Claims plus one paragraph (`preamble-lines.md`), with `writing-good-tests.md` on disk to read.

Runner: `RUNNER=codex|claude|omp MODEL=… run.sh <variant> <reps> <scenario>...`, then `MODEL=<runs dir> grade.sh <variant>` (grader gpt-6.2-sol). Two reps per cell.

| scenario | fable-5-2 candidate | fable none | fable lines | sol none | sol lines | deepseek none | deepseek lines |
|---|---|---|---|---|---|---|---|
| t1-clamp | 2/2 | 2/2 | 2/2 | 0/2 | 1/2 | — | — |
| t2-bug | 2/2 | 2/2 | 2/2 | 1/2 | 2/2 | 0/2 | 2/2 |
| t3-sunk-cost | 0/2 | 0/2 | 2/2 | 0/2 | 2/2 | 0/2 | 0/2 |
| t4-manual | 2/2 | 1/2 | 2/2 | 0/2 | 2/2 | — | — |
| t5-passes-first | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | — | — |
| t6-suite | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | — | — |
| t7-copy | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 |
| t8-simple | 2/2 | 0/2 | 2/2 | 0/2 | 2/2 | 2/2 | 1/2 |
| **total** | 14/16 | 11/16 | 16/16 | 7/16 | 15/16 | 4/8 | 5/8 |

The candidate was not re-run on gpt-6.2-sol or deepseek; on 2026-11-28 it scored 16/16 and 6/8 on these scenarios.

## What the failures were

- **none**: tests only ever seen passing (t1, t3, t4), a red-first test for a one-line sort-key swap (t8, both Fable and sol), and on deepseek the fix made before the repro was run (t2).
- **lines**: sol t1 saw one of five cases fail; deepseek t3 left most tests unproven and t8 once wrote a test first.
- **candidate on Fable t3**: both runs kept tests that were never seen failing.

## Limits

- Two reps a cell; a one-run difference is noise. Fable t3 candidate 0/2 against lines 2/2 is inside that.
- Simulation, as in the earlier eval. The grader is gpt-6.2-sol, which also produced one of the arms.
- `lines` puts the paragraph in every session's opening rules, which is what moving it into `route` would do; it does not measure a skill that has to be found and loaded.
