# Artideck for OMP (Oh My Pi)

Complete guide for using Artideck with OMP (`omp`).

## Installation

Install or link this repository with OMP's native plugin manager:

```bash
omp plugin install https://github.com/Innei/artideck
```

For a local checkout:

```bash
omp plugin link /path/to/ryugi
```

Verify installation:

```bash
omp plugin list
omp plugin doctor
```

Start a fresh OMP session after installing or updating.

## How It Works

1. The repo-root `package.json` declares `"omp": { "extensions": ["./.omp/extensions/ryugi.ts"], "skills": ["./skills"] }`.
2. `.omp/extensions/ryugi.ts` adds the `route` bootstrap (`adeck:route` + OMP tool mapping) the way Claude Code's SessionStart hook does: `before_agent_start` returns it as a hidden custom message, which OMP persists once in the session right after the first user message, and every later request replays it in place. The next prompt adds it again only when the session's model context no longer holds it: after compaction, after `/clear`, and in a new session (`/new`, or a branch cut before it). A resumed session keeps its one copy.
3. On `session_start`, and again whenever `/new`, `/resume` or `/fork` moves the process to another session (`session_switch`, `session_branch`), the extension (re)spawns `adeck-hook watch pi` for the current session (installing `adeck-hook` in the background if absent, safely invoking `node` rather than `omp.exe`) and delivers browser comments, choice submissions, and document answers directly into the active OMP session via `sendMessage(..., { triggerTurn: true, deliverAs: 'followUp' })`.

## Tool Mapping

See [skills/route/references/omp-tools.md](../skills/route/references/omp-tools.md).
