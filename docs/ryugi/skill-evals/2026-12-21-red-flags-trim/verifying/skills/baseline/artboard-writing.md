# Artboard writing

Write `canvas.json` and board HTML/media under `pages/`. The server keeps a human's board positions over a stale write to `canvas.json`; nothing checks board HTML under `pages/`. Preserve human edits, stable IDs and positions. Never edit comments.json or `.state/`.

## Writing order

Before designing new screens for an existing project, run `adeck project-board` to inspect the project's Cloud-curated UI baseline (read-only directory by page and group; use `adeck get <board-url> --download` to inspect files in read-only cache) so new task artboards build on current UI conventions instead of editing the project board directly.

New artboard or round: apply canvas changes as soon as the structure is ready, before composing a large HTML batch. Scripts and batch writes are fine: canvas first, then HTML with the focus group first; other boards may run in parallel. Existing board content edits need HTML only unless layout, grouping, metadata or focus changes: edit the lines that change instead of writing the file again.

Change an existing `canvas.json` with `canvas patch --artifact artboard/<id>` instead of rewriting it. Pipe it a JSON object holding only what changes (`{"boards": {"q2-a": {...}}, "groups": {"q1": {"recommend": "q1-a"}}}`): objects merge key by key, `null` removes a key, an array replaces the one there, and everything you leave out stays, positions included. It prints the ids it added, changed and removed. `get --artifact artboard/<id>` lists its pages, groups and boards; `--board <boardId>` prints one board's canvas entry and HTML; `--detail` prints the canvas without the positions the server placed.

## canvas.json

```json
{
  "version": 1,
  "title": "Delivery settings",
  "activePage": "settings",
  "pages": [{ "id": "settings", "name": "Settings" }],
  "boards": {
    "q1-a": {
      "file": "pages/settings/retry.html",
      "page": "settings",
      "w": 640,
      "h": 400,
      "title": "Fixed delay",
      "props": { "strategy": "fixed" }
    },
    "q1-b": {
      "file": "pages/settings/retry.html",
      "page": "settings",
      "w": 640,
      "h": 400,
      "title": "Exponential",
      "props": { "strategy": "exponential" }
    }
  },
  "groups": {
    "q1": { "title": "Retry strategy", "boards": ["q1-a", "q1-b"], "choose": true, "recommend": "q1-b" }
  },
  "notes": {
    "round-one": {
      "kind": "title",
      "page": "settings",
      "text": "Delivery settings · round 1",
      "description": "Pick how a failed delivery is retried. Comment on a board, or answer in the terminal."
    }
  }
}
```

- **Title**: readable, distinct from the slug.
- **Boards**: HTML boards require file/page/w/h; x/y, title and interactive are optional. Media boards use type:"image"|"video" and src instead of file. An image board may leave out w/h: without w it takes the image's own width, without h the image's aspect, so give w to show a 2x screenshot at 1x. A video board needs w/h.
- **Props**: options of one choice that differ only in a few values (a token, a copy line, a state) are one file. So are options that are the same page with a part added, removed or restyled (an extra line, button or section): props switch those parts (`"recs": true`) and carry their copy. Options that arrange the page differently (navigation moved, regions reordered or regrouped) get their own files and no props, even when much of their content repeats; the parts they share (top bar, table styles, a scene script) go in one stylesheet or script under `pages/` that each file links, never into `tokens.css`. Each board passes what differs as `props`, a JSON object of at most 4096 characters, which the page reads as `window.ryugiProps` before its own scripts run. Props carry only an option's departures from `tokens.css` and the page's own defaults: CSS variables keyed by their name, other values by what they set. Values that differ per mode go one level down under `light` and `dark`, mode first, then variable: `"short": { "file": "pages/pay/button.html", "props": { "label": "Pay", "light": { "--button-bg": "#2563eb" }, "dark": { "--button-bg": "#3b82f6" } }, ... }`. A value no token holds yet goes into `tokens.css` with a default that changes nothing and still combines with other values (`0 0 0 0 transparent` for a shadow, `transparent` for a colour); props override it. New props reload that board and leave only it for Check. Comment threads and selected nodes include their board's props: read them with the file.
- **Resources**: relative paths under pages/; other directories are not served. Limits: 8MB per media file, 20MB per artboard. Video: mp4(H.264)/webm. Verify clips trim idle ends with one second context and retain originals; trim:false preserves timing/narration. Check recordings/pending before handoff.
- **Tokens**: the product's current tokens live in one `pages/tokens.css`, linked by every board; never copy token values into each board. Light values sit on `:root, [data-appearance="light"]`, dark ones under `[data-appearance="dark"]`, the attribute the mockup shell also carries, so a light half inside a dark one keeps its own values; a light-only product writes no dark block. An option that changes a token passes only the new value, as props, and its page sets each mode's props as CSS variables on the element carrying that mode's `data-appearance`; the option showing current values passes none and reads `window.ryugiProps` as `{}`.
- **Groups** contain board IDs from one page: plain groups organize, choose:true + recommend:<member> asks a choice (one pick unless it has combine, below), verify:true + from:<environment/build> + capturedAt:<real ISO capture time> asks a verdict. Never combine choose and verify. When some options of a choice can be taken together, list each set that can in `combine`: `"combine": [["chat-dock", "chat-cmdk"]]`. A pick inside one of those lists adds to the picks; any other pick replaces them, so options outside every list stay exclusive. A board may sit in several lists (`[["a", "c"], ["b", "c"]]`: a or b goes with c, a and b never together). Leave combine out when every option excludes the others. With combine, recommend may name a whole list: `"recommend": ["chat-dock", "chat-cmdk"]`. A group's title is its short question; the round's title note names the round, so the two never repeat each other.
- **Notes** require kind (title/sticky/condition), page and text. Titles may leave out x/y; a sticky without x/y needs `beside: <group or board id>`; a condition needs x/y. Sticky w defaults to 240, optional color is #RGB/#RRGGBB.
- **Titles** name a round or area in one short line: at most 40 full-width or about 70 Latin characters, size defaults to 96. Everything that explains it (what changed, how to answer, where to start) goes in the title's `description`, drawn smaller under it and wrapped at 40 characters, or at the title's w when that is narrower. A description makes the note taller: keep boards clear of its whole rectangle.
- **Edges** connect boards that follow one another: read the `flows` topic first.
- **Opening view**: activePage is the opening default; existing readers keep their page. Top-level `focus` `{target:<board/group/note>}` guides first ready content/phone question without resetting open camera/drafts. Share ?page=<id> for a new area.
- **Placement**: leave out x/y and the server places what you wrote as soon as it sees `canvas.json`, so you never read `layout.json` or work out coordinates. A new title goes 120 below everything on its page. A group goes into the last round on its page, or the one `round: <title id>` names: 80 below the round's title, 240 below the round's previous group, boards left to right in `boards` order, 80 apart. `columns: <n>` wraps a group into rows of n, 160 apart; a verify group of design | actual pairs is `columns: 2`. A board added to a placed group joins its last row. A sticky with `beside` sits 80 to the right of that group or board and follows it when it grows. A rewrite of `canvas.json` that leaves out positions the server placed gets them back. Write x/y only for an arrangement of your own, measured between board rectangles: 80px horizontal board gap, 160px row gap, group frame 144px above and 48px outside its boards, 240px between groups, notes >=80px clear. Check moves apart overlaps among what you changed since the last Check and lists each move under `W_MOVED`; an overlap it cannot settle stays a warning.
- **Sizes**: desktop1280x800, phone402x874, tablet834x1194, component640x400. A board at any other size (a component, a long page) takes the height its content needs when Check runs, growing or shrinking, and what sits below its row moves with it, so leave its h to Check; `"fit": false` keeps its h. Without agent-browser Check only grows boards. A device size keeps its h. Content taller or wider than its frame is `W_BOARD_CLIPPED`: fix the size or the content. A page whose height comes from the viewport (vh, 100%) only grows once: give it a height of its own.

