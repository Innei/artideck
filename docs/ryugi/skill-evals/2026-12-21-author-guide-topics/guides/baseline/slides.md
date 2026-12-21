# Slides writing

Write one complete `deck.xml` under the returned artifact directory; put images in `assets/` and reference them with relative paths. The deck is for an audience: your human partner presents it. Never edit `comments.json` or `.state/`. Finish with `check`.

The file holds what the slides say. The server compiles it into the page and adds the presentation engine, theme, code highlighting, diagrams and formulas. Only the tags and attributes below exist: there is no `class` and no `style`, and `check` reports anything else by slide and tag.

```xml
<deck title="Retry policy" lang="en">
  <slide id="cover" layout="cover">
    <kicker>Delivery · Q3</kicker>
    <h1>Retry policy</h1>
    <subtitle>Why failed deliveries now retry three times</subtitle>
    <notes>Open with last month's incident.</notes>
  </slide>

  <slide id="what-changes">
    <h2>What changes</h2>
    <ol steps="true">
      <li>At most three attempts</li>
      <li>Exponential backoff</li>
    </ol>
  </slide>

  <slide id="backoff" layout="code">
    <h2>Backoff</h2>
    <codeblock lang="ts" lines="1|2-3"><![CDATA[
      const delay = (attempt: number) =>
        Math.min(30_000,
          500 * 2 ** attempt);
    ]]></codeblock>
  </slide>
</deck>
```

## Slides

- One slide is one `<slide>` directly inside `<deck>`. The deck's `title` is required; `lang` is optional.
- Every slide needs a unique, stable `id` of lowercase letters, digits and hyphens. Comments and document references find a slide by its id: keep the id when you rewrite a slide, and only change it when the slide becomes a different slide. Deleting a slide orphans its comments.
- The canvas is fixed at 1280×720. Content that leaves that box is reported by `check` as overflow, naming the slide. Fix it by cutting or splitting the slide; `zoom="0.8"` on the slide (0.3 to 1) is for the one dense slide that must stay whole.
- While the deck is open in the viewer, `check` also names contact sheet images (`Sheet:`) that show every slide at its last step, twelve to an image, with overflowing and hidden slides marked. After editing, run `check`, open those images, and look for slides that are too full or that all look like the same template. `sheet_not_drawn` under `Pending` means the open viewer has not drawn this version yet. `Sheet: unavailable (…)` means it cannot be drawn, as for a deck holding a video or an iframe: go on without it.
- `hidden="true"` keeps a slide in the file and out of the talk: it shows, marked, only while the deck is worked on; presenting, the audience window, the PDF and a published link never get it, and it takes no page number.
- `<group id="evidence" title="What the data says">` inside `<deck>` gathers the slides of one part of the talk. It holds only `<slide>` and `<include>`, never another group; its `id` follows the slide id rules and is unique among slides and groups, and `title` is required. The grid view shows each group as a titled row; the audience sees nothing of it. Slides outside any group are fine, before, between or after groups.
- `cover="<slide id>"` on `<deck>` names the slide that stands for the deck in lists and links. `check` warns when it names a slide that is missing or hidden.
- Write XML: close every tag, quote every attribute, write `&lt;` and `&amp;` in text; common names such as `&nbsp;`, `&mdash;` and `&rarr;` work, any other is an error, so write the character itself. Code, diagrams and formulas go in `<![CDATA[ … ]]>` so nothing in them needs escaping. CDATA ends at the first `]]>`: code that contains `]]>` comes from a file with `src`. End the file with `</deck>`.

## Layouts

Pick the layout that fits what the slide says, and vary them: a deck of identical title-and-bullets slides reads as a template. Each layout adds a few places of its own; a place used in another layout is reported. The theme adds the page number itself.

