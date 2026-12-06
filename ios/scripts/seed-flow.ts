import fs from 'node:fs';
import path from 'node:path';

const project = process.argv[2];
const id = process.argv[3] ?? 'ios-flow-e2e';
if (!project) {
  console.error('usage: bun ios/scripts/seed-flow.ts <project dir> [artboard id]');
  process.exit(1);
}
const dir = path.join(project, '.artideck/artifacts/artboard', id);

const screen = (title: string, color: string, body: string, bottom = 96) => `<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<style>
html,body{margin:0;height:100%}
body{display:flex;flex-direction:column;justify-content:space-between;box-sizing:border-box;padding:120px 32px ${bottom}px;background:${color};font:500 20px -apple-system,system-ui;color:#111}
h1{font-size:44px;margin:0}
.actions{display:flex;flex-direction:column;gap:14px}
button{font:600 20px -apple-system,system-ui;border:0;border-radius:16px;padding:20px;background:#111;color:#fff}
button.quiet{background:rgba(0,0,0,.08);color:#111}
</style></head><body><h1>${title}</h1>${body}</body></html>
`;

const files: Record<string, string> = {
  'pages/flow/cold.html': screen(
    'Paste a link',
    '#f4efe6',
    '<div class="actions"><button data-edge="open">Open link</button><button class="quiet" data-edge="private">Sign in</button></div>',
  ),
  'pages/flow/locked.html': screen('This link is private', '#f6e3d3', '<p>Tap anywhere to borrow the Safari sign-in.</p>'),
  'pages/flow/auth.html': screen('Signed in', '#e6eef4', '<p>Your account can read it now.</p>'),
  'pages/flow/doc.html': screen('Retry policy', '#ffffff', '<a href="source.html">View source</a><div class="actions"><button data-edge="comment">Comments</button></div>'),
  'pages/flow/comments.html': screen('Comments', '#eef4e6', '<div class="actions"><button data-edge="close">Close</button></div>', 44),
  'pages/flow/desktop.html': `<!doctype html>
<html><head><meta charset="utf-8"><style>html,body{margin:0;height:100%}body{display:grid;grid-template-columns:280px 1fr;background:#fafafa;font:500 28px -apple-system,system-ui}aside{background:#ececf0;padding:48px}main{padding:64px;font-size:64px;font-weight:700}</style></head>
<body><aside>Library</aside><main>Retry policy on the Mac</main></body></html>
`,
};

const phone = (x: number, y: number) => ({ x, y, w: 402, h: 874 });
const canvas = {
  version: 1,
  title: 'iOS flow e2e',
  activePage: 'flow',
  pages: [{ id: 'flow', name: 'Reader flow' }],
  boards: {
    cold: { file: 'pages/flow/cold.html', page: 'flow', title: 'Cold start', ...phone(0, 0) },
    locked: { file: 'pages/flow/locked.html', page: 'flow', title: 'Private link', ...phone(782, -1000) },
    auth: { file: 'pages/flow/auth.html', page: 'flow', title: 'Signed in', ...phone(1340, -1000) },
    doc: { file: 'pages/flow/doc.html', page: 'flow', title: 'Document', ...phone(2000, 0) },
    comments: { file: 'pages/flow/comments.html', page: 'flow', title: 'Comments', ...phone(2600, 0) },
    desktop: { file: 'pages/flow/desktop.html', page: 'flow', title: 'On the Mac', x: 2000, y: 1200, w: 1280, h: 800 },
  },
  notes: {
    access: { kind: 'condition', page: 'flow', x: 560, y: 400, text: 'Can this account read it?' },
  },
  edges: {
    open: { from: 'cold', to: 'access', label: 'Open link' },
    readable: { from: 'access', to: 'doc', label: 'Readable' },
    private: { from: 'access', to: 'locked', label: 'Private' },
    borrow: { from: 'locked', to: 'auth', label: 'Use Safari' },
    granted: { from: 'auth', to: 'doc', label: 'Continue' },
    comment: { from: 'doc', to: 'comments' },
    close: { from: 'comments', to: 'doc', label: 'Close' },
    handoff: { from: 'doc', to: 'desktop', label: 'Open on Mac' },
  },
};

fs.rmSync(dir, { recursive: true, force: true });
for (const [file, html] of Object.entries(files)) {
  fs.mkdirSync(path.dirname(path.join(dir, file)), { recursive: true });
  fs.writeFileSync(path.join(dir, file), html);
}
fs.writeFileSync(path.join(dir, 'canvas.json'), `${JSON.stringify(canvas, null, 2)}\n`);
console.log(dir);
