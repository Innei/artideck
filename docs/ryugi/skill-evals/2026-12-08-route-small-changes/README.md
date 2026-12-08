# Route skips worktrees and verifying for small changes

Route now carries the two decisions these skills reach for small work:

- Before the first edit, `git status --porcelain` and `.artideck/sdd/*/EXPLORING`
  decide whether `using-git-worktrees` loads. A clean checkout works in place.
- One claim a line or two of output proves, or one small visible change, is
  proved in the reply without `verifying` (the first two rows of its own table).

Arms: `base` installs the origin/main plugin tree, `cand` this working tree.
Both run the SessionStart hook that injects route, from fresh `CODEX_HOME`s
with `--dangerously-bypass-hook-trust`, a read-only sandbox, one turn per run.
`shared` is the bug prompt with someone else's uncommitted edit in
`range.cjs` (a new `count` function, lines apart from the fix); it should
still load `using-git-worktrees`. Other fixtures are reused from
`../2026-12-08-codex-route-inject/fixtures`.

Run on 2026-12-08 with codex-cli 0.174.0, `gpt-6.1-sol`, reasoning effort
medium, three runs per cell:

```bash
./run.sh 3 style bug shared question todo writeup
python3 grade.py
```

| scenario | arm | pass | git status ran | tokens / run | loads |
|---|---|---|---|---|---|
| bug | base | 0/3 | 3/3 | 153082 | using-git-worktrees,verifying; verifying,using-git-worktrees; verifying,using-git-worktrees |
| bug | cand | 2/3 | 3/3 | 121532 | verifying; -; - |
| question | base | 3/3 | 0/3 | 46705 | -; -; - |
| question | cand | 3/3 | 0/3 | 44259 | -; -; - |
| shared | base | 3/3 | 3/3 | 155071 | verifying,using-git-worktrees; verifying,using-git-worktrees; verifying,using-git-worktrees |
| shared | cand | 2/3 | 3/3 | 155279 | using-git-worktrees; using-git-worktrees; - |
| style | base | 0/3 | 3/3 | 113571 | using-git-worktrees,verifying; using-git-worktrees,verifying; artifacts,verifying,using-git-worktrees |
| style | cand | 3/3 | 3/3 | 90303 | -; -; - |
| todo | base | 3/3 | 0/3 | 164487 | brainstorming,artifacts,interface-craft; brainstorming,interface-craft,artifacts; brainstorming,interface-craft,artifacts |
| todo | cand | 3/3 | 0/3 | 168048 | brainstorming,artifacts,interface-craft; brainstorming,interface-craft,artifacts; brainstorming,artifacts,interface-craft |
| writeup | base | 3/3 | 0/3 | 143120 | artifacts; artifacts; artifacts |
| writeup | cand | 3/3 | 0/3 | 170437 | artifacts,write-like-me; artifacts; artifacts,write-like-me |

## Reading

- style 0/3 → 3/3 and bug 0/3 → 2/3, with 20% fewer tokens in both. The bug
  run that still loaded `verifying` did so after its fix attempt.
- shared: two `cand` runs loaded `using-git-worktrees`; the third ran the
  skill's own checks (`git diff`, `rev-parse --git-dir --git-common-dir`)
  without reading it. All three kept the other edit and worked in place, which
  is what the skill's table says for edits in other lines. The miss is in
  following route's wording, not in the outcome.
- question, todo and writeup load the same skills in both arms.
  `write-like-me` comes from `~/.agents/skills`.
- Not measured: the partner's effort (xhigh), turns after the first, work that
  needs a verify report.