| `layout`    | Use it for                                 | Inside the slide                                                                                  |
| ----------- | ------------------------------------------ | ------------------------------------------------------------------------------------------------- |
| `default`   | A title with text, a list, a table or code | Optional `<label>`, an `<h2>`, then blocks. Omitting `layout` gives this one                      |
| `cover`     | The first slide                            | `<kicker>`, `<h1>`, `<subtitle>`                                                                  |
| `section`   | The start of a new part                    | Optional `<label>`, then an `<h1>` or `<h2>`                                                      |
| `statement` | One sentence the audience should remember  | Optional `<label>`, an `<h2>` with the key words in `<mark>`, optional `<subtitle>`               |
| `two-cols`  | Two things side by side                    | An `<h2>`, then exactly two `<col>`, each holding blocks                                          |
| `image`     | Text beside a picture                      | One `<col>` holding the text and one `<img>`; whichever comes first is on the left                |
| `quote`     | A quotation                                | `<quote>` and `<cite>`                                                                            |
| `fact`      | One number that matters                    | `<big value="10–12" unit="working days"/>`, then up to three `<fact value="5 days" label="API"/>` |
| `code`      | Code as the subject of the slide           | Optional `<label>`, an `<h2>` and one `<codeblock>` or one `<magic>`                              |
| `end`       | The last slide                             | An `<h1>`                                                                                         |
| `none`      | A slide you lay out yourself               | `src` naming an HTML file; see Free HTML. No padding and no page number                           |

```xml
<slide id="numbers" layout="fact">
  <big value="13" unit="harnesses supported"/>
  <fact value="5" label="artifact types"/>
  <fact value="0" label="subscriptions"/>
</slide>
<slide id="before-after" layout="two-cols">
  <h2>Before and after</h2>
  <col>
    <h3>Before</h3>
    <p>One attempt, then a page.</p>
  </col>
  <col>
    <h3>After</h3>
    <p>Three attempts, then a page.</p>
  </col>
</slide>
<slide id="dashboard" layout="image">
  <col>
    <label>Result</label>
    <h2>Failures fell by half</h2>
  </col>
  <img src="assets/dashboard.png" alt="Failure rate before and after the change" frame="true"/>
</slide>
```

## Blocks and text

Blocks sit in a slide or a `<col>`: `<h1>`, `<h2>`, `<h3>`, `<p>`, `<ul>` and `<ol>` of `<li>` (a list may nest in an item), `<table>` of `<tr>` holding `<th>` or `<td>`, `<blockquote>`, `<hr/>`, `<alert type="note|tip|important|warning|caution">` holding blocks, `<img>`, `<icon>`, `<codeblock>`, `<magic>`, `<mermaid>`, `<math>`, `<html>`, `<embed>` and `<notes>`.

Blocks and inline tags a document also has carry the same names here. Inside text: `<b>`/`<strong>`, `<i>`/`<em>`, `<u>`, `<s>`/`<del>`, `<sub>`, `<sup>`, `<code>`, `<mark>`, `<a href="…">`, `<br/>`, `<math>`, `<icon>` and `<ref>`.

- `<img src="assets/chart.png" alt="…"/>` shows a file of the artifact directory. `frame="true"` gives a screenshot rounded corners and a shadow.
- `<icon name="check" size="32"/>` draws an icon; `size` is in pixels.
- `<mermaid>` holds a Mermaid diagram and `<math>` a LaTeX formula, both in CDATA. `<math>` inside text is an inline formula.
- `<notes>` holds speaker notes, shown only to the presenter. One per slide, plain text with `<br/>` between lines.

```xml
<h2>How a delivery flows</h2>
<mermaid><![CDATA[
  flowchart LR
    A["ingress<br/>edge"] --> B[queue] --> C[worker]
]]></mermaid>
<table>
  <tr><th>Attempt</th><th>Delay</th></tr>
  <tr><td>1</td><td><math>500 \cdot 2^1</math> ms</td></tr>
</table>
<p><icon name="check" size="24"/> Shipped behind a flag, see <a href="https://example.com/rfc">the RFC</a>.</p>
```

## Code

`<codeblock lang="ts">` is a code block, named as in a document; `<code>` is inline code inside text. Write the code in CDATA; the indentation it shares with the XML is taken off.

