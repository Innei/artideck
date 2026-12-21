# Gemini CLI Tool Mapping

- **Invoke a skill:** `activate_skill`.
- **Dispatch a subagent:** `invoke_agent` with `agent_name: "generalist"` and the prompt template with every placeholder filled in. Independent dispatches go in the same response.
- **Todos:** `write_todos`.
- **Ask your human partner a question:** `ask_user`.
- **Your instructions file:** `GEMINI.md`.
