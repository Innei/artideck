# Verify report writing

Write `verify.xml` and captured files in `evidence/`. Reports cover command output, counts, API behavior, deploy evidence and evals. Claims judged by looking at a screen go in artboard verify groups; reference those groups from the report. Never invent captured output or human verdicts. Report prose uses the human's language; IDs/commands/raw logs retain their form.

```xml
<verify title="Delivery survives reconnect">
  <p>Verified against local build.</p>
  <claim id="delivery" judge="agent" from="local build @ COMMIT" capturedAt="2026-11-13T10:00:00Z">
    <title>Three attempts preserve the delivery</title>
    <result><code>3</code> attempts, <code>1</code> delivery kept</result>
    <table>
      <tr><th>Measured</th><th>Got</th><th>Expected</th></tr>
      <tr><td>Attempts</td><td><code>3</code></td><td>3</td></tr>
      <tr><td>Deliveries kept</td><td><code>1</code></td><td>1</td></tr>
    </table>
    <output src="evidence/delivery.txt"/>
  </claim>
  <gap id="production"><title>Production run</title><why>No production credentials</why><needs>A test key</needs></gap>
</verify>
```

Required report title; optional one introductory p first; only claim/gap/ref after it, no top-level headings. A top-level ref is `<ref artboard="slug" group="v2"/>` or `<ref verify="slug"/>`; any other kind there counts toward nothing and Check notes it. The page reads as one column: a status line, then what waits on the human (gaps, rejected and pending claims), then the agent's checks one line each, grouped by environment. Claim needs unique stable id, judge, title and evidence. `from` identifies actual environment/build; capturedAt is the real ISO capture time, not a future/example timestamp. Update both with replaced evidence. Capture command output directly to evidence/*.txt and never edit it. `output src="evidence/…"` keeps it one click away; no HTML output files. Over 200,000 characters is explicitly truncated.

Every agent claim has one `<result>`: inline, one line, what it proved (`<result><code>897 passed (897)</code></result>`); it is the claim's whole line on the page, and Check notes an agent claim without one. Its `code` values follow the copied-value rule below. Claims from the same environment and build use the identical `from` string: the page groups checks by exact `from` and writes it once per group. Above the output, write the result for the person reading: nobody should have to read a log to see what it proved. A claim may hold p, ul/ol, table (tr/th/td), steps (`step title="…"` with block children), codeblock, img, alert, details and inline marks. A table or steps directly inside the claim folds its raw output behind one line. Inside a table or steps, inline `code` means "copied from this claim's output": write the value exactly as the output prints it, with no rounding and no unit change. Check and the page name any such value the output does not contain, and that claim then waits on the human. Expected values, ordinals and your own wording stay outside `code`; commands go in a codeblock.

judge="agent" means a command decided the stated predicate, ran in the claimed environment, passed and has raw output plus from. Missing evidence/from needs human judgment. A failed check is a fix or gap, never a passed agent claim. judge="human" requires an ask explaining what would make the judgment wrong; use for unresolved nonscreen tradeoffs, not to re-ask approved decisions. A human claim holding a long table (rulings, decisions) marks each row `<tr cost="change|small|none">`: change (wrong means behavior must change), small (a small cost), none (no effect). Only change rows show; small and none fold behind a count. Check notes a human-claim table over 12 rows without cost. A rejected agent claim remains human-owned until the human passes it, even after new evidence.

Gap needs id/title/why/needs (one specific unblock); why and needs may hold inline marks and refs.

References: inside a claim's p, li or td, the intro and a gap's why or needs, write the same inline `<ref>` a document does (`<ref document="spec" block="retry"/>`, `<ref whiteboard="flow" frame="f1"/>`, `<ref verify="login"/>`…) to link the discussion or artifact a claim rests on; it opens beside the report and counts toward nothing. Never inside <result>, and never standing alone in a claim. Missing targets are Check errors. `<ref verify="slug"/>` at the top level makes another report a part of this one: it counts as one item that passes when that report is done, waits while it waits, and is rejected while it has a rejection; the status line gives each one a sentence with a link. Split a large piece of work into reports this way; reports that wait on each other in a loop are a Check error. `<ref artboard="slug" group="v2"/>` counts a screen claim toward done; the page sums the groups per artboard in one status-line sentence with a link, not as rows, so the verdict is given on the artboard. Read via comment list; record pass/reject/waive only if requested by the human, reply on rejection threads and replace evidence after a repair. Stable IDs preserve verdicts/comments. Never edit comments.json or `.state/`. Run `check --artifact verify/<id>` before sharing.
