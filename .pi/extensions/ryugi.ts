import { spawn, spawnSync } from 'node:child_process';
import { existsSync, readFileSync, statSync } from 'node:fs';
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';

import type { ExtensionAPI, ExtensionContext } from '@earendil-works/pi-coding-agent';

// `process.execPath` is only a JavaScript runtime under node/bun. omp.exe embeds bun and reports itself,
// so spawning it with a script path starts a whole new omp session that loads this extension again.
function nodeBin(): string {
  return /(?:^|[\\/])(?:node|bun)(?:\.exe)?$/i.test(process.execPath) ? process.execPath : 'node';
}

const EXTREMELY_IMPORTANT_MARKER = '<EXTREMELY_IMPORTANT>';
const BOOTSTRAP_MARKER = 'adeck:route bootstrap for pi';
const BOOTSTRAP_CUSTOM_TYPE = 'adeck-bootstrap';

const extensionDir = dirname(fileURLToPath(import.meta.url));
const packageRoot = resolve(extensionDir, '../..');
const skillsDir = resolve(packageRoot, 'skills');
// A plugin that adeck installs carries no skills; they live in ~/.agents/skills.
function bootstrapSkillPath(): string {
  const own = resolve(skillsDir, 'route', 'SKILL.md');
  const shared = join(homedir(), '.agents', 'skills', 'route', 'SKILL.md');
  return existsSync(own) || !existsSync(shared) ? own : shared;
}

let cachedBootstrap: string | null | undefined;

export default function ryugiPiExtension(pi: ExtensionAPI) {
  let channel: { close: () => void } | undefined;

  const stopCommentWatch = () => {
    channel?.close();
    channel = undefined;
  };

  pi.on('session_start', async (_event, ctx) => {
    stopCommentWatch();
    channel = watchComments(pi, ctx, ctx.cwd, ctx.sessionManager.getSessionId());
  });

  pi.on('session_shutdown', async () => {
    stopCommentWatch();
  });

  pi.on('tool_call', async (event, ctx) => reportToolEvent('PreToolUse', ctx, event));
  pi.on('tool_result', async (event, ctx) => {
    reportToolEvent('PostToolUse', ctx, event);
    // A codemode script's own calls report to the script, not the model; its outer call is checked.
    if (event.parentToolCallId) return;
    const answer = await checkDocuments('after-tool', ctx, {});
    const text = answer?.block ?? answer?.context;
    if (text) return { content: [...event.content, { type: 'text', text }] };
  });

  // Claude Code's Stop hook: a turn that leaves document errors goes on once with them. The turn that
  // continuation starts ends with stop_hook_active, and the hub does not ask a second time.
  let continued = false;
  pi.on('agent_end', async (_event, ctx) => {
    const stopHookActive = continued;
    continued = false;
    const answer = await checkDocuments('turn-end', ctx, { stop_hook_active: stopHookActive });
    if (answer?.message) ctx.ui?.notify?.(answer.message, 'info');
    if (!answer?.block || stopHookActive) return;
    continued = true;
    pi.sendMessage(
      { customType: CHECK_CUSTOM_TYPE, content: answer.block, display: true },
      { triggerTurn: true, deliverAs: 'followUp' },
    );
  });

  // Claude Code's SessionStart semantics: the bootstrap is persisted once, right after the first user
  // message, and replayed unchanged by every later request, so the prompt-cache prefix never moves.
  // Whether it is still in model context is read from the session itself, so a resumed session does
  // not get a second copy, and compaction and `/new`/`/resume`/`/fork` (which leave a context without
  // it) get a fresh one with the next prompt.
  pi.on('before_agent_start', async (_event, ctx) => {
    const changes = changesByOthers(
      ctx.cwd,
      process.env.PI_SESSION_ID || ctx.sessionManager.getSessionId?.(),
    );
    const injected = ctx.sessionManager
      .buildContextEntries()
      .some((entry) => entry.type === 'custom_message' && messageContainsBootstrap(entry));
    const bootstrap = injected ? null : getBootstrapContent();
    if (bootstrap) {
      const content = changes ? `${bootstrap}\n\n${changes}` : bootstrap;
      return { message: { customType: BOOTSTRAP_CUSTOM_TYPE, content, display: false } };
    }
    if (changes) return { message: { customType: CHANGES_CUSTOM_TYPE, content: changes, display: false } };
  });
}

const HOOK_WAIT_MS = 60_000;

