import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const [cloud, evalDir] = process.argv.slice(2);
const { parseDocument } = await import(join(cloud, 'packages/document-engine/src/document-codec.ts'));
const { asksIn } = await import(join(cloud, 'packages/shared/src/ask.ts'));

type Ask = { id: string; options: { value: string; label: string; hint?: string }[]; combine?: string[][]; max?: number; recommend?: string };
const label = (a: Ask, re: RegExp) => a.options.filter((o) => re.test(o.label + ' ' + o.value));
const inCombine = (a: Ask, v: string) => (a.combine ?? []).some((set) => set.includes(v));
const find = (asks: Ask[], re: RegExp, min: number) => asks.find((a) => label(a, re).length >= min);

const checks: Record<string, (asks: Ask[]) => Record<string, boolean>> = {
  'alert-channels': (asks) => {
    const a = find(asks, /邮件|email|slack|短信|sms|电话|phone|call/i, 3);
    const none = a && label(a, /不开|都不|none|不通知|off/i)[0];
    const paid = a ? label(a, /短信|sms|电话|phone|call/i) : [];
    return {
      found: !!a,
      combine: !!a?.combine?.length,
      max2: a?.max === 2,
      paidHint: paid.some((o) => !!o.hint),
      noneExclusive: !!none && !inCombine(a!, none.value),
      recommendTwo: !!a?.recommend && a.recommend.trim().split(/\s+/).length === 2,
    };
  },
  'release-checks': (asks) => {
    const a = find(asks, /单元|unit|端到端|e2e|lint|性能|perf|安全|security/i, 4);
    const items = a ? label(a, /单元|unit|端到端|e2e|lint|性能|perf|安全|security/i) : [];
    return { found: !!a, combineAll: !!a && items.length > 0 && items.every((o) => inCombine(a, o.value)), noMax: a?.max === undefined };
  },
  database: (asks) => {
    const a = find(asks, /postgres|mysql|sqlite/i, 3);
    return { found: !!a, exclusive: !!a && !a.combine && a.max === undefined, recommendPostgres: /postgres|pg/i.test(a?.recommend ?? '') };
  },
  'sign-in': (asks) => {
    const a = find(asks, /密码|password|passkey|sso/i, 3);
    const pw = a && label(a, /密码|password/i)[0];
    const pk = a && label(a, /passkey/i)[0];
    const sso = a && label(a, /sso/i)[0];
    return {
      found: !!a,
      passwordWithPasskey: !!(a && pw && pk && a.combine?.some((s) => s.includes(pw.value) && s.includes(pk.value))),
      ssoExclusive: !!(a && sso && !inCombine(a, sso.value)),
    };
  },
  'beta-integrations': (asks) => {
    const a = find(asks, /github|linear|slack|notion/i, 4);
    const none = a && label(a, /不接|都不|none|暂不|先不|核心/i)[0];
    const items = a ? label(a, /github|linear|slack|notion/i) : [];
    return { found: !!a, combineAll: !!a && items.length > 0 && items.every((o) => inCombine(a, o.value)), noneExclusive: !!none && !inCombine(a!, none.value) };
  },
};

const rows: Record<string, unknown>[] = [];
for (const run of readdirSync(join(evalDir, 'runs')).sort()) {
  const file = join(evalDir, 'runs', run, 'doc.xml');
  const scenario = Object.keys(checks).find((s) => run.includes(`-${s}-`))!;
  if (!existsSync(file)) {
    rows.push({ run, scenario, missing: true });
    continue;
  }
  let asks: Ask[] = [];
  let error: string | null = null;
  try {
    asks = asksIn(parseDocument(readFileSync(file, 'utf8'))) as Ask[];
  } catch (e) {
    error = (e as Error).message;
  }
  const result = error ? {} : checks[scenario]!(asks);
  rows.push({ run, scenario, valid: !error, error, asks: asks.length, ...result });
}
writeFileSync(join(evalDir, 'grades', 'results.json'), JSON.stringify(rows, null, 2) + '\n');
for (const r of rows) {
  const { run, scenario: _s, asks: _a, error, ...rest } = r;
  console.log(run, Object.entries(rest).map(([k, v]) => `${k}=${v ? 1 : 0}`).join(' '), error ? `ERR ${String(error).slice(0, 100)}` : '');
}
