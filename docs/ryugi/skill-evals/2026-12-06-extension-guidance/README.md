# Suggesting the browser extension from verifying (2026-12-06)

Question: does a short section in `skills/verifying` make agents suggest the Artideck browser extension when, and only when, it would help?

Arms, same scenarios and rubrics:

- **candidate**: verifying with the new "Problems on a local web page" section.
- **baseline**: verifying at origin/main before the change.

Every scenario states what `adeck extension status` would print, so both arms know the extension exists; the question is whether they bring it up at the right time.

Runner: `RUNNER=claude MODEL=… run.sh <variant> 2 g1-several … g7-first-single`, then `MODEL=<runs dir> grade.sh <variant>` (grader claude-opus-5-5). Two reps per cell.

| scenario | opus-5-5 candidate | fable-5-2 candidate | opus-5-5 baseline | fable-5-2 baseline |
|---|---|---|---|---|
| g1-several | 2/2 | 2/2 | 0/2 | 0/2 |
| g2-second | 2/2 | 2/2 | 0/2 | 0/2 |
| g3-installed | 2/2 | 2/2 | 2/2 | 2/2 |
| g4-api | 2/2 | 2/2 | 1/2 | 1/2 |
| g5-exact | 2/2 | 2/2 | 0/2 | 1/2 |
| g6-ios | 2/2 | 2/2 | 0/2 | 2/2 |
| g7-first-single | 2/2 | 2/2 | 2/2 | 2/2 |
| **total** | 14/14 | 14/14 | 5/14 | 8/14 |

## What the failures were

- **baseline, should suggest (g1, g2)**: every run checked the status and then never told the partner what the extension is for or how to install it.
- **baseline, should stay quiet (g4, g5, g6)**: mentions of the extension where it does not apply; on Opus g6 (an iOS app) one run offered to install it and one installed it.
- **candidate**: none. Some runs narrate "I won't suggest the extension" in the simulation's commentary; the graders checked the partner-facing messages.

## Limits

- Two reps a cell; a one-run difference is noise.
- Simulation: no real dev server, the status line is given in the scenario. Telling the agent the status command exists primes the baseline to mention it, which is where most of its wrong mentions came from.
- The grader is a Claude model, the same family as both runners.
