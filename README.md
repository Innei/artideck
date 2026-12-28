<p align="center">
  <img src="assets/logo/artideck-wordmark-light.svg#gh-light-mode-only" width="240" alt="Artideck">
  <img src="assets/logo/artideck-wordmark-dark.svg#gh-dark-mode-only" width="240" alt="Artideck">
</p>

<h1 align="center">Artideck — Artifacts for Coding Agents. You Pick, They Build.</h1>

<p align="center"><i>Formerly Ryugi (流儀)</i></p>

<p align="center"><b>English</b> · <a href="README.zh-CN.md">简体中文</a></p>

https://github.com/user-attachments/assets/9647c8c1-faf3-4c53-b816-9d1ed88f68d9

Ask a coding agent for a UI or a design decision and you get three paragraphs describing three layouts. You read them, guess what they would look like, and type back "the second one, but move the replay button".

With Artideck, the agent draws them instead. Options, design docs, diagrams, interactive benches, tables, reports and verification pages open live in your browser from plain files inside your project. You pick a direction, pin a comment on an artifact or on your running `localhost` app, and the agent builds from that. Free locally with any agent — no account required.

Tell your coding agent to install it (it will ask which mode you want before running anything):

```text
Install Artideck from https://github.com/Innei/artideck. Follow "Installing with an AI agent" in its README, and ask me which install I want before you run anything.
```

Or run the CLI installer directly:

```bash
npx artideck install
```

<p align="center"><sub>Works with <a href="https://artideck.dev/for/claude-code">Claude Code</a> · <a href="https://artideck.dev/for/codex">Codex</a> · <a href="https://artideck.dev/for/cursor">Cursor</a> · <a href="https://artideck.dev/for/gemini-cli">Gemini CLI</a> · <a href="https://artideck.dev/for/opencode">OpenCode</a> · <a href="https://artideck.dev/for/copilot-cli">Copilot CLI</a> · Pi · OMP · <a href="https://artideck.dev/for/antigravity">Antigravity</a> · Kimi Code · Qwen Code · Devin · Droid · Hermes · Muse · DeepSeek Harness · ZCode</sub></p>

<p align="center">
  <a href="docs/install.md">Harnesses</a> · <a href="docs/artifacts-cli.md">CLI</a> · <a href="docs/workflow.md">Full workflow</a> · <a href="docs/integrations.md">Integrations</a> · <a href="https://artideck.dev/vs/claude-artifacts">vs Claude Artifacts</a> · <a href="https://artideck.dev">Artideck Cloud</a> · <a href="https://discord.gg/gfurvXWtx">Discord</a>
</p>

## The loop: Pick, Comment, Verify

Artideck turns back-and-forth text prompts into a visual review loop backed by plain project files.

### 1. Pick a direction — [Artboard](https://artideck.dev/formats/artboard)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/artboard-dark.webp">
  <img src="docs/images/artboard-light.webp" alt="Artideck artboard comparing three Webhook Deliveries retry UX layouts side by side — A inline row menu, B slide-over retry drawer marked Recommended with a sticky note explaining why, and C dead-letter tab — with the round Submit bar below">
</picture>

When there is more than one way a screen or flow could look, the agent draws every option side by side and marks its recommendation with a sticky note. You choose per group, drop pinned comments anywhere on a card, and click **Submit** to send the round back.

### 2. Settle tradeoffs inline — [Document](https://artideck.dev/formats/document)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/document-dark.webp">
  <img src="docs/images/document-light.webp" alt="Artideck design document for Webhook Delivery Retries showing an inline answered decision pill with an agent note, live links to the chosen artboard and whiteboard, and a highlighted sentence with a margin comment thread">
</picture>

For architecture, specs and tradeoffs, the agent writes open questions inline and links straight to the boards and diagrams it drew. Answer a question in place, start a margin thread on any sentence, or edit prose directly — your edits and the agent's merge live.

### 3. Verify what was built — [Verify](https://artideck.dev/formats/verify)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/verify-dark.webp">
  <img src="docs/images/verify-light.webp" alt="Artideck verify group placing the approved q1-b slide-over retry drawer beside the real built localhost:5199 screen, with Awaiting review, Pass and Reject controls">
</picture>