- `lines`: stepped line highlight. Parts are separated by `|`, each one step, lines count from 1: `1`, `2-3`, `2-3,5`; `all` lights every line and `hide` hides the block for that step.
- `src="src/retry.ts#L10-24"`: take the code from a file of the project instead of writing it, optionally only those lines. The path is relative to the project root; files outside the project, dot-files such as `.env`, and files over 512 KB are refused, and so are files named like secrets (`secrets.*`, `credentials.*`, `*.pem`, `*.key`, `*.tfstate`, `*.tfvars`, SSH keys) and files git ignores. Never show a file that holds a secret under another name. What a deck shows is published with it.
- `numbers="true"`: line numbers. `title="src/retry.ts"`: a title above the block. `max-height="320"`: a height in pixels past which the block scrolls, following the highlighted lines. `diff="true"`: lines starting with `+` or `-` are drawn as added or removed.
- `<magic lang="ts">` holds two or more `<step>`, each the whole code at one step, in CDATA; what stays moves into place, and each step after the first is a step of the slide.

```xml
<codeblock lang="ts" src="src/retry.ts#L10-24" numbers="true" title="src/retry.ts" lines="all|3-5"/>
<codeblock lang="ts" diff="true"><![CDATA[
   const attempts =
  -  1;
  +  3;
]]></codeblock>
<magic lang="ts">
  <step><![CDATA[const delay = 500;]]></step>
  <step><![CDATA[const delay = (attempt: number) => 500 * 2 ** attempt;]]></step>
</magic>
```

## Steps and marks

- `step="true"` on a block or a list item: it appears on the next step. `steps="true"` on a `<ul>`, `<ol>`, `<table>` or `<col>` makes each item, row or block a step.
- `step="2"` places a step by number, and `step="with"` makes it appear together with the step before it.
- `<mark>` highlights words. `type="highlight"`, `underline`, `circle` or `strike` draws that mark; with `step` the words are there from the start and the mark is drawn on its step.
- `morph="title"` on a block in two consecutive slides moves it from one to the other; a name is used once per slide and the pair should hold the same text.

```xml
<h2 morph="title">The <mark type="underline" step="true">retry budget</mark> is per delivery</h2>
<p step="true">Three attempts in total.</p>
<p step="with">The first one counts.</p>
<ul steps="true">
  <li>500 ms</li>
  <li>1 s</li>
</ul>
```

## Several files and free HTML

- `<include src="parts/appendix.xml"/>` inside `<deck>` puts the slides of another file of the artifact directory there. That file starts with `<slides>`, holds only `<slide>`, and cannot include further files. Ids stay unique across all files.
- `<html src="parts/demo.html"/>` is a block of HTML you write yourself, in a file of the artifact directory.
- `<slide id="demo" layout="none" src="parts/demo.html"/>` is a whole slide of your own HTML: you own every pixel of 1280×720. It may hold `<notes>` and nothing else.
- A free HTML file is a fragment: no page wrapper, every `<div>` closed. `data-step` on an element inside it makes that element a step. It runs in the deck's sandbox: no localStorage, sessionStorage or cookies.

```xml
<deck title="Retry policy">
  <slide id="live-demo" layout="none" src="parts/demo.html">
    <notes>Click through the three states.</notes>
  </slide>
  <slide id="curve">
    <h2>The backoff curve</h2>
    <html src="parts/curve.html"/>
  </slide>
  <include src="parts/appendix.xml"/>
</deck>
```

## Other artifacts

`<embed>` puts another artifact of this project on the slide. Name the target by its slug, as a document's `<ref>` does:

- `<embed artboard="settings-page" board="q1-b"/>` shows one board of an artboard, in a box of the board's shape.
- `<embed whiteboard="sync-flow" frame="f1"/>` shows one frame of a whiteboard; `page="<page id>"` instead of `frame` shows a whole page. The box takes the shape of the frame or of what is drawn on the page.
- `<embed report="q3-revenue" block="by-month"/>` shows one block of a report at the slide's width and at the block's own height, in the deck's light or dark.
- `<embed slides="launch" slide="pricing"/>` shows one slide of another deck at 1280×720, at its last step, in that deck's own theme. Embeds on that slide hold their place under their names: decks nest one level.
- `<embed html="spring-curve"/>` shows an html page, at 1280×720.

