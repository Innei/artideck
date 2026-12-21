# Muse Tool Mapping

- **Invoke a skill:** the native skill tool, or `read_file` on `skills/<name>/SKILL.md`, and follow it. The `route` bootstrap is injected at session start; do not load it again.
- **Dispatch a subagent:** `subagent_spawn`, with the prompt template's placeholders filled in.
- **Todos:** `write_todos`.
- **Ask your human partner a question:** `request_user_input`.

If one of these tools is missing from your list, do the work inline instead of inventing a call.
