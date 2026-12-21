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

A source in another language names the command that starts it in `run`, and, for a compiled language, the command that builds it in `build`; both are lists of strings, the program first. `{dir}` stands for the source's folder and `{out}` for its build folder, which the hub keeps outside `sources/` (it is never published); `build` must write what it makes into `{out}`, never into the source folder, and `{out}` needs `build`. `args` are appended to `run`. The hub builds before a run whenever the build command or any visible file of the folder changed since the last build, one build at a time per source, within 10 minutes; a failed build is the run's error. `adeck report refresh --rebuild` builds again after a toolchain upgrade.

```jsonc
// Go
{ "title": "Requests per minute", "script": "main.go",
  "build": ["go", "build", "-buildvcs=false", "-o", "{out}/rpm", "."], "run": ["{out}/rpm"] }
// Rust: Cargo.toml and src/main.rs in the folder, its target folder in {out}
{ "title": "Queue depth", "script": "src/main.rs",
  "build": ["cargo", "build", "--release", "--quiet", "--target-dir", "{out}"],
  "run": ["{out}/release/queue-depth"] }
// Python, nothing to build
{ "title": "Sales", "script": "collect.py", "run": ["python3", "{dir}/collect.py"] }
```

A build runs in the source's folder; a run, like a Node script, runs with the project root as cwd, so Node scripts can use the project's `node_modules`. Both get the hub's env with the project's `.env` and `.env.local` laid over it; read secrets and machine paths from env or `args`, never write them into the source. A run must print one JSON value on stdout (at most 2 MB; the whole report's data at most 10 MB) and exit 0 within 60 s. Do the aggregation in the source: the report only draws. A stderr line `ryugi:input <text>` replaces the input shown in the panel for that run, such as the commit the data was read at; other stderr is shown when the run fails.

Run sources with `adeck report refresh --artifact report/<id>` (all) or with `--only <source-id>` (one). The hub runs them, one run per source at a time, and writes `data/<source-id>.json`. Refresh after adding or changing a source, and before `check`. Reports fetched from someone else's Cloud link are read-only: never run their sources.

When a source fails or its data stops updating, read its log first: `adeck report logs --artifact report/<id> [--only <source-id>] [--lines <n>]`. The hub keeps one per source on this machine (never published, at most about 2 MB each) with timestamped builds and build errors, failed runs and when they recovered, and for a stream its starts with their pid, every stderr line, how it ended (exit code, signal, memory limit) and when it starts again. Write diagnostics a fix needs to stderr. A source's own program (a `run` starting with `{out}` or `{dir}`) shows in `ps` as `Artideck report source <report-id>/<source-id> (<version>)`.

`schedule` is optional: a 5-field cron expression (minute hour day-of-month month weekday, in the machine's local time; `*`, lists, ranges and `/step`, weekday 0 or 7 is Sunday) for sources whose data goes stale on its own. The hub runs a scheduled source on this machine at those times while it is running; a time missed while it was off runs once when it starts. After adding or changing a schedule, refresh once so the hub takes the new times. A scheduled run is a refresh like any other, and a published report picks up the new data through auto-publish. Leave it out for data that only changes when the agent changes the report.

`adeck cron list` shows the scheduled sources of this project as jobs named `report/<id>:<source-id>` with their next and last run (`--all` for every project on this machine). `adeck cron set <job> --schedule "<cron>"` adds or changes a schedule and the hub takes it at once; `pause` / `resume` stop and restart it without losing it (`"schedulePaused": true` in `source.json`), `run` runs it now and `remove` deletes the schedule. The hub's home page lists the same jobs under Cron jobs.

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

- `Report` `{ title, caption?, layout?: 'page' | 'dashboard', controls? }`: the root; `title` is the artifact's title. `layout="dashboard"` and `controls` (the top bar's controls) are for Dashboards.
- `Section` `{ id?, title? }`, `Grid` `{ columns?: 1 | 2 | 3 | 4 }`, `Card`, `Stack` `{ gap?: number }` (pixels, default `12`; never a string like `"sm"`), `Divider`. A page report is `880 px` wide (~`832 px` inner width): keep tables with 4+ columns and `SplitChart` full-width outside `Grid`, avoid packing 3+ controls into one `Grid` row, and pair cards of similar height inside a 2-column `Grid`. These width rules do not apply to a dashboard.
- `Panel` `{ span?: 1–12, rows?: 1–6 | 'auto' }`: one cell of a dashboard's 12-column grid (`<Report layout="dashboard">` only); see Dashboards.
- `H2`, `H3`, `Text` `{ tone?: 'muted' }`, `List` `{ items }`, `Callout` `{ id, title?, tone?: 'info' | 'success' | 'warning' | 'error' }`.
- `Stat` `{ id, source, title, value, unit?, delta?, format?, note? }`; `delta` is signed and shown up or down.
- `Table` `{ id, source, title?, rows, rowKey, columns: { key, label?, align?, format? }[] }`; every row prints; a click on a row starts a comment on it.
- `LineChart`, `BarChart`, `AreaChart`, `PieChart`, `ScatterChart`, `SlopeChart`, `TreemapChart`, `WaffleChart`, `SplitChart`, `RadarChart`, `BeeswarmChart`, `SunburstChart`, `WaterfallChart` `{ id, source, title, data, x, series: { key, label?, color? }[], subtitle?, stacked?, donut?, horizontal?, group?, lane?, rowKey?, rest?, normalize?, scale?, highlight?, refs?: { label, y }[], forecast?, format?, note? }`: the same chart renderer as a document's chart block. A series `color` is a palette number from 1 to 6, so the colors follow the theme; a CSS color such as `'#B46B27'` fails the check. A `ScatterChart` needs a numeric `x` in every row. `BarChart horizontal` lays bars along x with labels on the left. `SlopeChart` takes exactly 2 series, before and after: one line per row with its rank move. `TreemapChart` takes 1 series of sizes ≥ 0; `group` frames rows into at most 6 groups. `SunburstChart` takes 1 series of sizes ≥ 0 and a required `group` for the inner ring (at most 6), each row an outer arc. `WaffleChart` (10×10, one cell per percent) and `SplitChart` (one 100% bar) take 1 series of shares, at most 6 rows. `RadarChart` takes at least 3 rows, one axis each; `normalize` scales each axis to its own largest value for mixed units. `BeeswarmChart` draws one dot per row from its only series; `group` splits lanes, `scale="log"` for values spanning orders of magnitude, `refs` mark limits. `WaterfallChart` is a timeline of when items run, queue and overlap (file I/O, requests, build steps): exactly 2 series, the start and the end of each item, an end of `null` for one that never finished; rows keep data order, so sort by start; `lane` merges rows sharing a field such as a thread; `rowKey` names a unique field and is required when `x` repeats, and a point comment anchors to it; `refs` `y` marks moments; `format={{ unit: 'ms' }}` (or `'s'`) switches units by magnitude, and `format={{ unit: 'time' }}` takes start and end as timestamps in milliseconds (`Date.parse(...)`): the axis reads as clock time (`21:00`) and durations as `12m` or `1h 5m` and `y` `{ min, max }` sets the opening window; at most 3000 rows, so filter first. Readers drag or pinch to zoom. `rest` grays a row (waffle, split) or group (sunburst, waterfall). `forecast` `{ [rowX]: { [seriesKey]: number } }` projects an incomplete period on `LineChart`, `BarChart` and `AreaChart`: the row keeps its actual value to date and the forecast, the projected full-period value, is drawn dashed past it. `highlight` is a series key, a row's x value for pie, slope, waffle and split, or a group for treemap, beeswarm, sunburst and waterfall. A reader clicks a point to pin it and comments on that point.
- `Param` `{ label, value, onChange, min?, max?, step?, unit? }` (a slider with a number field when min and max are set), `Select` `{ label?, value, options, onChange }`, `Toggle` `{ label, checked, onChange }`. Printed, they show the value the reader set; a comment on a point or row records them too.
- `Image` `{ id, src, alt, caption?, width? }`: an image file from the report folder, `src` written as a string such as `"assets/sources-panel.png"`; `alt` describes it. Copy screenshots and figures into `assets/` first; remote URLs are not allowed. Comments anchor to the image as a block.
- `useState`, `useMemo` from `@ryugi/report`.

`format` is `{ unit?, decimals?, compact?, signed? }`.

## Dashboards

A dashboard is a report for a monitoring screen: `<Report layout="dashboard">` fills the window, dark, with a top bar (title, `controls`, live status, clock) over a 12-column grid. Its data is live: while someone watches it, the hub runs each source every `interval` seconds in memory and pushes the result; nothing is written to `data/`, and there is no history or print.

```tsx
import { LineChart, Panel, Report, Select, Stat, Table, useMemo, useState } from '@ryugi/report';
import requests from './data/requests.json';
import errors from './data/errors.json';

export default function Ops() {
  const [route, setRoute] = useState('all');
  const shown = useMemo(
    () => (route === 'all' ? errors.recent : errors.recent.filter((row) => row.route === route)),
    [errors, route],
  );
  return (
    <Report
      title="Cloud ops"
      layout="dashboard"
      controls={<Select label="Route" value={route} options={errors.routes} onChange={setRoute} />}
    >
      <Panel span={3} rows={1}>
        <Stat id="rpm" source="requests" title="Requests per minute" value={requests.perMinute} />
      </Panel>
      <Panel span={3} rows={1}>
        <Stat id="error-rate" source="errors" title="5xx rate" value={errors.rate} unit="%" />
      </Panel>
      <Panel span={6} rows={3}>
        <LineChart
          id="traffic"
          source="requests"
          title="Requests"
          data={requests.lastHour}
          x="minute"
          series={[{ key: 'count' }]}
        />
      </Panel>
      <Panel span={6} rows={2}>
        <Table
          id="recent-errors"
          source="errors"
          title="Recent errors"
          rows={shown}
          rowKey="id"
          columns={[{ key: 'at' }, { key: 'route' }, { key: 'status', align: 'right' }]}
        />
      </Panel>
    </Report>
  );
}
```

- Every source of a dashboard needs `"interval"` in its `source.json` (whole seconds, at least `1`) or `"stream": true`. `schedule` is ignored on a dashboard. Keep each run under 1 MB of JSON.
- A `"stream": true` source is started once when someone opens the dashboard and keeps running until the last viewer leaves: every line it prints on stdout is one JSON value (at most 1 MB) and becomes the panel's data at once, the latest line per 250 ms when lines come faster. Flush after each line (Go's `bufio.Writer`, Rust's `BufWriter` and Python's piped stdout hold output back until flushed). A bad line shows as that source's error and the stream goes on; when the process ends, the hub starts it again after 1 s, doubling the pause up to 60 s (back to 1 s once it ran a minute). The hub reads the process's resident memory every second and kills it past `"memoryMb"` (default `512`, from `16` to `65536`), shown as that source's error, then starts it again the same way. Editing the source starts it again. `refresh` and `check` take a stream's first line. `stream` is only for dashboards; a page report refreshes a source once.
- On this machine a dashboard updates as fast as its sources; viewers of the published Cloud link get at most one update per source every 5 s.
- `Panel` `{ span?: 1–12, rows?: 1–6 | 'auto' }` (default `span={4} rows={2}`) is one cell of the grid; a row unit is about `114 px`. Put one block in each panel. Panels pack like a masonry wall: a later panel moves up into any hole left beside a taller one, so pair heights loosely and let the grid fill the gaps. `rows="auto"` makes the panel as tall as its block and follows it as live data grows or shrinks; use it for blocks whose height comes from their content (a horizontal `BarChart`, `BeeswarmChart`, `WaffleChart`, `SplitChart`, `Callout`, a `Table` that should show every row). A chart in an auto panel draws at its own default height instead of filling the panel, so give charts that should fill a fixed space (`LineChart`, `AreaChart`, `TreemapChart`) a number of `rows`. With a number of rows, a chart that does not fit its panel is cut off and check names it with how many pixels are hidden: give the panel more `rows`, and a table scrolls inside its panel. Below `900 px` wide the panels stack.
- Data imports work as in any report, and the page shows a skeleton until every source has sent its first result. List the imported data in a `useMemo` dependency list (`[errors, route]` above), or the value stays on the first result; check reports it.
- Controls filter what arrived in the browser; they never change what the sources compute.
- Comments on a dashboard hold the block, not a point or a row, since those change every few seconds.
- `check` runs every source once in memory and renders the dashboard at `1920×1080` and `1440×900`; layout warnings name the size.
- Publishing sends `report.tsx`, `sources/**` (scripts included) and `assets/`, no data. On Artideck Cloud the live data reaches people with the link only while this computer's hub is running and the owner is on Max or Team Max; otherwise the page shows the last data with the time it stopped. On any other plan Cloud refuses to publish a dashboard and answers with an upgrade link. A slide cannot `<embed>` a dashboard; reference it with `<ref report="<id>"/>`.