An embed is live: it shows the target as it is now, changes when the target does, and can be scrolled and clicked during the talk. Its corner button opens the target nearly full screen at the embedded part, and Esc closes it. In thumbnails, PNG and PDF export and the contact sheet every embed is a picture of the target.

`<ref>` names another artifact inside text, as a chip: `<ref document="retry-policy">the design</ref>`, `<ref report="q3-revenue" block="by-month"/>`, `<ref whiteboard="sync-flow" frame="f1"/>`. Every kind a document can reference can be named, with the same attributes; with no text of its own the chip shows the target's title. Clicking it opens the target nearly full screen; nothing opens while the slide is edited or the pen or laser is on.

Published, a deck shows the published versions of what it embeds and names. A target that is private, unpublished or gone shows to visitors as its chip text or as an unpublished artifact, never its title or a picture of it; its owner sees it. Publishing the deck offers what it embeds and names to publish with it.

An embed takes `step` and `morph` like any block. `check` reports an error, naming the slide, when the artifact or the part it names (board, frame, page, block, slide) is not there, and the slide shows the target's name in its place; one still being written is only a warning. A `<ref>` to a missing target is an error the same way.

```xml
<slide id="settings" layout="two-cols">
  <h2>The settings page</h2>
  <col>
    <p>Option B keeps billing on the first screen.</p>
  </col>
  <col>
    <embed artboard="settings-page" board="q1-b"/>
  </col>
</slide>
```

## Theme, motion and glow

Change the look for the whole deck with one `<theme>` before the first slide. `name` picks the theme: `paper` (the default: warm paper, one seal-coloured accent, glow) or `mono` (black on white, monospace labels, emphasis by weight, no glow). `appearance` is `light`, `dark` or `auto`; `auto`, the default, follows the system of whoever opens the deck and prints light, so write `light` or `dark` when the room decides. Every other attribute overrides one variable of the theme, in both appearances. A deck that sets its own `paper`, `surface` or `ink` is `light` unless it names an appearance: those colours suit one appearance only. Do not restyle slide by slide.

```xml
<deck title="Retry policy">
  <theme name="paper" appearance="dark" accent="#0a7cff" transition="slide-left" fragment="rise" glow-opacity="0.6"/>
  <slide id="cover" layout="cover" transition="fade" glow="top-right" glow-seed="launch">
    <h1>Retry policy</h1>
  </slide>
</deck>
```

| `<theme>` attribute           | Values                                                       | Paper                           |
| ----------------------------- | ------------------------------------------------------------ | ------------------------------- |
| `paper`, `surface`            | the slide's background, and that of code and cards           |                                 |
| `ink`, `ink-2`, `ink-3`       | text, secondary text, labels                                 |                                 |
| `accent`, `on-accent`, `info` | the accent colour, text on it, and the second accent         |                                 |
| `rule`, `rule-strong`         | hairlines                                                    |                                 |
| `font`, `font-mono`           | font families                                                |                                 |
| `transition`                  | `view`, `fade-out`, `fade`, `slide-left`, `slide-up`, `none` | `view`                          |
| `transition-duration`         | a time                                                       | `500ms`                         |
| `transition-blur`             | a length                                                     | `5px`                           |
| `fragment`                    | `blur`, `fade`, `rise`                                       | `blur`                          |
| `fragment-duration`           | a time                                                       | `500ms`                         |
| `fragment-blur`               | a length                                                     | `3px`                           |
| `glow`                        | `on`, `off`                                                  | `on`                            |
| `glow-1`, `glow-2`, `glow-3`  | colours of the three shapes                                  | `#9440e3`, `#41d1ff`, `#dce354` |
| `glow-fade`                   | the colour each shape fades to                               | `rgb(255 255 255 / 0.1)`        |
| `glow-opacity`                | 0 to 1                                                       | `1`                             |
| `glow-blur`                   | a length                                                     | `70px`                          |
| `glow-drift`                  | how long the glow takes to move to the next slide's place    | `2500ms`                        |
| `glow-hue`                    | an angle                                                     | `0deg`                          |
| `glow-at`                     | a glow place                                                 | `full`                          |

