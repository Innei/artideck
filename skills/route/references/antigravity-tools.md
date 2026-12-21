# Antigravity CLI (`agy`) Tool Mapping

- **Invoke a skill:** there is no `Skill` tool. Call `read_file` (`view_file` in older IDE environments) on the `SKILL.md` path listed in your `<skills>` prompt block, and follow it.
- **Dispatch a subagent:** `invoke_subagent` with `TypeName` `self` for full-capability work or `research` for read-only exploration and reviews. Subagents run asynchronously and wake your turn when they finish; do not poll.
- **Todos:** there is no todo tool; `manage_task` manages background processes. Keep a task artifact instead: a markdown checklist written with `write_file` and `ArtifactMetadata` (`write_to_file` with `IsArtifact: true` and `ArtifactType: "task"` in older environments), edited as steps finish.
- **Run a command:** try `run_command` sandboxed first; pass `BypassSandbox: true` when a step needs the network or writes outside the workspace.

With the `ryugi/artifacts` sidecar enabled, `[Ryugi](sidecar://ryugi/artifacts/)` opens the conversation's latest artifact in the Auxiliary Pane.
