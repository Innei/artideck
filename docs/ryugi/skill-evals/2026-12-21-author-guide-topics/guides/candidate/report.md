# Report writing

A report is data and presentation kept apart. Each data source is a program that prints JSON (a Node script by default, or any language through `run` and `build`); the report is `report.tsx`, one default-exported component built only from `@ryugi/report` that imports the data it draws.

```
report/<id>/
  report.tsx
  sources/<source-id>/source.json
  sources/<source-id>/<script>  collect.mjs, or main.go, src/main.rs, collect.py with run
  data/<source-id>.json        written by the hub when a source runs; never write it by hand
  assets/<file>.png            images the report shows (png, jpg, gif, webp, avif, svg)
```

## Data sources

`sources/<source-id>/source.json`: `{ "title": "Commits per day", "description": "main branch, last 30 days", "input": "git history of the repo", "script": "collect.mjs", "args": ["--days", "30"], "schedule": "0 9 * * 1-5" }`. `title` and `script` are required; `script` is the source's main file, a path inside its folder (`collect.mjs`, `src/main.rs`), and the file its panel shows. Without `run` it must be a `.mjs`, `.js` or `.cjs` file and runs under the hub's Node. Source ids are kebab-case.

A source in Go, Rust, Python or any other program names its command in `run` and, when it is compiled, `build`: read the `languages` topic.

A script runs with the project root as cwd, so it can use the project's `node_modules`. It gets the hub's env with the project's `.env` and `.env.local` laid over it; read secrets and machine paths from env or `args`, never write them into the source. A run must print one JSON value on stdout (at most 2 MB; the whole report's data at most 10 MB) and exit 0 within 60 s. Do the aggregation in the source: the report only draws. A stderr line `ryugi:input <text>` replaces the input shown in the panel for that run, such as the commit the data was read at; other stderr is shown when the run fails.

Run sources with `adeck report refresh --artifact report/<id>` (all) or with `--only <source-id>` (one). The hub runs them, one run per source at a time, and writes `data/<source-id>.json`. Refresh after adding or changing a source, and before `check`. Reports fetched from someone else's Cloud link are read-only: never run their sources.

When a source fails or its data stops updating, read `adeck report logs --artifact report/<id>` first. Write diagnostics a fix needs to stderr.

