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
