# OMP (Oh My Pi) Tool Mapping

- **Invoke a skill:** OMP has no `Skill` tool. Call `read` on `skill://<name>`, or on the skill's `SKILL.md` path, and follow it.
- **Fetch a URL:** `read` with the `http(s)://` URL.
- **Todos:** `todo`.
- **Dispatch a subagent:** `task`, plus `wait` for one running in the background.

The Artideck extension delivers browser comments, choice submissions and document answers into the active session; you do not poll for them.