function reportToolEvent(
  name: 'PreToolUse' | 'PostToolUse',
  ctx: ExtensionContext,
  event: { toolName?: unknown; input?: unknown },
) {
  const bin = hookBin();
  const session = process.env.PI_SESSION_ID || ctx.sessionManager.getSessionId?.();
  if (!bin || !session || !ctx.cwd) return;
  const input: Record<string, unknown> = { session_id: session, hook_event_name: name, cwd: ctx.cwd };
  if (typeof event?.toolName === 'string') input.tool_name = event.toolName;
  if (event?.input && typeof event.input === 'object') input.tool_input = event.input;
  try {
    const child = spawn(bin, ['event', 'pi', ctx.cwd], { stdio: ['pipe', 'ignore', 'ignore'], windowsHide: true });
    child.on('error', () => {});
    child.stdin?.on('error', () => {});
    child.stdin?.end(JSON.stringify(input));
  } catch {}
}

const CHECK_CUSTOM_TYPE = 'adeck-check';
// adeck-hook waits up to 16.5s for the hub at a turn end; past this the check is skipped.
const CHECK_WAIT_MS = 20_000;

interface CheckAnswer {
  block?: string;
  context?: string;
  message?: string;
}

// `adeck-hook check`: the hub's checks of the documents this session wrote (see hook/src/turn.rs).
// Spawned, not run with spawnSync, so a slow hub never freezes Pi's UI.
function checkDocuments(
  kind: 'after-tool' | 'turn-end',
  ctx: ExtensionContext,
  extra: Record<string, unknown>,
): Promise<CheckAnswer | null> {
  const bin = hookBin();
  const session = process.env.PI_SESSION_ID || ctx.sessionManager?.getSessionId?.();
  if (!bin || !session || !ctx.cwd) return Promise.resolve(null);
  return new Promise((resolve) => {
    let out = '';
    let child: ReturnType<typeof spawn>;
    try {
      child = spawn(bin, ['check', kind, 'pi', ctx.cwd], { stdio: ['pipe', 'pipe', 'ignore'], windowsHide: true });
    } catch {
      return resolve(null);
    }
    const timer = setTimeout(() => {
      child.kill();
      resolve(null);
    }, CHECK_WAIT_MS);
    child.stdout?.on('data', (chunk) => (out += chunk));
    child.on('error', () => {
      clearTimeout(timer);
      resolve(null);
    });
    child.on('close', () => {
      clearTimeout(timer);
      try {
        resolve(out.trim() ? (JSON.parse(out) as CheckAnswer) : null);
      } catch {
        resolve(null);
      }
    });
    child.stdin?.on('error', () => {});
    child.stdin?.end(JSON.stringify({ session_id: session, cwd: ctx.cwd, ...extra }));
  });
}

const CHANGES_CUSTOM_TYPE = 'adeck-changes';
const CHANGES_WAIT_MS = 8_000;

function changesByOthers(cwd: string | undefined, session: string | undefined): string {
  const bin = hookBin();
  if (!bin || !cwd || !session) return '';
  try {
    const run = spawnSync(bin, ['context'], {
      input: JSON.stringify({ hook_event_name: 'UserPromptSubmit', session_id: session, cwd }),
      env: { ...process.env, RYUGI_HOOK_HOST: 'pi' },
      encoding: 'utf8',
      timeout: CHANGES_WAIT_MS,
      windowsHide: true,
    });
    return run.status === 0 ? run.stdout.trim() : '';
  } catch {
    return '';
  }
}


function executable(file: string): boolean {
  try {
    const stat = statSync(file);
    if (!stat.isFile()) return false;
    return process.platform === 'win32' ? true : (stat.mode & 0o111) !== 0;
  } catch {
    return false;
  }
}

function resolveHookCandidate(basePath: string): string | null {
  if (executable(basePath)) return basePath;
  if (process.platform === 'win32' && !basePath.endsWith('.exe')) {
    const exe = `${basePath}.exe`;
    if (executable(exe)) return exe;
  }
  return null;
}

function userData(): string {
  const bundle = join(skillsDir, 'artifacts', 'app', 'output-bootstrap.cjs');
  return createRequire(import.meta.url)(bundle).userDirsOf(homedir()).data;
}

function hookBin(): string | null {
  const override = process.env.RYUGI_HOOK_BIN;
  if (override) return resolveHookCandidate(override);
  const local = resolveHookCandidate(join(packageRoot, 'hook', 'target', 'release', 'adeck-hook'));
  if (local) return local;
  let version: string | undefined;
  try {
    version = JSON.parse(readFileSync(join(packageRoot, 'package.json'), 'utf8')).version;
  } catch {
    return null;
  }
  return resolveHookCandidate(join(userData(), 'hook', String(version), 'adeck-hook'));
}

function requestHookInstall() {
  try {
    spawn(nodeBin(), [join(skillsDir, 'artifacts', 'app', 'ryugi.cjs'), 'hook-install'], {
      detached: true,
      stdio: 'ignore',
      windowsHide: true,
    }).unref();
  } catch {}
}

