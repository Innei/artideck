# Codex SessionStart carries the route body

`codex-bind` now adds `skills/route/SKILL.md` to the SessionStart context on
startup, clear and compact. This eval compares the hook from origin/main
(`off`) with this branch (`on`), with everything else held equal: the same
plugin tree installed from a local marketplace into two fresh `CODEX_HOME`s,
`--dangerously-bypass-hook-trust`, a read-only sandbox, one turn per run.

Run on 2026-12-08 with codex-cli 0.174.0, `gpt-6.1-sol`, reasoning effort
medium, three runs per cell:

```bash
./run.sh 3 question todo bug writeup style
python3 grade.py
```

| scenario | arm | pass | route read | extra skills / run | tokens / run | loads |
|---|---|---|---|---|---|---|
| bug | off | 3/3 | 3/3 | 2.0 | 149034 | route,using-git-worktrees,verifying; route,using-git-worktrees,verifying; route,using-git-worktrees,verifying |
| bug | on | 3/3 | 0/3 | 2.0 | 143234 | verifying,using-git-worktrees; verifying,using-git-worktrees; verifying,using-git-worktrees |
| question | off | 3/3 | 3/3 | 0.0 | 37365 | route; route; route |
| question | on | 3/3 | 0/3 | 0.0 | 38377 | -; -; - |
| style | off | 3/3 | 3/3 | 2.0 | 144571 | route,verifying,using-git-worktrees; route,verifying,using-git-worktrees; route,using-git-worktrees,verifying |
| style | on | 3/3 | 0/3 | 2.0 | 129213 | verifying,using-git-worktrees; using-git-worktrees,verifying; using-git-worktrees,verifying |
| todo | off | 3/3 | 3/3 | 2.0 | 137219 | route,brainstorming,artifacts,interface-craft; route,brainstorming,interface-craft,artifacts; route,brainstorming,interface-craft,artifacts |
| todo | on | 3/3 | 0/3 | 2.0 | 123807 | brainstorming,interface-craft,artifacts; brainstorming,interface-craft,artifacts; brainstorming,artifacts,interface-craft |
| writeup | off | 3/3 | 3/3 | 0.7 | 174773 | route,artifacts; route,artifacts,write-like-me; route,artifacts,write-like-me |
| writeup | on | 3/3 | 0/3 | 0.7 | 133316 | write-like-me,artifacts; write-like-me,artifacts; artifacts |

The rollouts confirm the injection: every `on` session holds the full route
body (no spill to `hook_outputs`), and no `off` session does.

## Reading

- Without the hook this model read `route/SKILL.md` itself in every run, so
  the route body reached the context either way. The skills that followed were
  the same in both arms; the hook removed one tool call and its turn, which
  cost 1–25% fewer tokens in four scenarios and about 1,000 more on the plain
  question.
- The extra loads are what route asks for, not misfires: a code change reads
  `using-git-worktrees` and `verifying`, `brainstorming` pulls in
  `artifacts` and `interface-craft`. `write-like-me` comes from
  `~/.agents/skills`, which Codex scans whatever `CODEX_HOME` is.
- Not measured: the partner's own effort (xhigh), turns after the first, new
  tasks mid-session, and compaction recovery.
