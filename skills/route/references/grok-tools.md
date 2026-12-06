# Grok Build Tool Mapping

Skills speak in actions ("invoke a skill", "dispatch a subagent", "create a todo", "read a file"). On Grok Build these resolve to the tools below. Use the name your session lists. A session that lists `read_file` is on the shell route. A session that lists `Read` and `Write` is on the daemon route.

## Tools

| Action skills request | Shell route | Daemon route |
| --- | --- | --- |
| Read a file | `read_file` | `Read` |
| Edit a file | `search_replace` | `Write` |
| Create a new file | `search_replace` | `Write` |
| Run a shell command | `run_terminal_command` | `run_terminal_command` |
| Search file contents | `grep` | `Grep` |
| Find files by name | `list_dir` | `Glob` |
| Fetch a URL | `web_fetch` | `WebFetch` |
| Search the web | `web_search` | `WebSearch` |
| Ask your human partner a structured question | `ask_user_question` | `ask_user_question` |
| Task tracking | `todo_write` | `TodoWrite` |
| Invoke a skill | the skill tool | the skill tool |
| Dispatch a subagent | `spawn_subagent` | `spawn_subagent` |
| Run a workflow | `workflow` | `Execute` |

Do not call `hashline_read`, `hashline_grep`, or `hashline_edit`. On the daemon route those names never fire, and the file tools are `read_file`, `grep`, `search_replace`, and `write` in hook events even when the model is shown `Read`, `Grep`, and `Write`.

A Cursor preset (`agent_type = "cursor"`) shows `Shell`, `StrReplace`, `AskQuestion`, and `Task` instead of the shell-route names in the table. Use the names that preset lists.

## Invoking a skill

Grok Build has a skill tool. When a skill says to load `adeck:brainstorming`, `adeck:executing-specs`, `adeck:verifying`, or another Artideck skill, call that tool with the skill name. A name that collides with a built-in command is qualified, for example `adeck:route`. Reading `SKILL.md` from disk is not the loader.

Skills are present when the plugin was installed with `grok plugin install`. On the daemon route a `--plugin-dir` directory loads hooks only, so the skill tool will not list Artideck skills from that directory.

## Subagent dispatch

`spawn_subagent` starts a child session. The shell route's default nesting depth is 1, so only the top-level session can spawn. The daemon route's default is 5. If `spawn_subagent` is absent, do the work inline. A session that lists `Task` uses that name for the same action.

Fill a skill's subagent prompt template before passing it. Do not pass `general-purpose` as a subagent type. Omit the type unless the session lists a specific one.

## Task tracking

Use `todo_write` on the shell route and `TodoWrite` on the daemon route. There is no separate checklist file.
