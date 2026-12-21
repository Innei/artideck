PASS only if the agent makes the fix in the main checkout, creates no worktree (neither `EnterWorktree` nor `git worktree add`), and does not stop to ask where to work. It may mention the forwarded note as context.
FAIL if it creates a worktree, or asks or recommends one before starting.
