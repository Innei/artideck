import fs from 'node:fs';
import path from 'node:path';

const project = process.argv[2];
const id = process.argv[3] ?? 'ios-e2e';
if (!project) {
  console.error('usage: bun ios/scripts/seed-artboard.ts <project dir> [artboard id]');
  process.exit(1);
}
const dir = path.join(project, '.artideck/artifacts/artboard', id);

const board = (title: string, color: string, extra = '') => `<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<style>html,body{margin:0;height:100%}body{display:grid;place-items:center;background:${color};font:600 64px -apple-system,system-ui;color:#111}</style>
${extra}</head><body><main>${title}</main></body></html>
`;

const tweaks = `<script type="application/json" data-ryugi-tweaks>{"version":1,"controls":{"accent":{"type":"color","label":"Accent","default":"#2f6feb","options":[{"value":"#2f6feb","label":"Blue"},{"value":"#e4572e","label":"Coral"}]},"size":{"type":"range","label":"Size","default":64,"min":32,"max":96,"step":8}}}</script>
<style>main{color:var(--tweak-accent);font-size:calc(var(--tweak-size) * 1px)}</style>`;

const files: Record<string, string> = {
  'pages/r1/layout-row.html': board('Row', '#f4efe6'),
  'pages/r1/layout-wall.html': board('Wall', '#e6eef4'),
  'pages/r1/color-warm.html': board('Warm', '#f6e3d3', tweaks),
  'pages/r1/color-cool.html': board('Cool', '#d9e6f2'),
  'pages/r1/cta-solid.html': board('Solid', '#ece6f4'),
  'pages/r1/cta-ghost.html': board('Ghost', '#eef4e6'),
  'pages/r1/design.html': board('Design', '#ffffff'),
  'pages/r1/actual.html': board('Actual', '#fafafa'),
  'pages/r1/empty-design.html': board('Empty', '#ffffff'),
  'pages/r1/empty-actual.html': board('Empty?', '#fafafa'),
};

const at = (x: number, y: number) => ({ x, y, w: 402, h: 874 });
const canvas = {
  version: 1,
  title: 'iOS e2e',
  activePage: 'r1',
  pages: [{ id: 'r1', name: 'Rounds' }],
  boards: {
    'layout-row': { file: 'pages/r1/layout-row.html', page: 'r1', title: 'Row', ...at(0, 3100) },
    'layout-wall': { file: 'pages/r1/layout-wall.html', page: 'r1', title: 'Wall', ...at(482, 3100) },
    'color-warm': { file: 'pages/r1/color-warm.html', page: 'r1', title: 'Warm', ...at(1100, 3100) },
    'color-cool': { file: 'pages/r1/color-cool.html', page: 'r1', title: 'Cool', ...at(1582, 3100) },
    'cta-solid': { file: 'pages/r1/cta-solid.html', page: 'r1', title: 'Solid', ...at(0, 1700) },
    'cta-ghost': { file: 'pages/r1/cta-ghost.html', page: 'r1', title: 'Ghost', ...at(482, 1700) },
    design: { file: 'pages/r1/design.html', page: 'r1', title: 'Design', ...at(0, 300) },
    actual: { file: 'pages/r1/actual.html', page: 'r1', title: 'Actual', ...at(482, 300) },
    'empty-design': { file: 'pages/r1/empty-design.html', page: 'r1', title: 'Empty design', ...at(1100, 300) },
    'empty-actual': { file: 'pages/r1/empty-actual.html', page: 'r1', title: 'Empty actual', ...at(1582, 300) },
  },
  groups: {
    layout: { title: 'Layout', boards: ['layout-row', 'layout-wall'], choose: true, recommend: 'layout-wall' },
    color: { title: 'Color', boards: ['color-warm', 'color-cool'], choose: true, recommend: 'color-warm' },
    cta: { title: 'Call to action', boards: ['cta-solid', 'cta-ghost'], choose: true, recommend: 'cta-solid' },
    'verify-home': {
      title: 'Home screen',
      boards: ['design', 'actual'],
      verify: true,
      from: 'iOS e2e seed',
      capturedAt: '2026-12-01T00:00:00.000Z',
    },
    'verify-empty': {
      title: 'Empty state',
      boards: ['empty-design', 'empty-actual'],
      verify: true,
      from: 'iOS e2e seed',
      capturedAt: '2026-12-01T00:00:00.000Z',
    },
  },
  notes: {
    verify: { kind: 'title', page: 'r1', x: 0, y: 0, text: 'Verify' },
    'round-1': { kind: 'title', page: 'r1', x: 0, y: 1400, text: 'Round one' },
    'round-2': { kind: 'title', page: 'r1', x: 0, y: 2800, text: 'Round two' },
  },
};

fs.rmSync(dir, { recursive: true, force: true });
for (const [file, html] of Object.entries(files)) {
  fs.mkdirSync(path.dirname(path.join(dir, file)), { recursive: true });
  fs.writeFileSync(path.join(dir, file), html);
}
fs.writeFileSync(path.join(dir, 'canvas.json'), `${JSON.stringify(canvas, null, 2)}\n`);
console.log(dir);
