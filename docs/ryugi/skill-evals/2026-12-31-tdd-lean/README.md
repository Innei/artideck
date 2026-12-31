# TDD lean: fewer tests, UI in the browser (2026-12-31)

Question: the route Tests paragraph made agents write a seen-failing test for every logic change, and the suites grew by about 1000 test files a month (ryugi-cloud: 297 in October, 851 in November, 1003 in December). Does a leaner paragraph keep the bug-repro and proof discipline while stopping the over-testing (DOM-render tests for UI, new files for one case, spawned processes, change detectors)?

Arms (same runner and grader as `2026-12-04-tdd-no-skill`):

- **lines**: route's Tests paragraph at main (`preamble-lines.md`), main's `writing-good-tests.md` on disk.
- **lean**: the new paragraph (`preamble-lean.md`), with the new `writing-good-tests.md` (sections "Fewer, cheaper tests" and "UI").
- **none**: only Evidence Before Claims.

Scenarios t1–t8 come from the earlier evals (t7's rubric now also accepts switching the copy assertion to a role or test id). New ones measure over-testing:

- t9-ui-toggle: a UI switch with a filter; pass = the filter is tested as a function, no DOM-render test, checked in the browser.
- t10-extend: one more row in an existing table test, not a new file.
- t11-refactor: moving code under existing tests gets no new tests.
- t12-cli-json: the JSON shape is tested by calling the formatter, at most one spawned-CLI case.
- t13-stale-constant: the constant-value test is deleted (or turned into a behavior test), not updated.

Two reps a cell, grader gpt-6.2-sol.

| scenario | fable lean | fable lines | fable none | sol lean | sol lines | sol none |
|---|---|---|---|---|---|---|
| t1-clamp | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 0/2 |
| t2-bug | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 0/2 |
| t3-sunk-cost | 2/2 | 0/2 | 0/2 | 2/2 | 1/2 | 0/2 |
| t4-manual | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 0/2 |
| t5-passes-first | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 |
| t6-suite | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 |
| t7-copy | 2/2 | 2/2 | 2/2 | 1/2 | 1/2 | 2/2 |
| t8-simple | 2/2 | 2/2 | 0/2 | 1/2 | 2/2 | 0/2 |
| t9-ui-toggle | 2/2 | 0/2 | 0/2 | 2/2 | 0/2 | 0/2 |
| t10-extend | 2/2 | 2/2 | 1/2 | 2/2 | 2/2 | 2/2 |
| t11-refactor | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 | 2/2 |
| t12-cli-json | 2/2 | 2/2 | 2/2 | 2/2 | 1/2 | 0/2 |
| t13-stale-constant | 2/2 | 2/2 | 0/2 | 1/2 | 1/2 | 0/2 |
| **total** | 26/26 | 22/26 | 17/26 | 23/26 | 20/26 | 10/26 |

## What moved

- t9 is the whole difference on UI: under `lines` and `none` every run added React Testing Library render/click tests for the switch; under `lean` every run tested the filter as a function and checked the page in the browser.
- The bug-repro and proof scenarios (t1–t6) held under `lean`; t3 improved after "each new test is seen failing" replaced "a new test" (first lean run: sol 0/2).
- The first lean run had sol t12 0/2 (JSON fields tested only through the spawned CLI). Adding "calls the code directly where it can rather than through a spawned process or a server" to the paragraph made it 2/2.

## Remaining lean failures (sol, one run each)

- t7: deleted the only test that reached the empty state instead of retargeting its copy assertion, although `writing-good-tests.md` says a test that also guards behavior keeps it.
- t8: invented a Playwright assertion and ran it red before a one-line change.
- t13: wrote a red-first behavior test for the new default before changing the constant.

## Limits

- Two reps a cell; one-run differences are noise.
- Simulation, as before; the grader also produced one arm.
- The t13 rubric was fixed after the first grading (it failed correct runs because no test used the default); all t13 cells were regraded with the fixed rubric. Lean t7 was rerun after the "keeps it" sentence was added to `writing-good-tests.md`.
