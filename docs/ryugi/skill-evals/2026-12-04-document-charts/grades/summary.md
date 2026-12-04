# Document charts eval, 2026-12-04

Guide: `skills/candidate/authoring.md` (the chart bullet shipped with @haklex/* 0.69.0) against `skills/baseline/authoring.md` (bar|line|area|pie). Six data-writing scenarios; none names a chart type. Graded by `grade.ts` with haklex `validateChartSpec`; per-run rows in `results.json`.

| Agent / guide | Runs | Charts | Invalid specs | New types used |
| --- | --- | --- | --- | --- |
| Claude, baseline | 6 | 12 | 0 | none (bar, pie only) |
| Claude, candidate | 12 | 22 | 0 | slope 2/2 commit-mix, radar 2/2 package-compare, treemap 2 (bundle, pkg-ranking), beeswarm 1/2 file-sizes, split 1, horizontal bar 9 |
| Codex, candidate | 12 | 11 | 0 | slope 2/2 commit-mix, horizontal bar 9; no radar, treemap, beeswarm, waffle or sunburst |

- Every spec any agent wrote validated, including group, rest, normalize, scale, highlight and refs.
- Claude reaches for the new types where the data's shape asks for them. Codex writes one chart per document and defaults to a horizontal bar of the deciding metric, with a table beside it; only slope changed its choice.
- Nobody picked waffle or sunburst; languages went to pie or horizontal bar, bundle to treemap or horizontal bar.
- The charts from these runs render in the 0.69.0 viewer (isolated hub, ryugi-cloud d3e69e8e build).