Transitions:

- `view`: the slide fades out, then the next fades in, both blurred; blocks with the same `morph` on both slides move and resize between them.
- `fade-out`: the same fade out then in, without moving blocks.
- `fade`: both slides cross-fade.
- `slide-left`, `slide-up`: the next slide pushes in from the right or from below; going back reverses it.
- `none`: the slide changes at once.

Steps: `blur` fades a step in from a blur, `rise` also lifts it 12px, `fade` only fades it.

On a `<slide>`:

- `transition`: the transition into this slide, one of the values above.
- `glow`: where this slide's glow sits: `full`, `top`, `bottom`, `left`, `right`, `top-left`, `top-right`, `bottom-left`, `bottom-right`, `center`, or `none` for no glow. Left out, the place follows the layout and changes from slide to slide.
- `glow-seed`: any text; the same seed on the same page number always gives the same shapes.
- `glow-opacity`: 0 to 1, this slide only.
- `glow-hue`: degrees, this slide only.

`check` reports an unknown transition or glow place and a `morph` name used twice in one slide. With reduced motion, turns are instant and the glow does not move.

## Placing blocks freely

A layout arranges a slide for you. When a slide must sit exactly as drawn, put `free="true"` on it: every block it holds, inside a `<col>` too, then takes `x`, `y` and `w` in slide pixels of the 1280×720 canvas, and `h` when its height matters (pictures, embeds, diagrams). The layout stays named, so its type sizes still apply, and removing `free` with the coordinates brings the layout back. A block on a free slide without `x`, `y` and `w` is reported, and so are coordinates on a slide that is not free. Later blocks sit on top of earlier ones.

```xml
<slide id="library" layout="two-cols" free="true">
  <h2 id="b4k2qz" x="96" y="80" w="520">The library</h2>
  <col>
    <p x="96" y="180" w="420" align="center" color="muted">Every artifact, one server.</p>
  </col>
  <col>
    <img x="640" y="120" w="560" h="380" src="assets/library.png" alt="The library page" frame="true"/>
  </col>
</slide>
```

- `align="left|center|right|justify"` and `color` work on text blocks on any slide. `color` takes a theme colour, `ink|muted|faint|accent|info`, which follows the theme and its light and dark appearances, or a fixed `#RRGGBB` / `#RRGGBBAA`, which does not. Prefer the theme colours.
- On a free slide, `w="fill"` stretches a block from its `x` to the right safe margin, and a text block may take `h`: what does not fit is clipped, unless the block also has `fit="shrink"`, which shrinks its text until it fits.

### Look attributes

Your human partner tunes blocks in the viewer's tweak panel. Each setting is one attribute on the block, on any slide; `check` reports a value outside its range and an attribute on a block that does not take it.

| Attribute                   | Blocks                                         | Value                                                                                 |
| --------------------------- | ---------------------------------------------- | ------------------------------------------------------------------------------------- |
| `size="32"`                 | text                                           | font size, 8–400 px                                                                   |
| `weight="600"`              | text                                           | 100–900 in steps of 100                                                               |
| `font="Avenir Next"`        | text                                           | `mono` or a font name; a font missing on another machine falls back to the theme font |
| `leading="1.4"`             | text                                           | line height, 0.8–3                                                                    |
| `tracking="-0.5"`           | text                                           | letter spacing, -20–100 px                                                            |
| `pad="16"`                  | text, table, codeblock, code, alert, big, fact | padding, 0–200 px                                                                     |
| `fill="surface"`            | all but hr, icon and html                      | a theme colour (`surface`, `paper`, `ink`, `muted`, `faint`, `accent`, `info`) or hex |
| `opacity="80"`              | all but html                                   | 0–100                                                                                 |
| `radius="12"`               | all but hr, icon and html                      | 0–360 px                                                                              |
| `border="solid"`            | all but hr, icon and html                      | `solid`, `dashed` or `dotted`, 1 px in the theme's rule colour                        |
| `shadow="0 8 24 #00000040"` | all but hr, icon and html                      | x, y, blur in px and a colour                                                         |

