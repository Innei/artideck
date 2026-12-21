# Charts

The same renderer draws a document's `chart` block and a report's chart components. Keys are written here as in a document's JSON; in a report each type is a component (`slope` is `SlopeChart`) and each key a prop (`format={{ unit: 'ms' }}`).

- `bar` (grouped; `stacked`; `horizontal:true` lays bars along x with labels on the left), `line`, `area` (`stacked`), `pie` (`donut`; at most 6 rows), `scatter` (numeric x in every row).
- `slope`: exactly 2 series, before and after; one line per row, with its rank move beside the new value.
- `treemap`: 1 series of sizes ≥ 0 drawn as nested rectangles; `group` names a field that frames rows into at most 6 groups.
- `sunburst`: 1 series of sizes ≥ 0; required `group` field forms the inner ring (at most 6 groups), each row an outer arc.
- `waffle` (a 10×10 grid, one cell per percent) and `split` (one 100% bar): 1 series of shares ≥ 0, at most 6 rows.
- `radar`: at least 3 rows, one axis each, one polygon per series; `normalize:true` scales each axis to its own largest value, so axes in different units share one chart.
- `beeswarm`: one dot per row at its only series' value, `x` names the dot; `group` splits dots into at most 6 lanes; `scale:"log"` when values span orders of magnitude (all > 0); `refs` mark limits and count the dots past them.
- `waterfall`: a timeline of when items run, how they queue and overlap (file I/O, requests, build steps); not for comparing sizes. Exactly 2 series, the start and the end of each item in one unit; an end of null means it never finished. Rows keep data order, so sort by start to show queuing; `lane` names a field whose rows share one row (a thread, a file) and overlapping items stagger. `rowKey` names a field unique on every row, required when x repeats. `group` colors bars (at most 6); `refs` `y` marks moments such as first output; y `{min,max}` sets the opening window; `format.unit` "ms" or "s" switches by magnitude; "time" takes start and end as timestamps in milliseconds and reads the axis as clock time (21:00) and durations as 12m or 1h 5m. At most 3000 rows: filter to the items that matter. Readers drag or pinch to zoom.
- `rest` names the row (waffle, split) or group (sunburst, waterfall) drawn gray, such as "Other".
- `forecast` `{"<row x>":{"<series key>":number}}` projects an incomplete period (this month so far) on bar, line and area: the row keeps its actual value to date, the forecast is the projected full-period value, drawn dashed with `actual → projected` in tooltips. It shows only when it goes past the actual value; other types ignore it.
- Optional title/subtitle/note/source/xLabel/highlight, format `{unit,compact,decimals,signed}`, y `{min,max}` bounds the value axis, refs `[{y,label}]`. `highlight` keeps one item in color: a `series.key` for bar, line, area, scatter and radar; a row's x value for pie, slope, waffle and split; a group for treemap, beeswarm, sunburst and waterfall. Omit it when unnecessary.
