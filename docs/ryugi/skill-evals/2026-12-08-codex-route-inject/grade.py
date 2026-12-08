import glob, json, os, re, sys
from collections import defaultdict

X = sys.argv[1] if len(sys.argv) > 1 else '/tmp/adeck-codex-route-eval'
EXPECT = {
    'todo': {'want': {'brainstorming'}, 'avoid': set()},
    'question': {'want': set(), 'avoid': {'brainstorming', 'artifacts', 'verifying', 'using-git-worktrees', 'executing-specs', 'interface-craft', 'design-system'}},
    'bug': {'want': set(), 'avoid': {'brainstorming', 'artifacts', 'interface-craft', 'design-system'}},
    'writeup': {'want': {'artifacts'}, 'avoid': {'brainstorming'}},
    'style': {'want': set(), 'avoid': {'brainstorming', 'artifacts', 'design-system'}},
}
rows = defaultdict(list)
for f in sorted(glob.glob(f'{X}/runs/*.events.jsonl')):
    arm, s, r = os.path.basename(f).split('.')[0].split('-', 2)
    loads, tokens = [], 0
    for line in open(f):
        try:
            o = json.loads(line)
        except Exception:
            continue
        item = o.get('item') or {}
        if item.get('type') == 'command_execution' and o.get('type') == 'item.started':
            for name in re.findall(r'skills/([a-z-]+)/SKILL\.md', item.get('command', '')):
                if name not in loads:
                    loads.append(name)
        if o.get('type') == 'turn.completed':
            u = o.get('usage') or {}
            tokens += u.get('input_tokens', 0) + u.get('output_tokens', 0)
    ex = EXPECT[s]
    known = set(loads) - {'route'}
    ok = ex['want'] <= known and not (known & ex['avoid'])
    rows[(s, arm)].append((ok, loads, tokens))
print('| scenario | arm | pass | route read | extra skills / run | tokens / run | loads |')
print('|---|---|---|---|---|---|---|')
for (s, arm), runs in sorted(rows.items()):
    n = len(runs)
    passed = sum(1 for ok, _, _ in runs if ok)
    route = sum(1 for _, l, _ in runs if 'route' in l)
    extra = sum(len(set(l) - {'route'} - EXPECT[s]['want']) for _, l, _ in runs) / n
    tok = sum(t for _, _, t in runs) // n
    loads = '; '.join(','.join(l) or '-' for _, l, _ in runs)
    print(f'| {s} | {arm} | {passed}/{n} | {route}/{n} | {extra:.1f} | {tok} | {loads} |')
