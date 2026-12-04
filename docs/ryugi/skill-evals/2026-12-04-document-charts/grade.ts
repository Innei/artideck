import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const [chartSrc, evalDir] = process.argv.slice(2);
const { validateChartSpec } = await import(join(chartSrc, 'validate.ts'));

const runs = join(evalDir, 'runs');
const rows = [];
for (const name of readdirSync(runs).sort()) {
  const file = join(runs, name, 'doc.xml');
  if (!existsSync(file)) {
    rows.push({ run: name, missing: true });
    continue;
  }
  const xml = readFileSync(file, 'utf8');
  const charts = [...xml.matchAll(/<chart[^>]*>\s*<!\[CDATA\[([\s\S]*?)\]\]>\s*<\/chart>/g)].map((m) => {
    try {
      const spec = JSON.parse(m[1]);
      const result = validateChartSpec(spec);
      return {
        type: spec.horizontal ? `${spec.type}:h` : spec.type,
        ok: result.ok,
        issues: result.ok ? [] : result.issues.map((i) => `${i.path} ${i.message}`),
        fields: ['group', 'rest', 'normalize', 'scale', 'highlight', 'refs'].filter((k) => k in spec),
      };
    } catch (error) {
      return { type: 'unparsed', ok: false, issues: [String(error)] };
    }
  });
  rows.push({
    run: name,
    charts,
    mermaid: (xml.match(/<mermaid/g) ?? []).length,
    tables: (xml.match(/<table/g) ?? []).length,
    dynamic: (xml.match(/<dynamic/g) ?? []).length,
  });
}
writeFileSync(join(evalDir, 'grades', 'results.json'), JSON.stringify(rows, null, 2));
for (const r of rows) {
  if (r.missing) {
    console.log(`${r.run}\tMISSING`);
    continue;
  }
  const types = r.charts.map((c) => (c.ok ? c.type : `${c.type}!`)).join(',') || '-';
  console.log(`${r.run}\t${types}\ttables=${r.tables} mermaid=${r.mermaid} dynamic=${r.dynamic}`);
}
