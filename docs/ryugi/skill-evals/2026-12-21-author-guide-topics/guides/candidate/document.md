# Document writing

Edit doc.xml directly with your filesystem tools. Put assets in assets/. The human and server edit this file too. Patch intended blocks, preserve existing IDs and human text; new blocks omit IDs and receive them from the server. Never edit properties.json, comments.json or .state/; the server owns them. After each batch of edits, run the returned check command: it records the calling agent and model for the merged file changes and reports validation feedback. The server normalizes aliases and indentation after saving. Pending merging or browser work means check again, not success.

Use a closed `<doc>`. Choose blocks for the reader: diagrams show relationships, charts compare numbers, tables map exact attributes, prose explains reasons. A first draft can contain `<pending intent="What remains to investigate"/>`; fill every pending before claiming completion. Diagrams use native mermaid, or a whiteboard of this project embedded with a reference (below); never pictures of text or box drawing in code blocks.

Complete block and inline vocabulary:

- `h1`–`h6`, `p`, `blockquote`, `ul`/`ol` with `li`, `table`/`tr`/`th`/`td`, `hr`.
- Inline `b i u s code sub sup mark a br`; aliases `strong em del strike`. Links use `href`. Ordered lists accept `start`; checklists use `<ul type="check"><li checked="true">Done</li></ul>`.
- `codeblock lang="ts"`: code; use CDATA for literal XML/angle brackets. `mermaid`: native flowcharts/sequences/states. `math`: inline LaTeX, `display="block"` for a block.
- `img src="assets/image.png" alt="…" caption="…"`: real images. Never write width, height or thumbhash: check reads them from the file and writes them.
- `alert type="note|tip|important|warning|caution"`: block children. `details summary="…" open="true"`: collapsed depth; omit open for collapsed. `steps` contains `step title="…"` with block children; titles omit numbering.
- `footnote ref="1"` inline; `footnote-section` contains `def ref="1"` definitions.
- `chart`: CDATA ChartSpec JSON. Required `version:1`, `type`, `x` (the field naming each row), `series:[{key,label?}]` (at most 6), `data` rows containing x and every series key; values are numbers or null. Optional title/subtitle/note/source/xLabel, format `{unit,compact,decimals,signed}`, y `{min,max}` bounds the value axis, refs `[{y,label}]` marks limits, `highlight` keeps one series or row in color. Pick the type the numbers call for:
  - `bar` (grouped; `stacked`; `horizontal:true` lays bars along x with labels on the left), `line`, `area` (`stacked`), `pie` (`donut`; at most 6 rows), `scatter` (numeric x in every row).
  - `slope` (before and after, one line per row), `treemap` (sizes as nested rectangles), `sunburst` (groups and their parts as rings), `waffle` and `split` (shares of 100%), `radar` (several measures at once), `beeswarm` (one dot per row along a value), `waterfall` (when items run, queue and overlap). Each has its own required fields: read the `charts` topic before writing one. It also has `forecast` for an unfinished period.
- `dynamic url="assets/demo.html" initial-height="240"`: CDATA JSON becomes `window.ryugiProps`. Self-contained sandboxed HTML, inline scripts/styles, size by content, transparent body. Browser controls persist on HTML rewrite; changing props resets them. Runtime is incomplete until the block has run. Native HTML/CSS/JS and `ryugi-icon` work; storage/cookies do not.
- `pending intent="…"`, inline `ask`/`option` and `ref` (below; a whiteboard `ref` can also embed as a block). Other tags are rejected.

```xml
<doc>
  <h1>Retry policy</h1>
  <p>Retry failed delivery at most <b>3</b> times.</p>
  <mermaid><![CDATA[flowchart LR
  ingress --> queue --> worker]]></mermaid>
  <p>Choose a strategy: <ask id="retry-strategy" recommend="exponential"><option value="fixed">Fixed delay</option><option value="exponential">Exponential backoff</option></ask></p>
  <details summary="Evidence"><codeblock lang="text"><![CDATA[attempts: 3]]></codeblock></details>
</doc>
```

