# Boards

One artboard, named after the product or the feature (`<product>-structure`, `<feature>-structure`), one canvas page per step and one for the audit. A new round of a step goes below the last, as adeck:artifacts says for appending. Screens use the device size of the platform (adeck:design-system `platforms/`); sheets are 1280 wide and as tall as their content.

Every round's title note starts with what it decides and why it comes now, in your human partner's language.

## Screens are whiteboard frames

Every screen, strip and lifecycle is drawn on one whiteboard named like the artboard (`<product>-structure`), one frame per screen, and the artboard shows each frame as a board: `{"type": "whiteboard", "whiteboard": "<product>-structure", "frame": "<frame id>", "page": "<canvas page>"}` with no w/h, so the board takes the frame's size. Flows, choice groups, stickies and comments then work on them like on any board.

- One whiteboard page per step (`pages.json`), so a step's frames sit together for whoever opens the whiteboard.
- Frame ids say page and state (`f-result-empty`, `f-recording-offline`) and never change: boards, comments and later rounds point at them. Name each frame what its board is titled.
- Frames at the size of the device each screen runs on (a phone 402×874, a desktop window 1280×800, a watch 208×248); which devices the product has is a decision of step 1, never a default. A strip of the core path is one frame per step, small screens are fine there.
- Inside a frame: rectangles with labels for regions and controls, text for real copy and data, arrows only inside a lifecycle or a mini-screen flow (below). Arrows between screens belong on the artboard as flows, not on the whiteboard.
- Shapes joined by a labelled arrow sit about 160px apart; closer, the label covers the shapes and Check warns.
- Write the whiteboard first and run its Check, which completes and measures the shapes only while the whiteboard is open in a browser (open each whiteboard page with agent-browser when it is installed); then write the artboard boards and run the artboard's Check.
- To change a screen, edit its frame: the board follows. A new option is a new frame, never an edited one, so the picks already made keep what they saw.

Sheets, the state matrix, the navigation board and the audit stay HTML boards: they are tables, read for their content.

## 1 · Core

- **Job**: one sentence in the user's words, with who and when ("after a 1:1, see what we agreed without replaying it").
- **Core path**: a strip of small screens from the moment of intent to the outcome, each step labelled with what the user does or waits for. Under it the counts: pages crossed, decisions asked, waits and their length when known. In C, the strip is the path as it runs today: screenshots at half size (w 201) connected as a flow, a sketch where no screenshot exists.
- **Objects**: each stored thing the job handles, as a lifecycle: its states as nodes, the event or action that moves it as labelled edges, from the status fields or the doc. Mark the states the user can see and the ones only the system knows. Draw it as a frame on the whiteboard, states as shapes and edges as arrows.

A and B: two or three choice boards for the core path when the job can be served differently (results first versus review first, it comes to you versus you open it), each a mini-screen flow with its counts.

## 2 · Pages

A **page sheet** board per area of the navigation. Each page is one card:

| Field         | Holds                                                                    |
| ------------- | ------------------------------------------------------------------------ |
| Job           | The one question this page answers for the user                          |
| Primary       | The one action it exists for                                             |
| Content       | What it shows, in order of importance, with the real field names         |
| Leaves out    | What a reader might expect here and the page that carries it instead     |
| Entries       | Every way in: navigation, links, notifications, deep links, other pages  |
| Exits         | Where each action leads                                                  |
| Source        | Route, file, doc section or decision                                     |

Then a **navigation** board: top-level entries in the order the job needs them, each with how often the core path reaches it, and what sits behind each (stack, sheet, modal). Entries from outside the app (notifications, widgets, links) are entries too, often the main ones.

A and B: a page whose shape is still open (the home, the first run) is a card on the sheet that names this round's choice group; its options are full-size frames of that page, or mini-screen flows when the option is a sequence.

## 3 · States

A **state matrix** board: pages as rows, the object states each meets as columns, plus the system states the core path depends on (notifications off, no network, a permission denied). A cell holds what the page shows and the one way forward; an impossible combination is greyed with why. Sketch the screens for the cells that are not obvious (first run, failed partway, read-only, waiting on another device) as frames, shown as boards beside the matrix. An empty cell is a finding, not a gap to fill quietly. In A and B, a cell whose way forward is a policy rather than a fact (how hard to chase a missed task, whether a weekly change needs confirming) names a choice group of this round, with the options drawn as frames or mini-screen flows; a default you set without asking is marked as yours in the cell.

## 4 · Flows

Connected screens with labelled edges and condition notes (Flows in the artifacts CLI artboard writing description): the core path first, then one flow per fork. Each edge says the action or event; each fork says its condition. Cross-surface flows put the surfaces side by side in time.

- A control on the screen is the edge: the notification's Start connects straight to the player, labelled with the control. A condition note is only for a fork the system decides (could the photo be read, is there a network).
- The full-size screens are the mini-screen sketches of the earlier rounds drawn at full size, with the same content, so the flow shows what was picked. A screen that appears in several flows is one frame shown by several boards.
- Done when every cell of the state matrix is reached by some flow and has an exit.

## Audit

An **audit** board with the findings as rows (`page or flow — sign — evidence — proposal`), defects first. Each hypothesis names its choice group (canvas page and group title) on the page of the step it changes.

A proposal's options are boards in a choice group, so they stay unconnected; each option is one frame holding its whole alternative as a mini-screen flow, the baseline first, with its core-path counts at the top so the options compare at a glance and its sources at the bottom.

## Mini-screen flows

An option that is a path (an audit proposal, a core-path choice in A and B) is drawn as a row of small screens, 120 apart, joined by arrows labelled with the action. Each screen is the device the step happens on, at half its size (a phone 200×434, a desktop window 640×400, a watch 104×124); when the path crosses devices or has a step with no screen (a voice reply, a notification, a spoken answer), the row shows each step where it happens, side by side. Each screen is a real page sketched: its regions, copy and data as on the full-size frames, the control tapped at that step outlined in orange, a pass-through or conditional screen dashed, a sheet as an opaque rectangle over the page beneath. A caption under each screen says the step and the device. Labelled boxes standing for screens are not enough: the reader compares what they would see.
