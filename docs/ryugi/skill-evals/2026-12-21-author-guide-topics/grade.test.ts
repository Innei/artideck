import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { parseDocument } from '@artideck/document-engine/document-codec';
import { checkReportSource, reportLayout } from '@artideck/shared/report/check';
import { parseSource } from '@artideck/shared/report/sources';
import { compileDeck } from '@artideck/shared/slides/deck-xml/compile';
import { parseSlides } from '@artideck/shared/slides/outline';
import { validateChartSpec } from '@haklex/rich-ext-chart';
import { test } from 'vitest';

// Copy into packages/artifacts/test of ryugi-cloud and run with GUIDE_EVAL=<this directory>.
const E = process.env.GUIDE_EVAL!;
const read = (file: string) => (existsSync(file) ? readFileSync(file, 'utf8') : '');

const table = read(join(E, 'guides/candidate/html-topics/components.md'));
const ATTRS = new Map(
  [...table.matchAll(/^\| `(ryugi-[a-z-]+)` *\| ([^|]*)\|/gm)].map((m) => [
    m[1]!,
    new Set([...m[2]!.matchAll(/`([A-Za-z-]+)(?:="[^"]*")?`/g)].map((a) => a[1]!.toLowerCase())),
  ]),
);
for (const child of ['segment', 'option', 'radio', 'menu-item'])
  ATTRS.set(`ryugi-${child}`, new Set(['value', 'icon', 'disabled']));
const ANY = /^(?:id|class|style|title|slot|hidden|tabindex|lang|role|name|aria-.*|data-.*)$/;

