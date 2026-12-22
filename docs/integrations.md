# Integrations: Artideck inside another agent app

An app that runs coding agents can show Artideck's artifacts beside its own conversations and send
your feedback back into them. There are two parts, and each works without the other:

| Part | What it gives | What you do |
| --- | --- | --- |
| [Panel](#the-panel) | An artifact opens inside the app | Add an MCP server to the app |
| [Plugin](#write-a-plugin) | Feedback continues the conversation that made the artifact, and the app learns what waits for you | Write a folder with a manifest and a command |

Both need Artideck 2.3.6 or later. [Artideck for LobeHub](https://github.com/ryugi-dev/artideck-lobehub)
is a complete plugin to read or copy.

To make Artideck's skills load in a new coding agent instead, see
[porting-to-a-new-harness.md](porting-to-a-new-harness.md).

## The panel

The local server speaks MCP over Streamable HTTP at `http://127.0.0.1:27319/mcp`, without a sign-in.
`adeck` starts the server and prints its address; the port is the first free one of 27319–27321.

Add it to an app that shows [MCP Apps](https://modelcontextprotocol.io/extensions/apps/overview) and
runs on the same computer. Many apps take this format:

```json
{
  "mcpServers": {
    "artideck": {
      "type": "http",
      "url": "http://127.0.0.1:27319/mcp"
    }
  }
}
```

- **VS Code with Copilot** reads it from `~/.copilot/mcp-config.json`. Add `"tools": ["*"]` to the entry.
- **An app with a settings form** needs the transport (Streamable HTTP) and the URL.
- **LobeHub** is set up by [its plugin](https://github.com/ryugi-dev/artideck-lobehub#install).

The panel has been tried in the LobeHub desktop app. Other apps that show MCP Apps have not been
tried yet; [tell us](https://github.com/Innei/artideck/issues) how one goes.

| Tool | Called by | Arguments, all optional |
| --- | --- | --- |
| `open_artifact` | The model | `artifact` (`document/plan`), `project` (absolute path), `query` (words of a title), `conversation` (its artifacts are marked in the list). Without `artifact` it lists the recent ones |
| `artifact_view` | The panel itself | `artifact` and `project`, or `link` |

This is all the server does. Agents read and write artifacts with `adeck`, so a terminal agent such
as Claude Code gains nothing from it.

**When it does not connect:** a web app such as claude.ai cannot reach your computer. A `403` means
the request carried an `Origin` header: web pages are refused, so the app has to call the server from
its own process, not from a page. The app must also let the panel frame `http://*.localhost:27319`,
which the panel declares in `frameDomains`.

## Write a plugin

A plugin is a folder with an `integration.json` and a command. The manifest names the environment
variables your app sets for the agents it runs. When `adeck start` or `adeck check` runs with them,
Artideck records which conversation the artifact belongs to, and from then on runs your command when
something happens to it.

### The manifest

```json
{
  "manifest": 1,
  "name": "acme",
  "label": "Acme",
  "version": "0.1.0",
  "command": ["node", "main.mjs"],
  "panel": true,
  "conversation": {
    "id": "ACME_CHAT_ID",
    "turn": "ACME_TURN_ID",
    "context": { "workspace": "ACME_WORKSPACE_ID" },
    "envPrefix": "ACME_"
  }
}
```

| Field | Required | Meaning |
| --- | --- | --- |
| `manifest` | Yes | Always `1` |
| `name` | Yes | Lowercase letters, digits and hyphens, starting with a letter, at most 40 characters |
| `label` | No | The name people see. Defaults to `name` |
| `version` | No | Shown by `adeck integration list` |
| `command` | Yes | Program and arguments, run in the plugin's folder without a shell |
| `panel` | No | `true` adds `_meta["<name>/ui"]` to `open_artifact`: the link prefixes your app can open in the panel |
| `conversation.id` | With `conversation` | Variable that holds the conversation's id. A run without it is not yours |
| `conversation.turn` | No | Variable that holds the current turn's id. Without it there is no `checked` event |
| `conversation.context` | No | Up to 16 more variables to hand back to you, by a key you choose |
| `conversation.envPrefix` | No | Prefix your variables share: capital letters and underscores, ending in `_`. The server drops variables with it from its own environment, so one conversation never leaks into another |

### The events

The event's name is the last argument. The data is one JSON object on stdin. Every event has
`artifact` (`document/plan`), `project` (absolute path), `conversation` and `context`.

| Event | When | Also on stdin |
| --- | --- | --- |
| `feedback` | A person commented or submitted answers | `prompt`, `title`, `comments` |
| `waiting` | The agent stopped and questions, choices or verify claims wait for the person | `title`, `count` |
| `settled` | Nothing waits any more, or the artifact moved to another conversation | `state` |
| `checked` | The agent ran `adeck check`; once per turn and title | `url`, `title`, `type`, `paths`, `turn` |

- **`feedback`**: send `prompt` to the conversation as a message. It tells the agent which artifact to
  read and how. `comments` is a list of `{id, at, text, name, quote}` for showing the feedback in your
  own way; `name` and `quote` can be missing. An answer that is picked but not submitted sends nothing.
- **`waiting`**: print a JSON value, such as the id of a card you made. Artideck keeps it and hands it
  back as `state` in `settled`. Print nothing when you showed nothing; then `settled` does not come.
- **`checked`** runs inside the agent's own turn, with that turn's environment and credentials. It has
  10 seconds, and its output and exit code are ignored.

The other events come from the local server, with your login shell's `PATH` and none of the
conversation's variables. Take what you need from `context`.

| Exit code | Meaning |
| --- | --- |
| `0` | Done |
| `75` | Busy. `feedback` is tried again every 15 seconds for up to 30 minutes |
| Anything else | Failed. For `feedback`, the last line of stderr is shown on the artifact as the reason |

A command has 90 seconds. Feedback that failed is sent again with the next comment or submit.

When your app runs Claude Code, Codex, Antigravity, Pi or OMP, Artideck waits for that agent's turn to
end before it sends `feedback`, because the agent hears comments itself while it works. It cannot see
the turns of an agent of your own: queue the message in your app, or exit with `75`.

### An example

The command that goes with the manifest above. It talks to an app with an HTTP API on port 4000.

```js
// main.mjs
const BUSY = 75;
const event = process.argv.at(-1);

let input = '';
for await (const chunk of process.stdin.setEncoding('utf8')) input += chunk;
const data = JSON.parse(input);
const chat = `/chats/${encodeURIComponent(data.conversation)}`;

async function acme(method, path, body) {
  const res = await fetch(`http://127.0.0.1:4000${path}`, {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (res.ok) return res.json();
  throw Object.assign(new Error(`Acme answered ${res.status}`), { busy: res.status === 409 });
}

const events = {
  feedback: () => acme('POST', `${chat}/messages`, { text: data.prompt }),
  waiting: async () => {
    const { id } = await acme('POST', `${chat}/cards`, { title: data.title, count: data.count });
    console.log(JSON.stringify({ card: id }));
  },
  settled: () => acme('DELETE', `${chat}/cards/${data.state.card}`),
  checked: () => acme('POST', `${chat}/links`, { url: data.url, title: data.title }),
};

try {
  await events[event]?.();
} catch (error) {
  console.error(error.message);
  process.exitCode = error.busy ? BUSY : 1;
}
```

Ignore events you do not know, as this one does: later versions may add some.

### Install and try it

```bash
adeck integration add ./acme
adeck integration list
adeck integration remove acme
```

- `add` copies the folder, so run it again after each change. It leaves out `node_modules` and `.git`:
  use no dependencies, or bundle them.
- The copy is replaced on every `add`. Keep nothing in it that has to last.
- The command runs as you, with your permissions. Install only a plugin you trust.

Try the command alone first:

```bash
echo '{"conversation":"c1","context":{},"prompt":"hi"}' | node acme/main.mjs feedback
```

Then set your app's variables by hand, check an artifact and comment on it in the browser:

```bash
ACME_CHAT_ID=c1 ACME_TURN_ID=t1 adeck check --artifact document/plan
```

The agent in the conversation needs `adeck` and Artideck's skills. `npx artideck install` puts the
skills in `~/.agents/skills`.
