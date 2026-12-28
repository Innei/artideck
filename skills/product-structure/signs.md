# Signs of a Structure Problem

What goes wrong in a product's pages and flows, as opposed to how a screen looks (adeck:interface-craft `references/signs.md` covers that). Each sign is a lead to check against the code and the history, not a verdict.

## Pages

- **Two jobs on one page**: its job takes two sentences, or its primary action changes with the state of the data.
- **One job across pages**: the user has to visit one page to finish what another started, or the same edit lives in two places.
- **A pass-through page**: a step between intent and outcome that only collects a decision the app could make itself or let the user correct afterwards in place (a review or labelling step before the result exists).
- **Settings on the core path**: the job cannot be finished without leaving for settings first.
- **Content out of order**: the page leads with what the system did (progress, metadata) when the user came for the outcome, or the outcome sits below the fold.
- **Navigation by build order**: a top-level entry the core path rarely reaches, or a frequent one behind two taps.
- **Labels from the implementation**: states and pages named after pipeline stages or tables rather than what the user sees.

## States

- **A state with no surface**: an enum case or status the data reaches that no screen renders.
- **A surface with no state**: a screen branch for a status the data never reaches.
- **A dead end**: a state with no way forward (failed, offline, expired, denied) or one whose only exit is back.
- **Progress visible in one place**: work the user waits on (processing, sync, upload) shows only on a page they are not on.
- **Asked at the wrong time**: a question asked up front that the app could answer later, or deferred though its answer changes what gets recorded.
- **No way back to the result**: work finishes while the user is away (processing, generation, another device stopping) and nothing brings them to the outcome: the notification opens the app but not the thing, the list row for it cannot be tapped, the other device's stop leaves this one where it was.
- **One label for several states**: a list or badge shows the same words for states that need different actions from the user.
- **Another surface out of sight**: something running on another device, in the background or for another person that the current screen does not show.

## Paths

- **The core path grew**: the design history added pages or decisions to it, or later decisions keep removing steps an earlier one added.
- **Two entries, two destinations**: the same intent starts from two places and lands on different pages.
- **A path that cannot be resumed**: leaving midway (a call, a crash, a lock) loses the place, and nothing brings the user back to it.