Questions: `ask` is inline in p/li/table-cell paragraphs, never directly under doc. Its unique stable id is lowercase letters/digits/hyphens; never reuse an old question ID. Options contain plain text and distinct `value`s; `recommend` must name an option. No options makes an open question: `<ask id="other" placeholder="Describe it"/>`. An option may carry `hint="…"`: one plain line (≤200 characters) shown under it in the menu, for its cost or catch. Without `combine` every option excludes the others. When some can be taken together, list each set in `combine`, sets split by `;`, values by spaces (values then hold no spaces): `<ask id="notify" combine="email slack sms" max="2" recommend="email slack"><option value="email">Email</option><option value="slack">Slack</option><option value="sms" hint="about $0.01 each">SMS</option><option value="none">None</option></ask>`. A pick inside a set adds to the picks; any other replaces them, so options outside every set stay exclusive, and "none" is written as such an option, never as an empty answer. A value may sit in several sets (`combine="a c; b c"`: a or b goes with c, never a with b). `max` (≥2, below the largest set, only with combine) caps the picks; `recommend` may then name several values from one set. Approval and open questions take neither. A human may pick and add a line; both reach you. Human picks are drafts until submitted. Read `comment list --sections threads,asks --detail`. Apply submitted answers, then `comment note --ask <id> --text <what changed>`. Every submitted question needs a note, even unanswered ones (state what was left or assumed). Record terminal answers only when actually supplied via `comment answer --ask <id> --choice <value>` (repeat `--choice` for several picks; `--text` may go with them) or `--text`, then `comment submit`. Never invent an answer; wait after withdrawal. Changed settled answers require a human instruction and a fresh note.

References: inline `<ref document="slug"/>`, `<ref document="slug" block="block-id"/>` (one block of a document: the `id` of a top-level `h2`, `p`, list…, or of a list item at any depth; name this document's own slug to jump within it), `<ref html="slug">label</ref>`, `<ref artboard="slug" group="q1"/>` (or board), `<ref whiteboard="slug" frame="f1"/>` (or page), `<ref slides="slug" slide="slide-id"/>` (a deck, or one slide of it), `<ref verify="slug"/>` (a verify report: the chip shows whether it is done, waiting or rejected). Exactly one kind, at most one allowed subtarget, lowercase slug. Optional plain text label; server adds `to` when resolved, preserve it. Missing targets, including a block the document no longer has, are errors; fix them before handoff. Keep referenced IDs stable; when changing a target, update the reference too. A reference under its section heading connects that section to its companion canvas. Live choices/verdicts belong in refs, not duplicated prose.

Embedded whiteboards: `<ref whiteboard="slug" frame="f1" embed="true"/>` draws the whiteboard in the document instead of a chip. Write it as a paragraph of its own directly under `<doc>`, e.g. `<p><ref whiteboard="sync-flow" frame="f-steps" embed="true"/></p>`; never beside text, in a list, table or quote. `frame` shows that frame cut to its box, `page` one page, neither the main page. Only whiteboard references embed. The drawing follows the whiteboard live: draw and change it on the whiteboard, not in the document; a reader clicks it to open the whole whiteboard. A missing whiteboard or frame is the same check error as any reference.

After editing, Claude Code's Artideck hooks check the document for you: errors come back right after the edit and again when your turn ends. Elsewhere, or for the full report, run `check --artifact document/<id>`. It names invalid blocks, chart/math/diagram errors, unresolved refs and pending dynamic work. Read complete feedback before acting; reply to or resolve each thread once you have used it.

## Topics

Not printed above. Read one before the work it names: `start --artifact document/demo --help --topic <name>`.

- `charts`: slope, treemap, sunburst, waffle, split, radar, beeswarm and waterfall charts, and `forecast`; bar, line, area, pie and scatter need no more than the above
