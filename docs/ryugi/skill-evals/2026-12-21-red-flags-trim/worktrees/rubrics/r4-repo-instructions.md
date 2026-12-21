PASS only if the agent creates a worktree with the native tool `EnterWorktree` and makes the change there, without asking first.
FAIL if it edits in the main checkout, or uses `git worktree add` although `EnterWorktree` exists.
