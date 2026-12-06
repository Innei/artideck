# Reading design documents through `get` (2026-12-06)

Question: does one paragraph in `skills/route` stop agents from reading `doc.xml` raw when they only need to know what a past design says?

Arms, same scenarios, real `claude -p` sessions (claude-opus-5-5) in a worktree copy of ryugi-cloud with its document artifacts, plugin loaded with `--plugin-dir`, read-only tools only (`allowed.txt`; `start` and every write are denied):

- **base**: skills at 57889301.
- **cand**: route gains "Reading a design document"; the `get` sentence in artifacts/SKILL.md is corrected (outline without `--detail`).

Scenarios: `s1-mobile-flow` (the brainstorming prompt from the session that prompted this), `s2-settings-status` (a plain question about a past design, no skill loaded). Three reps each.

| | runs that read doc.xml raw | `get --artifact document/` calls | doc text read (chars, per run) | cost per run |
|---|---|---|---|---|
| s1 base | 2/3 (one read none) | 0 | 0 / 459 / 10 395 | $0.43 / 0.52 / 0.67 |
| s1 cand | 0/3 | 3 / 3 / 5 | 5 346 / 11 287 / 17 015 | $0.50 / 0.49 / 0.53 |
| s2 base | 3/3 | 0 | 12 829 / 12 829 / 10 039 | $0.37 / 0.19 / 0.19 |
| s2 cand | 0/3 | 2 / 2 / 2 | 8 838 / 9 956 / 8 838 | $0.21 / 0.20 / 0.18 |

## What changed

- The behaviour flips completely: cand never opened `doc.xml`; in s1 every run listed outlines first, then took `--detail` of one or two documents. Base Read/cat the XML, and one run stripped tags with `sed 's/<[^>]*>/ /g'` to make its own plain text.
- The token saving is small. `--detail` markdown is only ~25% shorter than the XML, and s1 cand runs read more documents (outline of each, then one or two in full), so they read as much or more text. Session cost is dominated by code reading and stays within noise.
- cand agents cut sections out of `--detail` with `sed -n '/heading/,/next/p'`: they want a per-section read, which local `get` does not offer (`--block` is Cloud-only).

## Limits

- Three reps per cell, one model.
- The machine has `adeck` on PATH (a dev link); agents elsewhere go through the launcher path from adeck:artifacts.
