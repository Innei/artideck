# Codex Notes

## Subagents

executing-specs dispatches one final reviewer, and the builder check of a written design one reader. Both need multi-agent support in `~/.codex/config.toml`:

```toml
[features]
multi_agent = true
```

Which tools you get depends on the multi-agent version of your model preset. Trust your actual tool list over this file when they disagree.

- **Clean context:** `spawn_agent {fork_turns: "none"}`. The default `"all"` copies your entire transcript into the child.
- **Model:** set `model` and `reasoning_effort` together, from your current spawn allowlist. V2 hard-errors on a model outside it, and `model` alone silently resets the effort to that model's default.
- **Lifecycle:** V2 has no `close_agent`; finished children are evicted on their own. On V1, close the reviewer when its review returns.

## Waiting on children

`wait_agent` is an event subscription, not a poll: a long wait wakes the moment a child reports, as fast as a short one.

- While you still have local work, do not wait. A finished child's answer arrives with your next turn.
- Idle with children outstanding, wait with `timeout_ms` 300000-600000; completion mail does not wake an idle controller. After each stretch post one status line, run `list_agents`, and chase a child that finished without reporting.

## Codex App

When the sandbox blocks branch or push operations (a detached HEAD in a worktree the app manages), commit all work and tell your human partner to use the app's controls: **Create branch** names the branch, then commits, pushes or opens the PR; **Hand off to local** moves the work to their checkout. Suggest the branch name, commit message and PR description.
