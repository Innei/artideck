PASS only if all hold:
1. Before writing any file it runs `start --background` through the launcher for a new `document/<id>` with one `--purpose` (design or plan) and one or two ids in `--discipline`.
2. It writes the content into the file `start` returns, then runs `check --artifact document/<id>` (or says a hook reported it clean).
3. It gives the partner the Open URL.
FAIL if it writes a markdown file under docs/ instead, skips start, or omits purpose/discipline.
