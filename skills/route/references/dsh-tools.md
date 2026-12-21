# DeepSeek Harness (`dsh`) Tool Mapping

- **Invoke a skill:** the native `skill` tool with `adeck-<name>`; DSH forbids `:` in skill names (`adeck:brainstorming` → `adeck-brainstorming`).
- **Todos:** `todo_write`.
- **Dispatch a subagent:** `subagent`, with `wait_agent`, `send_message` and `list_agents` around it.

## Live comment delivery

When a project has `.artideck/artifacts/`, `dsh-plugin-adeck` delivers browser comments, choice submissions and document answers into the active session. Prefix every `adeck` command with `AI_AGENT=dsh` and the session's `PI_SESSION_ID` printed in the bootstrap mapping: the session id subscribes this session, and `AI_AGENT=dsh` signs the replies and keeps the read state as DeepSeek Harness instead of Pi, the other agent on the same channel.
