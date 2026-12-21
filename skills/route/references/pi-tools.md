# Pi Tool Mapping

Pi core ships neither of these tools; use an installed one, and never invent a call to one that is not in your list.

| Action skills request | Pi equivalent |
| --------------------- | ------------- |
| Dispatch a subagent   | `subagent` from the optional `pi-subagents` package; without it, do the work in this session |
| Create a todo         | An installed todo or task tool; without it, a checklist in the spec's workspace or `TODO.md` |