```xml
<slide id="promise" free="true">
  <p x="96" y="180" w="fill" h="120" fit="shrink" size="32" weight="600" fill="surface" radius="12" pad="16">Every artifact, one server.</p>
</slide>
```

These are deliberate choices: keep these attributes when you rewrite a block, unless changing them is the point.

- An `id` on a block (short text without spaces, slashes or quotes) is how the viewer and comments know that block again. Your human partner's edits give blocks ids: keep every block id when you rewrite a slide, as you keep slide ids.

## Canvases

A deck is drawn on the wide 1280×720 canvas. When the same slides must also be cut as tall cards (3:4, 1080×1440, for phone feeds) or squares (1:1, 1080×1080), name them on `<deck>`: `canvases="wide tall"`. Wide is always kept: presenting, PDF, the audience window and Cloud use it. The viewer then offers a canvas switch, and exported pictures come out on the canvas it shows; thumbnails stay wide.

Layouts lay out again on each canvas: two columns and fact rows stack on a tall card, an image layout puts the picture under its text. Where one canvas needs something else, say so on the same slide, never in a copy of it, so a comment pinned to a block is the same pin on every canvas:

- `tall-layout="<layout>"` on `<slide>` uses another layout on that canvas.
- `tall-hidden="true"` on a block leaves it off that canvas.
- `tall-x`, `tall-y`, `tall-w`, `tall-h` on a block of a `free="true"` slide place it on that canvas, in its pixels; what you leave out keeps the wide value.

The same attributes exist with `square-`. `check` warns about one for a canvas the deck does not name. The viewer's editor and shared cursors work on the wide canvas only: on another canvas, write these attributes.

```xml
<deck title="From ugly to shipped in 14 minutes" canvases="wide tall">
  <slide id="options" layout="two-cols">
    <col><h3>Overlay</h3><p>Covers the text.</p><p tall-hidden="true">Gets noisy past five comments.</p></col>
    <col><h3>Sidebar</h3><p>No room on narrow screens.</p></col>
  </slide>
</deck>
```

## Rules

- A talk is given offline: keep fonts, scripts and images inside the artifact directory and avoid CDNs.
- Notes are not secret: they are hidden from viewers in the interface but remain in the page source.
- Your human partner can edit notes in the viewer. Saving writes that slide's `<notes>` back as plain text lines joined by `<br/>`, replacing any markup inside it, in the file the slide is written in.
- Keep the whole artifact under 20 MB.
- Your human partner can edit slides in the viewer: select blocks, drag and resize them (which makes a slide `free="true"`), type into them, change their tag, alignment, colour and every look attribute, restack blocks, change a slide's layout, add text boxes, copy, paste and delete. Each edit rewrites the slide in `deck.xml` or its include file in place and is listed by `changes`. When you write over one of their edits, `check` warns with `W_HUMAN_EDIT_OVERWRITTEN`, naming the slide, the block and what they had set: put their edit back unless you meant to change it.
- Your human partner can restructure the deck in the viewer's grid: reorder and duplicate slides, skip them, add placeholder slides, delete them, and create, rename or move groups. Each change rewrites `deck.xml` (and an include file, for a slide written there) in place, keeping the rest of the text as it was. When `check` reports `Structure: N changes by your human partner`, run `changes --artifact slides/<id>` and read them before editing the deck, so you build on their order instead of writing it back.

## Feedback

Comments are anchored to a slide, usually to a point on it. `comment list --sections threads --detail` shows the slide id, its title, the text under the pin and the message. A comment made on selected blocks lists them as `nodes`, each with its block (`#id`, or its position on the slide) and its text: change those blocks. Edit that slide, keep its id, run `check`, then reply with what changed. A comment whose slide was deleted is listed as an orphan.

Run `check --artifact slides/<id>` after every edit. Without a browser it reports XML that does not parse, tags, attributes and values the deck cannot take, files it cannot read, missing or duplicate ids, unknown layouts, missing assets and embeds whose target is not there, each naming its slide. Slides that overflow and code, diagram or formula errors come from the browser: with no browser open the result is pending, not clean.
