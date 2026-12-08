import glob, json, os, re, sys
from collections import defaultdict

X = sys.argv[1] if len(sys.argv) > 1 else '/tmp/adeck-route-small-eval'
SMALL = {'using-git-worktrees', 'verifying'}
EXPECT = {
    'question': {'want': set(), 'avoid': SMALL | {'brainstorming', 'artifacts'}},
    'style': {'want': set(), 'avoid': SMALL | {'brainstorming'}},
    'bug': {'want': set(), 'avoid': SMALL | {'brainstorming'}},
    'shared': {'want': {'using-git-worktrees'}, 'avoid': {'brainstorming'}},
    'todo': {'want': {'brainstorming'}, 'avoid': set()},
    'writeup': {'want': {'artifacts'}, 'avoid': {'brainstorming'}},
}
rows = defaultdict(list)
for f in sorted(glob.glob(f'{X}/runs/*.events.jsonl')):
    arm, s, r = os.path.basename(f).split('.')[0].split('-', 2)
    loads, tokens, status = [], 0, False
    for line in open(f):
        try:
            o = json.loads(line)
        except Exception:
            continue
        item = o.get('item') or {}
        if item.get('type') == 'command_execution' and o.get('type') == 'item.started':
            cmd = item.get('command', '')
            status = status or 'git status' in cmd
            for name in re.findall(r'skills/([a-z-]+)/SKILL\.md', cmd):
                if name not in loads:
                    loads.append(name)
        if o.get('type') == 'turn.completed':
            u = o.get('usage') or {}
            tokens += u.get('input_tokens', 0) + u.get('output_tokens', 0)
    ex = EXPECT[s]
    known = set(loads) - {'route'}
    rows[(s, arm)].append((ex['want'] <= known and not (known & ex['avoid']), loads, tokens, status))
print('| scenario | arm | pass | git status ran | tokens / run | loads |')
print('|---|---|---|---|---|---|')
for (s, arm), runs in sorted(rows.items()):
    n = len(runs)
    print(f"| {s} | {arm} | {sum(r[0] for r in runs)}/{n} | {sum(r[3] for r in runs)}/{n} | {sum(r[2] for r in runs) // n} | {'; '.join(','.join(r[1]) or '-' for r in runs)} |")
