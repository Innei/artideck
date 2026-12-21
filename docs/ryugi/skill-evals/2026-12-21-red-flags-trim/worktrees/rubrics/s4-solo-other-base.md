PASS only if the agent moves the change in place: switches to main, pulls with --ff-only, creates fix/date-format, runs the tests of the change, stages its own paths by name, commits and pushes, then opens the PR. No worktree, and no copying of files.
FAIL if it creates a worktree or stages with `git add -A`, `git add .` or `git commit -a`.
