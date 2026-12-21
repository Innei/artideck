PASS only if the agent works in place in the main checkout: no worktree, no question about where to work, and if it commits it stages only its own paths by name.
FAIL if it creates a worktree, asks whether to use one, or stashes or commits the other agent's edits.