When the code is written, the built screen sits beside the design you approved. Pass it, or reject it with a note on what missed. What a screenshot cannot prove — test suites, curl responses, benchmark numbers, and anything still unverified — goes in a **Verify report**, with raw outputs one click away and pass, reject or waive controls per claim.

### How your feedback reaches the agent

Picks, comments, edits and verdicts are saved with the artifact so the agent reads the exact element, choice and quote you pointed at.

- **Live, automatically**: **Claude Code**, **Codex** (after trusting Artideck's hooks in `/hooks`), **Antigravity**, **Pi**, **OMP**, and **DeepSeek Harness** receive your submissions and comments on their own, apply the change, reply under your thread, and update the page while you watch.
- **On request**: **Cursor**, **Gemini CLI**, **OpenCode**, **Copilot CLI**, and the other harnesses read your comments whenever you ask (for example, `"read my comments on the retry board"`).

## All nine formats

The agent picks whichever format answers fastest, or whichever one you ask for.

| Format | Best when | How you respond | Guide |
| --- | --- | --- | --- |
| **Artboard** | Comparing UI screens, states or user flows | Pick per group, pin comments, Submit | [Artboard](https://artideck.dev/formats/artboard) |
| **Document** | Architecture, specs, tradeoffs and reviews | Answer inline asks, margin threads, co-edit | [Document](https://artideck.dev/formats/document) |
| **Whiteboard** | Systems, flows and parts still taking shape | Draw, circle and comment right on the sketch | [Whiteboard](https://artideck.dev/formats/whiteboard) |
| **HTML** | Tuning one component, curve, type scale or motion | Drag live controls; values survive agent rewrites | [HTML](https://artideck.dev/formats/html) |
| **Slides** | Talks, design reviews and team share-outs | Click to edit blocks, present with speaker notes | [Slides](https://artideck.dev/formats/slides) |
| **Report** | Live metrics, benchmarks and repo analytics | Slice with sliders/toggles, comment on rows/points | [Report](https://artideck.dev/formats/report) |
| **Table** | Issue triage, eval runs and release checklists | Edit typed cells and selects; totals recompute live | [Table](https://artideck.dev/formats/table) |
| **Storyboard** | Product demos, launch films and walkthroughs | Review script, cut on multitrack timeline, export MP4 | [Storyboard](https://artideck.dev/formats/storyboard) |
| **Verify** | Proving built UI and command outputs before shipping | Pass, reject or waive built screens and claims | [Verify](https://artideck.dev/formats/verify) |

<details>
<summary>Preview the other six formats (Whiteboard, HTML, Slides, Report, Table, Storyboard)</summary>

<br>

#### [Whiteboard](https://artideck.dev/formats/whiteboard) — Sketch architectures and flows together

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/whiteboard-dark.webp">
  <img src="docs/images/whiteboard-light.webp" alt="Artideck whiteboard showing the Webhook Delivery Pipeline flow with an exponential retry loop, a user question box asking Rate limit per tenant?, and Claude's reply beside it">
</picture>

#### [HTML](https://artideck.dev/formats/html) — One-page benches whose slider values persist across rewrites

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/html-dark.webp">
  <img src="docs/images/html-light.webp" alt="Artideck HTML bench for Retry Backoff and Jitter with interactive sliders for base delay, multiplier, max attempts and jitter band updating a log-scale delay chart live">
</picture>

#### [Slides](https://artideck.dev/formats/slides) — Full-screen decks and presenter mode in light or dark

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/slides-dark.webp">
  <img src="docs/images/slides-light.webp" alt="Artideck six-slide deck for Q4 Webhook Reliability Review showing slide 2 on stage, filmstrip thumbnails below, and Present and Presenter mode controls">
</picture>

#### [Report](https://artideck.dev/formats/report) — Script-backed dashboards refreshed on your machine

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/report-dark.webp">
  <img src="docs/images/report-light.webp" alt="Artideck live report for Webhook delivery reliability with four KPI cards, a 14-day Window slider, and a line chart tracking auto-recovered retries vs dead-lettered events">
</picture>

#### [Table](https://artideck.dev/formats/table) — Typed records (`columns.json` + `rows.jsonl`) with live rollups

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/table-dark.webp">
  <img src="docs/images/table-light.webp" alt="Artideck typed table for Webhook Triage Sprint 14 showing eight incidents with Category, Impact and Your call select pills and a live Sum 7,872 footer">
</picture>

#### [Storyboard](https://artideck.dev/formats/storyboard) — Multitrack product video editor & MP4 exporter

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/storyboard-dark.webp">
  <img src="docs/images/storyboard-light.webp" alt="Artideck storyboard editor showing the ten-shot intro video with shot list on the left, live video monitor with captions, and multitrack picture, voice, music and SFX timeline below">
</picture>

</details>

## Annotate your running app (Browser Extension)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/extension-dark.webp">
  <img src="docs/images/extension-light.webp" alt="Artideck browser extension running on a live localhost Webhook Deliveries app, highlighting the 502 Bad Gateway badge and opening a Comment composer attached to RetryDrawer.tsx:18">
</picture>

Artifacts are not only for pre-build mockups. Install the browser extension to comment directly on your running `localhost` dev server:

```bash
adeck extension install
```

Click any element, drag a region, or sketch on the live page. Artideck captures the selector, element crop, recent console errors, and the exact React source line (`RetryDrawer.tsx:18`), then delivers the thread straight back to the coding agent working on that project. Run `adeck preview open --url http://localhost:5173` when starting a dev server so the extension attaches automatically without picking an agent.

## Local library, Artideck Cloud & iOS

**Artideck is free locally with any coding agent — no account required.** Every artifact is stored as plain files on your machine and served by one local hub:

```bash
npx artideck
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/library-dark.webp">
  <img src="docs/images/library-light.webp" alt="Artideck v2.3 local library listing all eight Webhook Retries artifacts across Artboard, Document, Whiteboard, HTML, Slides, Report, Table and Verify report with Local only status">
</picture>

One local server lists every artifact across every project on your machine, with type filters, thumbnails and `⌘K` search. Links survive restarts and need no running agent session.

### Optional Artideck Cloud & native iOS app

When you want persistent share links (`adeck publish`), team review, or live mobile sync away from your desk, connect [Artideck Cloud](https://artideck.dev) and open the native iOS app (source in [`ios/`](ios/)):

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/cloud-ios-dark.webp">
  <img src="docs/images/cloud-ios-light.webp" alt="Live relay from a local Artideck artboard on MacBook Pro to the native Artideck iOS app showing Live · MacBook Pro, the recommended retry drawer option, and native Choose this controls">
</picture>

While your local hub is running, your phone follows live updates over the relay (`Live · MacBook Pro`), lets you pick options or pin comments from iOS, and sends answers straight back to your desktop agent.

## Artifacts only, or the full workflow

The installer asks which mode you want:

- **Artifacts only** (`--mode artifacts`): all nine formats, the browser extension, and the comment loop. How your agent plans and writes code stays unchanged. Ask `"Show me three directions for a retry drawer"` and an artboard opens.
- **Full workflow** (`--mode full`): the artifacts plus workflow skills that take tasks from idea to verified change (`brainstorming`, `design-system`, `interface-craft`, `executing-specs`, `verifying`, `using-git-worktrees`).

```mermaid
flowchart LR
  I[Idea] --> B[Brainstorm] --> A[Artifacts] --> S[Spec] --> T[Build] --> V[Verify] --> L[Land]
```

In the full workflow, the agent decides how much process a task needs: boards you pick get built directly, specs are written only when needed, tests and judgment calls survive context compaction, and every change is verified before landing. Read [docs/workflow.md](docs/workflow.md) for the full skill breakdown.

Switch modes any time:

```bash
adeck install --mode full --harness claude-code,codex   # or --mode artifacts
```

## Install, harnesses & integrations

The recommended setup is pasting the prompt at the top of this README into your coding agent (see [Installing with an AI agent](#installing-with-an-ai-agent) below). If you prefer running the CLI yourself, it requires **Node.js 20.12 or newer**:

```bash
npx artideck install                        # interactive wizard
npx artideck install --mode artifacts --harness none   # persistent `adeck` CLI only
adeck                                       # open the local library
adeck /path/to/project                      # open artifacts for one project
```

The installer keeps its runtime outside the npx cache and links `~/.local/bin/adeck` (a command shim on Windows). `npm install -g artideck` also works. Run `adeck update` to upgrade the CLI and installed plugins, `adeck doctor` to check your setup, and `adeck uninstall` to remove plugins while keeping your artifacts. See [docs/artifacts-cli.md](docs/artifacts-cli.md) for every command.

### Claude Code settings

Claude Code has hosted Artifacts of its own ([Artideck vs Claude Artifacts](https://artideck.dev/vs/claude-artifacts), [Artideck for Claude Code](https://artideck.dev/for/claude-code)). To keep artifacts as local project files instead, add this key to `~/.claude/settings.json` while keeping your other settings intact:

```json
{
  "disableArtifact": true
}
```

### Other harnesses

`npx artideck install` configures **Claude Code**, **Codex**, **Cursor**, **Gemini CLI**, **OpenCode**, **Pi**, **OMP**, **Copilot CLI**, **Antigravity**, and shared `~/.agents/skills`. Manual plugin installs for **Devin CLI**, **Factory Droid**, **Kimi Code**, **Qwen Code**, **Hermes Agent**, **Muse**, **DeepSeek Harness**, and **ZCode** — along with per-harness updates and caveats — live in [docs/install.md](docs/install.md).

### Inside other agent apps

Any desktop app that runs coding agents can embed Artideck as a side panel over MCP (`http://127.0.0.1:27319/mcp` via Streamable HTTP, exposing `open_artifact` for [MCP Apps](https://modelcontextprotocol.io/extensions/apps/overview)) and receive `feedback` / `waiting` / `settled` / `checked` events through a lightweight plugin (`adeck integration add`). See [Artideck for LobeHub](https://github.com/ryugi-dev/artideck-lobehub) for a working integration and [docs/integrations.md](docs/integrations.md) for the full manifest and event protocol.

### Installing with an AI agent

This section is for the agent doing the install.

1. **Ask which install they want and wait for the answer.** Don't choose for them and don't assume the full workflow.
   - **Artifacts only** (`--mode artifacts`): the nine formats, browser extension, and comment loop; agent planning stays unchanged.
   - **Full workflow** (`--mode full`): artifacts plus brainstorm, spec, build, verify and worktree skills.
   If they are unsure, suggest **Artifacts only**; switching later is one command.
2. **Pick the harness**: the one you are running in unless they name others. Installer targets: `claude-code`, `codex`, `cursor`, `gemini`, `opencode`, `pi`, `omp`, `copilot`, `agy` (comma-separated), or `none` for the CLI only.
3. **Check Node.js 20.12+** with `node --version`.
4. **Run the installer non-interactively** with explicit flags and `--yes`:
   ```bash
   npx artideck install --mode artifacts --harness claude-code --yes
   ```
5. **Verify** with `adeck doctor` and pass along any PATH instruction printed by the installer.
6. **Tell them what is left**: restart the harness session. In Codex, trust Artideck's hooks in `/hooks`. In Claude Code, offer to add `"disableArtifact": true` to `~/.claude/settings.json` ([why](#claude-code-settings)) only if they agree.

Devin, Droid, Kimi Code, Qwen Code, Hermes Agent, Muse, DeepSeek Harness and ZCode are not `npx artideck install` targets — their plugin commands in [docs/install.md](docs/install.md) install the full workflow with no Artifacts-only option; tell the user before running one.

### Telemetry & update checks

To count installs, the installer and the first `adeck` start each send one anonymous ping to Artideck Cloud: a random install id, the version, and the harness picked — nothing about you, your projects, or your artifacts. Set `ARTIDECK_TELEMETRY=0` or `DO_NOT_TRACK=1` to disable it. When you sign in to Artideck Cloud, that install id is tied to your account whether or not pings are enabled. Separately, the local hub checks npm for a newer version at most once a day; set `RYUGI_NO_UPDATE_CHECK=1` to disable update checks.

## Credits

Fork of [Superpowers](https://github.com/obra/superpowers) v7.0.0 by Jesse Vincent and [Prime Radiant](https://primeradiant.com) ([UPSTREAM.md](UPSTREAM.md)). [Issues](https://github.com/Innei/artideck/issues) and PRs are welcome; [AGENTS.md](AGENTS.md) covers contributor rules. Questions, setup help and early builds live in [Discord](https://discord.gg/gfurvXWtx).

## License

Skills, harness integrations and docs: [MIT License](LICENSE).

The artifacts application, published to npm as [`artideck`](https://www.npmjs.com/package/artideck), is proprietary (npm `license`: `UNLICENSED`) and not part of this repository. Releases up to 1.51.2 were published under AGPL-3.0-only.