function watchComments(pi: ExtensionAPI, ctx: ExtensionContext, cwd: string, session: string) {
  // A throw escaping a child-process callback is an uncaughtException, which exits Pi. Report each
  // distinct failure once instead, because the same one usually repeats on every event.
  let reported: string | undefined;
  const report = (error: unknown) => {
    const message = `Ryugi comment watch: ${error instanceof Error ? error.message : String(error)}`;
    if (message === reported) return;
    reported = message;
    try {
      ctx.ui.notify(message, 'warning');
    } catch {
      console.error(message);
    }
  };
  let closed = false;
  let child: ReturnType<typeof spawn> | undefined;
  let timer: ReturnType<typeof setTimeout> | undefined;
  const start = (bin: string) => {
    const watcher = spawn(bin, ['watch', 'pi', cwd, session], {
      env: { ...process.env, RYUGI_PLUGIN_ROOT: packageRoot },
      stdio: ['pipe', 'pipe', 'ignore'],
      windowsHide: true,
    });
    child = watcher;
    watcher.on('error', report);
    watcher.stdin?.on('error', () => {});
    createInterface({ input: watcher.stdout! }).on('line', (line) => {
      let event: { id: unknown; type: string; content: string };
      try {
        event = JSON.parse(line);
      } catch {
        return;
      }
      try {
        // Typed as void, but a host may hand back a promise; its rejection must not escape either.
        Promise.resolve(
          pi.sendMessage(
            { customType: event.type, content: event.content, display: true },
            { triggerTurn: true, deliverAs: 'followUp' },
          ),
        ).then(() => watcher.stdin?.write(`${JSON.stringify({ delivered: event.id })}\n`), report);
      } catch (error) {
        report(error);
      }
    });
  };
  // Pi starts the watch once per session, so a first-run download is waited out rather than skipped.
  const deadline = Date.now() + HOOK_WAIT_MS;
  const attempt = (first: boolean) => {
    if (closed) return;
    const bin = hookBin();
    if (bin) return start(bin);
    if (first) requestHookInstall();
    if (Date.now() < deadline) timer = setTimeout(() => attempt(false), 1000);
  };
  attempt(true);
  return {
    close() {
      closed = true;
      if (timer) clearTimeout(timer);
      child?.kill();
    },
  };
}

function getBootstrapContent(): string | null {
  if (cachedBootstrap !== undefined) return cachedBootstrap;

  try {
    const skillContent = readFileSync(bootstrapSkillPath(), 'utf8');
    const body = stripFrontmatter(skillContent);
    cachedBootstrap = `${EXTREMELY_IMPORTANT_MARKER}
${BOOTSTRAP_MARKER}

You have Artideck.

The route skill (\`adeck:route\`) content is included below and is already loaded for this Pi session. Follow it now. Do not try to load route again.

${body}

${piToolMapping()}
</EXTREMELY_IMPORTANT>`;
    return cachedBootstrap;
  } catch {
    cachedBootstrap = null;
    return null;
  }
}

function stripFrontmatter(content: string): string {
  const match = content.match(/^---\r?\n[\s\S]*?\r?\n---\r?\n([\s\S]*)$/);
  return (match ? match[1] : content).trim();
}

function piToolMapping(): string {
  return `## Pi tool mapping

Pi has native skills but does not expose Claude Code's \`Skill\` tool. When a Ryugi instruction says to invoke a skill, use Pi's native skill system instead: load the relevant \`SKILL.md\` with \`read\` when the skill applies, or let a human invoke \`/skill:name\` explicitly.

Pi's built-in coding tools are lowercase: \`read\`, \`write\`, \`edit\`, \`bash\`, plus optional \`grep\`, \`find\`, and \`ls\`. Use those for the corresponding actions: read a file, create or edit files, run shell commands, search file contents, find files by name, and list directories.

Pi does not ship a standard subagent tool. If a subagent tool such as \`subagent\` from \`pi-subagents\` is available, use it for Ryugi subagent workflows. If no subagent tool is available, do the work in this session or explain the missing capability instead of inventing \`Task\` calls.

Pi does not ship a standard task-list tool. If an installed todo/task tool is available, use it. Otherwise track work in plan files or a repo-local \`TODO.md\` when task tracking is needed. Treat older \`TodoWrite\` references as this task-tracking action.`;
}

function messageContainsBootstrap(message: unknown): boolean {
  if (!message || typeof message !== 'object' || !('content' in message)) return false;
  const { content } = message;
  if (typeof content === 'string') return content.includes(BOOTSTRAP_MARKER);
  return (
    Array.isArray(content) &&
    content.some(
      (part) =>
        part?.type === 'text' && typeof part.text === 'string' && part.text.includes(BOOTSTRAP_MARKER),
    )
  );
}