## Check, comments, references

`adeck check --artifact report/<id>` reports static issues (imports, native elements, missing or repeated ids, unknown sources, missing data files, cramped `Grid` layout) and, once a browser renders the report, runtime errors and DOM layout warnings (clipped table columns, chart labels overflowing their card, truncated controls, unbalanced `Grid` dead space).

Comments anchor to a block, a table row or a chart point: `adeck comment add --artifact report/<id> --block <block-id> [--point <series>:<x> | --row <rowKey>]`. A comment keeps the value it was made on and which data it saw; after a refresh changes that data it is marked data changed and stays where it was.

Reference a report from a document with `<ref report="<id>"/>`, or one block with `<ref report="<id>" block="<block-id>"/>`. A deck names it inline with the same `<ref>`, and shows one block on a slide with `<embed report="<id>" block="<block-id>"/>`; give the blocks a deck shows a stable `id`.

Publishing includes `report.tsx`, `sources/**`, `data/**` and the images under `assets/` with the report's visibility. Publishing is refused while a script, `report.tsx` or the data holds an absolute machine path (`/Users/…`, `/home/…`, `C:\\…`, not checked in data) or something that looks like a secret (`sk-…`, `ghp_…`, `AKIA…`, a private key, a value from `.env`); the refusal names the file and line.
