export const CLOUD_SHIPPED_PATHS = [
  'packages/artifacts',
  'packages/shared',
  'packages/document-engine',
  'packages/extension',
  'daemon',
  'web',
  'src',
];
export const CLOUD_HIDDEN_SCOPES = new Set([
  'admin',
  'analytics',
  'campaigns',
  'db',
  'design',
  'growth',
  'landing',
  'legal',
  'lifecycle',
  'lifecycle-mail',
  'mail',
  'maintenance',
  'monitor',
  'og',
  'seo',
  'waitlist',
  'worker',
]);

// Follows ryugi-cloud's layout: update it when a module moves there.
const INTERNAL_PATH =
  /^(?:src\/monitor\/|src\/modules\/(?:admin|analytics|maintenance|og|growth\/campaigns|identity\/waitlist|messaging\/lifecycle)\/|(?:web|packages\/[^/]+)\/(?:test|tests)\/)/;
const ADMIN_PATH = /^(?:admin|packages\/admin-ui|src\/modules\/admin)\//;
// The admin site is for the people who run Artideck Cloud. "A team admin" is a reader.
const ADMIN_WORDS =
  /\b(?:our|internal|ops) admin\b|\badmin (?:area|console|dashboard|overview|page|panel|section|site|tools?)\b|管理后台|运营后台|后台管理/i;

/** Whether part of a commit is about the internal admin site, next to what readers see. */
export const touchesAdmin = (files) => files.some((file) => ADMIN_PATH.test(file));

/** The words by which a note talks about the internal admin site, or null. */
export const adminWords = (text) => (ADMIN_WORDS.exec(text) ?? /\bOps\b/.exec(text))?.[0] ?? null;

function pathArea(file) {
  if (!CLOUD_SHIPPED_PATHS.some((p) => file.startsWith(`${p}/`))) return null;
  if (INTERNAL_PATH.test(file)) return null;
  if (file.startsWith('daemon/')) return 'Daemon';
  if (file.startsWith('web/') || file.startsWith('src/')) return 'Artideck Cloud';
  if (/^packages\/artifacts\/src\/core\/(?:cli|server)\/.*(?:cloud|publish|share|relay)/.test(file))
    return 'Artideck Cloud';
  if (file.startsWith('packages/artifacts/src/core/cli/')) return 'CLI';
  if (file.startsWith('packages/artifacts/src/core/server/')) return 'Daemon';
  return /^packages\/artifacts\/[^/]+$/.test(file) ? 'CLI' : 'Artifacts';
}

/** Whether a ryugi-cloud file ships to readers: not internal, not a test, not outside what is released. */
export const shipsToReaders = (file) => pathArea(file) !== null;

export function privateArea(parsed, files, scopeArea) {
  const counts = new Map();
  for (const f of files) {
    const area = pathArea(f);
    if (area) counts.set(area, (counts.get(area) ?? 0) + 1);
  }
  if (!counts.size) return null;
  if (parsed.scope !== 'artifacts' && scopeArea[parsed.scope]) return scopeArea[parsed.scope];
  return [...counts].sort((a, b) => b[1] - a[1])[0][0];
}