`schedule` is optional: a 5-field cron expression (minute hour day-of-month month weekday, in the machine's local time; `*`, lists, ranges and `/step`, weekday 0 or 7 is Sunday) for sources whose data goes stale on its own. The hub runs a scheduled source on this machine at those times while it is running; a time missed while it was off runs once when it starts. After adding or changing a schedule, refresh once so the hub takes the new times. A scheduled run is a refresh like any other, and a published report picks up the new data through auto-publish. Leave it out for data that only changes when the agent changes the report.

`adeck cron` lists the scheduled sources and pauses, runs or reschedules them (`adeck cron --help`).

## report.tsx

```tsx
import {
  BarChart,
  Grid,
  Report,
  Section,
  Stat,
  Table,
  useMemo,
  useState,
  Param,
} from '@ryugi/report';
import days from './data/commits-per-day.json';

export default function Commits() {
  const [span, setSpan] = useState(14);
  const shown = useMemo(() => days.slice(-span), [span]);
  return (
    <Report title="Ryugi commits" caption="main branch">
      <Param label="Window" min={7} max={30} unit="days" value={span} onChange={setSpan} />
      <Grid columns={3}>
        <Stat
          id="total"
          source="commits-per-day"
          title="Commits"
          value={shown.reduce((sum, day) => sum + day.commits, 0)}
        />
      </Grid>
      <Section id="daily" title="Per day">
        <BarChart
          id="per-day"
          source="commits-per-day"
          title="Commits per day"
          data={shown}
          x="date"
          series={[{ key: 'commits', label: 'Commits' }]}
        />
        <Table
          id="days"
          source="commits-per-day"
          title="Days"
          rows={shown}
          rowKey="date"
          columns={[{ key: 'date' }, { key: 'commits', align: 'right' }]}
        />
      </Section>
    </Report>
  );
}
```

Imports come only from `@ryugi/report` and `./data/<source-id>.json` (default import; the source must exist). JSX uses SDK components only: no `div`, `img`, `a` or other native elements, no network calls, `document` / `window` / `location` / `navigator` / storage access, `globalThis`, `eval`, `Function`, `.constructor`, `import()` / `require()` or timers. Words in text and strings are fine; the check reads code. The page cannot reach the network either way. `report.tsx` stays under 64 KB; put data in a source. Derive with `useMemo` and plain expressions; keep state in `useState`.

Every Stat, chart, Table, Callout, Image and Section needs an `id`: kebab-case, unique in the report, and stable across edits, since comments and references hold on to it. Stat, charts and Table also need `source`: the source id, or a list of them, that the block's numbers come from; the hover chip and the sources panel read it. Write `id`, `source` and `title` as string literals.

Components:

- `Report` `{ title, caption?, layout?: 'page' | 'dashboard', controls? }`: the root; `title` is the artifact's title. `layout="dashboard"` and `controls` (the top bar's controls) are for a dashboard: a live screen that fills the window and takes its data every few seconds. Read the `dashboard` topic before writing one.
- `Section` `{ id?, title? }`, `Grid` `{ columns?: 1 | 2 | 3 | 4 }`, `Card`, `Stack` `{ gap?: number }` (pixels, default `12`; never a string like `"sm"`), `Divider`. A page report is `880 px` wide (~`832 px` inner width): keep tables with 4+ columns and `SplitChart` full-width outside `Grid`, avoid packing 3+ controls into one `Grid` row, and pair cards of similar height inside a 2-column `Grid`. These width rules do not apply to a dashboard.
- `Panel` `{ span?: 1–12, rows?: 1–6 | 'auto' }`: one cell of a dashboard's 12-column grid (`<Report layout="dashboard">` only).
- `H2`, `H3`, `Text` `{ tone?: 'muted' }`, `List` `{ items }`, `Callout` `{ id, title?, tone?: 'info' | 'success' | 'warning' | 'error' }`.
- `Stat` `{ id, source, title, value, unit?, delta?, format?, note? }`; `delta` is signed and shown up or down.
- `Table` `{ id, source, title?, rows, rowKey, columns: { key, label?, align?, format? }[] }`; every row prints; a click on a row starts a comment on it.
- Charts, all `{ id, source, title, data, x, series: { key, label?, color? }[], subtitle?, refs?: { label, y }[], highlight?, forecast?, format?, note? }`: `BarChart` (`stacked`, `horizontal`), `LineChart`, `AreaChart` (`stacked`), `PieChart` (`donut`), `ScatterChart` (numeric `x`), `SlopeChart` (before and after, one line per row), `TreemapChart` (sizes as nested rectangles), `SunburstChart` (groups and their parts as rings), `WaffleChart` and `SplitChart` (shares of 100%), `RadarChart` (several measures at once), `BeeswarmChart` (one dot per row along a value), `WaterfallChart` (when items run, queue and overlap). Read the `charts` topic before using one from `SlopeChart` on, or `forecast`: each has its own required fields. A series `color` is a palette number from 1 to 6, so the colors follow the theme; a CSS color such as `'#B46B27'` fails the check. A reader clicks a point to pin it and comments on that point.
- `Param` `{ label, value, onChange, min?, max?, step?, unit? }` (a slider with a number field when min and max are set), `Select` `{ label?, value, options, onChange }`, `Toggle` `{ label, checked, onChange }`. Printed, they show the value the reader set; a comment on a point or row records them too.
- `Image` `{ id, src, alt, caption?, width? }`: an image file from the report folder, `src` written as a string such as `"assets/sources-panel.png"`; `alt` describes it. Copy screenshots and figures into `assets/` first; remote URLs are not allowed. Comments anchor to the image as a block.
- `useState`, `useMemo` from `@ryugi/report`.

`format` is `{ unit?, decimals?, compact?, signed? }`.

## Check, comments, references

`adeck check --artifact report/<id>` reports static issues (imports, native elements, missing or repeated ids, unknown sources, missing data files, cramped `Grid` layout) and, once a browser renders the report, runtime errors and DOM layout warnings (clipped table columns, chart labels overflowing their card, truncated controls, unbalanced `Grid` dead space).

Comments anchor to a block, a table row or a chart point: `adeck comment add --artifact report/<id> --block <block-id> [--point <series>:<x> | --row <rowKey>]`. A comment keeps the value it was made on and which data it saw; after a refresh changes that data it is marked data changed and stays where it was.

Reference a report from a document with `<ref report="<id>"/>`, or one block with `<ref report="<id>" block="<block-id>"/>`. A deck names it inline with the same `<ref>`, and shows one block on a slide with `<embed report="<id>" block="<block-id>"/>`; give the blocks a deck shows a stable `id`.

Publishing includes `report.tsx`, `sources/**`, `data/**` and the images under `assets/` with the report's visibility. Publishing is refused while a script, `report.tsx` or the data holds an absolute machine path (`/Users/…`, `/home/…`, `C:\\…`, not checked in data) or something that looks like a secret (`sk-…`, `ghp_…`, `AKIA…`, a private key, a value from `.env`); the refusal names the file and line.

## Topics

Not printed above. Read one before the work it names: `start --artifact report/demo --help --topic <name>`.

- `charts`: `SlopeChart` to `WaterfallChart`, and `forecast`; bar, line, area, pie and scatter charts need no more than the above
- `dashboard`: a live screen: panels, sources that run every few seconds or stream
- `languages`: a data source written in Go, Rust, Python or anything but Node
