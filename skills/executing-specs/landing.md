# Landing a branch

Run the `<base>` steps in the checkout that has `<base>` checked out: the
main repo root if you worked in a worktree, the same checkout if you
worked on a branch. Run the branch steps where the branch is checked out.

**Squash** ("merge it" means this):

```bash
git switch <base> && git pull --ff-only
git merge --squash <branch>
git commit          # one message for the whole branch, in the repo's style
<the project's test command>
```

**Rebase** (only when they ask for it):

```bash
git switch <base> && git pull --ff-only
git rebase <base>                 # on the branch
<the project's test command>      # on the rebased branch
git merge --ff-only <branch>      # on <base>
```

**PR:** push the branch and open it against `<base>`. If you are asked to
merge it, use `gh pr merge --squash` (or `--rebase` when asked).

When waiting on CI, start at the main checkout before worktree removal.
Use `gh run watch <run-id> -R <owner/repo> --exit-status` for a known run.
For custom polling, sleep only after a successful query reports pending.
If the REPL says its starting directory is missing or the command did not
run, end the evaluation immediately. Resume the same read-only query from
a fresh evaluation at the verified main root with the original repository
and run ID, commit SHA or package version. Never repeat the publish.

**The design's record on Cloud:** when your turn ends, what you pushed to the
default branch or opened as a PR is attached to the design this spec points
to. Leave that to the hook; attaching it yourself as well can list the same
work twice. It misses what git was not told to do in a command of yours: a
push made inside a script, a PR opened in the browser, work landed from
another machine. After one of those, look at
`adeck deliver --list --artifact <type>/<id>`, and attach what is missing with
`adeck deliver <PR, commit or compare link> --artifact <type>/<id>`.

Once it has landed, remove the worktree if you made one, per
adeck:using-git-worktrees, delete this spec's workspace directory, then delete the branch — part of the
landing they asked for, not a separate question: `git branch -d
<branch>` after a rebase, `git branch -D <branch>` after a squash (git
cannot see a squashed branch as merged).