## Board HTML

Write complete HTML ending `</html>` (last when streaming), with the board's own CSS/scripts inline, linking only `tokens.css`, the shared files above and CDN libraries, html/body margin0. Any npm library loads from a CDN with its version pinned; nothing is preloaded, so use one instead of hand-writing its equivalent. Missing or unfinished files stay pending. Use native, accessible labelled controls with visible state changes. Static by default, though a shared script may render the markup options share; interactive:true enables PLAY.

Each board/expanded view has independent iframe state: use memory, no localStorage/sessionStorage/cookies. Keep shared-state flows in one board; relative links stay inside its iframe. Replay, HTML edits and page changes/reloads reset prototype state; selected/playing/tweaked frames stay mounted on the same page.

`ryugi-icon name="copy" size="18"` supplies Lucide icons; label actions. Find names with `adeck icons <english words>` (`adeck icons delete trash`); Check names unknown ones.

## Feedback

Choice lifecycle: title notes define rounds. Read comment list --sections threads,groups,rounds --detail; act only on submitted rounds and read their threads. A group with combine lists every pick in `choices`. A group in state `explore` has no pick: the human ruled out the boards in `explore.exclude` and asks for more options around `explore.keep`, following `explore.note` (`[[boardId]]` names a board). Answer it in the next round with a group of the same question: add each kept board again as a new board with the same file and props, then 2–4 new options that follow the note and avoid what was excluded, each titled after where it comes from (`A layout × C colour`). When everything was excluded, try a different direction. If human answered in terminal, record actual picks with comment choose (`--board a,b` for a combination; `--exclude c,d` and `--explore <text>` for boards ruled out and a direction) and comment submit --round <id>. Withdrawal means wait. Add next round below, not over the old one. Documents can reference groups/boards using inline ref; preserve referenced keys.

Marked comments: each `marked` line describes one mark. A box on an image or video board can end with `· at t=<s>` (the video frame) and `· crop <path>`: open that JPEG with your image reader before acting; it shows what the box covers.

## Check

Run Check before you claim ready; clear pending and errors (warnings are advice). The server also checks the artboard itself when your turn ends and tells you what needs you: errors, a script that threw on a board, boards whose files are missing or unfinished, and boards no browser loaded. That arrives on the comment watch, or in Claude Code as the reason your turn does not end yet. It catches what a turn left behind; it does not replace the Check you report on.

`browser_not_run:<board>` means no browser has loaded that board since its file, or a file under `pages/` that is not a board, last changed; the bare `browser_not_run` beside these only says that some board has not run, and clears with them. When the machine has agent-browser (`adeck doctor` lists it), Check loads those boards itself before it answers. Otherwise boards load only on the open page and near the view: open the artboard, go to each page Check lists under `Show` (`?page=<id>`), bring those boards into view, then run Check again. Editing one board or moving boards keeps the other boards' results; editing a file several boards share sends all of them back, and a browser showing them reloads and reruns them on its own. With neither, report Check as incomplete.

## Verify groups

Verify lifecycle: put screen evidence in new verify groups with real from/capturedAt and language-matched titles/stickies, on the page with page id `verify` (name "Verify"); the viewer shows that page as its own verify entry beside the page menu, not as a design page. Record pass/reject only on human instruction. On rejection, repair behavior, replace evidence (resets pending), reply and leave the thread open; passing closes it. Preserve passed evidence unless asked. Command-output claims/gaps belong in a verify report. Inspect screenshots/recordings before any visual claim.