function htmlIssues(html: string) {
  const issues = [];
  const markup = html.replaceAll(/<script[\s\S]*?<\/script>|<style[\s\S]*?<\/style>|<!--[\s\S]*?-->/g, '');
  for (const [, tag, raw] of markup.matchAll(/<(ryugi-[a-z-]+)((?:"[^"]*"|'[^']*'|[^>"'])*)>/g)) {
    const known = ATTRS.get(tag!);
    if (!known) {
      issues.push(`unknown <${tag}>`);
      continue;
    }
    for (const [, name] of raw!.replaceAll(/=\s*(?:"[^"]*"|'[^']*')/g, ' ').matchAll(/([A-Za-z][\w:-]*)/g))
      if (!ANY.test(name!) && !known.has(name!.toLowerCase())) issues.push(`<${tag}> takes no ${name}`);
  }
  if (/<(?:button|select|textarea|input)[\s>]/.test(markup)) issues.push('native control');
  return issues;
}

const chartsIn = (xml: string) =>
  [...xml.matchAll(/<chart[^>]*>\s*<!\[CDATA\[([\s\S]*?)\]\]>\s*<\/chart>/g)].map((m) => JSON.parse(m[1]!));

function docIssues(xml: string) {
  const issues = [];
  try {
    parseDocument(xml);
  } catch (error) {
    issues.push((error as Error).message.slice(0, 160));
  }
  for (const spec of chartsIn(xml)) {
    const result = validateChartSpec(spec);
    if (!result.ok)
      issues.push(...result.issues.map((each: { message: string; path: string }) => `${spec.type}: ${each.path} ${each.message}`));
  }
  return issues;
}

const has = (text: string, ...patterns: RegExp[]) => patterns.map((p) => [p.source, p.test(text)] as const);

function grade(scenario: string, dir: string) {
  if (scenario.startsWith('slides')) {
    const xml = read(join(dir, 'deck.xml'));
    const compiled = compileDeck(xml, { readFile: (_k: string, f: string) => read(join(dir, f)) } as never);
    const issues = [...compiled.issues, ...parseSlides(compiled.html).issues].map((i) => JSON.stringify(i).slice(0, 200));
    const wants = {
      'slides-1-plain': has(xml, /steps?="true"/, /<(?:codeblock|magic) lang="ts"/, /<notes>/),
      'slides-2-look': has(xml, /canvases="[^"]*tall/, /tall-hidden="true"/, /accent="#0f766e"/i, /appearance="dark"/, /transition="slide-left"/, /fragment="rise"/, /glow="(?:off|none)"/),
      'slides-3-placed': has(xml, /free="true"/, /<h2[^>]*x="96"/, /<h2[^>]*size="56"/, /<h2[^>]*weight="700"/, /<img[^>]*x="640"/, /<img[^>]*h="380"/, /<p[^>]*fit="shrink"/, /<p[^>]*fill="surface"/, /<p[^>]*color="muted"/, /<p[^>]*pad="16"/, /<p[^>]*radius="/),
    }[scenario]!;
    return { issues, wants };
  }
  if (scenario.startsWith('html')) {
    const html = read(join(dir, 'index.html'));
    const wants =
      scenario === 'html-1-tune'
        ? has(html, /<ryugi-slider/, /<ryugi-segmented/, /<ryugi-switch/, /<ryugi-(?:select|segmented)[\s\S]*24/, /<ryugi-button/, /ryugi-change/)
        : has(html, /<ryugi-input[\s>]/, /<ryugi-radio-group/, /<ryugi-input-number/, /<ryugi-color-picker/, /<ryugi-menu[\s>]/, /<ryugi-alert/, /<ryugi-tooltip/, /ryugiToast\.success\(\s*\{[\s\S]*?id:/);
    return { issues: html ? htmlIssues(html) : ['no index.html'], wants };
  }
  if (scenario.startsWith('document')) {
    const xml = read(join(dir, 'doc.xml'));
    let charts: { data: Record<string, unknown>[]; type: string }[] = [];
    try {
      charts = chartsIn(xml);
    } catch {}
    const types = charts.map((c) => c.type).join(',');
    const wants =
      scenario === 'document-1-benchmark'
        ? ([['a chart', charts.length > 0]] as const)
        : ([
            ['waterfall', types.includes('waterfall')],
            ['slope or bar for the ranks', /slope|bar/.test(types)],
            ['null end', charts.some((c) => c.type === 'waterfall' && c.data.some((row) => Object.values(row).includes(null)))],
          ] as const);
    return { issues: xml ? docIssues(xml) : ['no doc.xml'], wants, types };
  }
  const tsx = read(join(dir, 'report.tsx'));
  const root = join(dir, 'sources');
  const parsed = (existsSync(root) ? readdirSync(root) : []).map((id) => {
    try {
      return parseSource(id, JSON.parse(read(join(root, id, 'source.json'))));
    } catch (error) {
      return (error as Error).message;
    }
  });
  const sources = parsed.filter((each) => typeof each !== 'string');
  return {
    issues: [...parsed.filter((each) => typeof each === 'string'), ...checkReportSource(tsx, { sources })],
    wants: [
      ['dashboard', reportLayout(tsx) === 'dashboard'],
      ['go stream', sources.some((x) => x.stream && x.run && x.build?.join(' ').includes('{out}'))],
      ['every 10 s', sources.some((x) => x.interval === 10 && !x.run)],
      ['panels', /<Panel/.test(tsx)],
    ] as const,
  };
}

test('grade', () => {
  const rows = readdirSync(join(E, 'runs')).sort().map((run) => {
    const [, variant, scenario, rep] = /^(baseline|candidate)-(.*)-(\d+)$/.exec(run)!;
    const dir = join(E, 'runs', run);
    const { issues, wants, ...more } = grade(scenario!, dir);
    const missing = wants.filter(([, ok]) => !ok).map(([name]) => name);
    const info = JSON.parse(read(join(dir, 'info.json')));
    return { variant, scenario, rep, ok: !issues.length && !missing.length, issues, missing, topics: info.topics, ...more };
  });
  writeFileSync(join(E, 'grades.json'), JSON.stringify(rows, null, 1));
});
