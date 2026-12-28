import { spawn } from 'node:child_process';

// adeck-hook waits up to 16.5s for the hub at a turn end; past this the check is skipped.
const CHECK_WAIT_MS = 20_000;

// `adeck-hook check`: the hub's checks of the documents this session wrote (hook/src/turn.rs). DSH's
// sessions reach the hub as pi sessions (the comment watch says hello as pi), so it asks as pi.
export function checkDocuments(bin, kind, session, workspace, extra = {}) {
  if (!bin || !session || !workspace) return Promise.resolve(null);
  return new Promise((resolve) => {
    let out = '';
    let child;
    try {
      child = spawn(bin, ['check', kind, 'pi', workspace], {
        stdio: ['pipe', 'pipe', 'ignore'],
        windowsHide: true,
      });
    } catch {
      return resolve(null);
    }
    const timer = setTimeout(() => {
      child.kill();
      resolve(null);
    }, CHECK_WAIT_MS);
    child.stdout.on('data', (chunk) => (out += chunk));
    child.on('error', () => {
      clearTimeout(timer);
      resolve(null);
    });
    child.on('close', () => {
      clearTimeout(timer);
      try {
        resolve(out.trim() ? JSON.parse(out) : null);
      } catch {
        resolve(null);
      }
    });
    child.stdin.on('error', () => {});
    child.stdin.end(JSON.stringify({ session_id: session, cwd: workspace, ...extra }));
  });
}
