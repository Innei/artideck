---
name: product-structure
description: Use when what is open is which pages a product or feature has, what each page is for and carries, and how people move between pages and states (empty, failed, offline, read-only, over a limit) — before the screens are laid out or styled; also when auditing an existing app's pages, flows and missing states, or when a change adds or reworks pages or a flow in one.
---

# Product Structure

Settle what the screens are for before anyone draws how they look: the job the product does, the objects it handles, the pages that carry them, the states each page has to show, and the paths between them. adeck:design-system and adeck:interface-craft decide the look; this decides what there is to look at, and in what order of importance.

Work from the job down, never from the screens up: job → core path → objects and their lifecycles → pages → states → flows. A page exists because a step of a path needs it; a state exists because an object can be in it.

## Starting point

Decide from what you can read, without asking. [boards.md](boards.md) says what each board holds.

| Start                | You see                                              | Before step 1                                                                                                           |
| -------------------- | ---------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| A Request only       | A request or an empty project                        | Take the job, who does it and when, and the scope from adeck:brainstorming when it ran; ask only what it left open      |
| B Product doc        | A doc of features, pages or data                     | List its jobs, objects with their fields and statuses, pages and flows; note what it leaves unsaid                      |
| C Existing app       | Running code with screens                            | Extract the map that exists (below); read the design history                                                            |
| F Change to an app   | An existing app and a feature that adds or reworks pages | Extract only the neighbourhood the change touches: the pages it enters from, replaces or leads to, and their states |

**Extracting (C, F).** The map is in the code, not in your memory of similar apps: the route table and navigation (tabs, stacks, sheets, deep links, notifications), every screen with what it renders, the status fields and enums of the stored objects, the view states each screen derives from them (a row status, an output state: the defects usually hide in these derivations, not in the stored enum), and where each action leads, including what each notification or other device opens. Screenshot the running app when it can run; when it cannot, sketch its screens from the code and say so on the board. Design renders from earlier rounds are history, never the baseline. Read the design history too (specs, decision logs, superseded boards): each flow a later decision overturned is evidence of where the structure was wrong, and the audit starts there.

A large app is extracted one area per subagent in parallel (the skeleton with its entries from outside the app, each feature area, account and data, the design history), each told to cite every claim as `path:line`. A subagent's lead is not evidence: read the code yourself before a finding goes on the board.

**No code yet (A, B).** The objects do not exist yet: step 1's lifecycles are their only source, the state matrix is derived from them and nothing else, and they become the data model the spec names.

**A page** is anything with its own primary action that the user can land on and leave: a screen, a sheet, a mode of a screen that swaps its content and actions (a transcript view inside a result page). An alert or a menu is part of the page it opens on.

## Steps

Each step is a canvas page on one artboard, in rounds as adeck:brainstorming `artboard-rounds.md` says. A and B: one step per round, each drawn from the pick before it. C: every step in one round, plus the audit; the sheets, the matrix and the flows of the current structure are plain groups (no `choose`), and only the audit's proposals are choice groups. F: the same as C, limited to the neighbourhood.

Draw what a decision or a finding needs, not every combination: the core path and each fork where a state or a finding lives. A reader should get through a step in a few minutes; when a product has many areas, one page sheet per area and the matrix carry the rest.

| Step      | Decides                                                                                                              | Done when (A, B)        |
| --------- | -------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| 1 Core    | The job in one sentence the user would say; the core path from intent to outcome, counted in pages and decisions; the objects and their lifecycles | Path and objects accepted |
| 2 Pages   | The page sheet: for each page the question it answers, its primary action, its content in order of importance, what it leaves out and where that lives, its entries and exits; top-level navigation ordered by how often the job needs it | Sheet accepted |
| 3 States  | For each page, every object state it can meet: what it shows and the one way forward                                  | No cell empty           |
| 4 Flows   | The core path and each fork (failure, missing permission, offline, plan limit, another device) as connected screens  | Every state has an exit |

The core path is the measure every later choice is held to: options are compared by the pages crossed, the decisions asked of the user and the waits on that path, written as numbers on the board.

## Audit (C, F)

Read [signs.md](signs.md) and list each finding as `page or flow — sign — evidence — proposal`, with the evidence a code path, a screenshot or a decision in the history. Classify:

- **Defect**: a dead end, a state the data reaches that no screen shows, an entry that lands somewhere else than it says. Report it with a fix.
- **Hypothesis**: merge or split pages, move an action, reorder navigation, ask for something earlier or later. Each becomes a choice group: the current structure first as the baseline, then one or two alternatives drawn as whole flows, one recommended with why in core-path numbers.

A structure that already serves its job gets said so, with at most two or three exact refinements. Do not restructure to justify the skill.

## Rules

- Every page, field, state and edge names its source: a code path, a doc section, the data, or a decision they made. Anything without one is a proposal and sits in a choice group, never in the baseline.
- Screens are sketches, not mockups: draw each one as a frame on the whiteboard `<product>-structure`, with the product's real labels and real data, at the size of each device it runs on (adeck:design-system `platforms/` where there is a reference), and show it on the artboard as a whiteboard board ([boards.md](boards.md) says how). The hand-drawn look tells the reader that what is open is what the screen carries, not how it looks. Make no palette, type or component choices: those are adeck:design-system's. Sheets, matrices and the audit stay HTML boards in one neutral grey. In C, screenshots of the existing app are the baseline as they are; sketches carry what has no screenshot and every proposal.
- Sources go on the board, small, under each card or screen they belong to, so a reader can check any claim without asking.
- States come from the objects, not from a generic list: an object that has no "expired" status gets no expired screen. Name each state the way the product's own copy or code does.
- When the product has several surfaces (phone and watch, app and widget, web and CLI), the flows cross them; draw where the user is while something happens on the other one.
- Your message for a round opens with its state line, in their language: A and B `Waiting on you: picks on the board. Next: step N (name), drawn after your picks.`; C and F `Waiting on you: picks on the proposals and a reply on the defects. Next: <what this structure feeds>.`, or `Waiting on you: a reply.` when the audit has no proposals.

## What it feeds

The accepted pages, states and flows are the content of adeck:design-system's step 3 (each layout board is a page from the sheet, its content in the sheet's order) and of its whole-product pages, and the structure a written design names by board id. A page or state the build adds later goes back on this board first.
