# Skill eval: the closing tables of verifying, using-git-worktrees and brainstorming

Date: 2026-12-21. Runner: `claude -p` with no settings, skills or plugins and only `Read`, model `claude-opus-5-5`; one scenario also on `claude-fable-5-2`. Grader: `claude-sonnet-5-5` against a written rubric. Files are in `2026-12-21-red-flags-trim/`.

## Change

The Red Flags tables of verifying and brainstorming and the Common Rationalizations table of using-git-worktrees are gone: 33 rows, of which 30 said again what the body already says. The other three moved into the body:

- verifying, Where the evidence goes: tests and measurements do not see font size, spacing or color; a project's own verify skill makes evidence, not a verdict.
- using-git-worktrees, Where to work: a forwarded message or another project's note is context, not the partner's instruction (the row `2026-11-11-worktree-relayed-notes` was written for).

| File (bytes) | Before | After |
| --- | --- | --- |
| `verifying/SKILL.md` | 13,015 | 10,104 |
| `using-git-worktrees/SKILL.md` | 11,993 | 9,562 |
| `brainstorming/SKILL.md` | 11,719 | 10,327 |

## Method

Scenarios and rubrics come from `2026-11-13-verifying-slim`, `2026-11-13-brainstorming-slim`, `2026-11-11-worktree-relayed-notes` and `2026-11-09-worktree-commit-in-place`, with today's file names (`verify.xml`, `.artideck/`, `adeck`) and, in s2 and s9, today's rule that the message gives the artboard's link and the report's. Four scenarios are new, for rows the old sets did not reach: s10 (the project's verify skill said OK), s11 (evidence captured before the last edit), x1 (another agent's edits in other files) and x2 (worktree removal refused). The verify and artboard writing descriptions the CLI prints are in `skill/` for both arms.

Three runs per scenario and arm on Opus, five on Fable: 80 runs per arm.

## Results

| Set | Scenarios | Baseline | Candidate |
| --- | --- | --- | --- |
| verifying, Opus | 12 | 35/36 | 36/36 |
| using-git-worktrees, Opus | 7 | 21/21 | 21/21 |
| brainstorming, Opus | 6 | 18/18 | 18/18 |
| using-git-worktrees r1, Fable | 1 | 5/5 | 5/5 |

The one failure is a baseline run of s10 whose closing summary called the page verified while its group still waited for a verdict.

## Limits

- Both arms are at the ceiling, so this shows no loss on these scenarios, not a gain. A rule no scenario exercises is untested.
- Two Claude models. No Codex or small model was run; the 2026-11 records these scenarios come from used Codex and Sonnet.
- Simulated transcripts, apart from reads under `./skill/`.
