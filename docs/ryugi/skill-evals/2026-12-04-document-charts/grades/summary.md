# Document charts eval, 2026-12-04

Guide: `skills/candidate/authoring.md` (the chart bullet shipped with @haklex/* 0.69.0) against `skills/baseline/authoring.md` (bar|line|area|pie). Six data-writing scenarios; none names a chart type. Graded by `grade.ts` with haklex `validateChartSpec`; per-run rows in `results.json`.

| Agent / guide | Runs | Charts | Invalid specs | New types used |
| --- | --- | --- | --- | --- |
| Claude, baseline | 6 | 12 | 0 | none (bar, pie only) |
| Claude, candidate | 12 | 22 | 0 | slope 2/2 commit-mix, radar 2/2 package-compare, treemap 2 (bundle, pkg-ranking), beeswarm 1/2 file-sizes, split 1, horizontal bar 9 |
| Codex, candidate | 30 | 27 | 0 | slope 5/5 commit-mix, split 1/5 languages; every other chart a horizontal bar; 3 languages runs drew no chart |
| Claude, candidate2 | 6 | 13 | 0 | slope, radar, treemap 2, beeswarm: the same picks as candidate |
| Codex, candidate2 | 30 | 35 | 0 | slope 5/5 commit-mix, split 2/5 and pie 1/5 languages, a grouped histogram once in file-sizes; every other chart a horizontal bar |

- Every spec any agent wrote validated, including group, rest, normalize, scale, highlight and refs.
- Claude reaches for the new types where the data's shape asks for them. Codex writes one chart per document and defaults to a horizontal bar of the deciding metric, with a table beside it; only slope changed its choice.
- Nobody picked waffle or sunburst; languages went to pie or horizontal bar, bundle to treemap or horizontal bar.
- The charts from these runs render in the 0.69.0 viewer (isolated hub, ryugi-cloud d3e69e8e build).

## Round 2: candidate2

`skills/candidate2/authoring.md` adds to each type what shape of data it shows (slope: every row's change and rank move at once; treemap: big parts and long tail together; radar: a few items across several measures; beeswarm: the spread of many items) and tells the agent to pick per chart, without naming content. Codex ran 5 reps of both guides.

- Codex barely moved: bundle, package-compare, pkg-ranking and file-sizes stay a horizontal bar in 19 of 20 candidate2 runs. Only languages shifted toward split.
- Reaching radar or treemap from Codex would take naming which content goes to which type, which the skill docs rule out. The shipped guide stays as candidate.
