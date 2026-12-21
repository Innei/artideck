Repo: /Users/p/git/notes-app (pnpm, default branch main; your session started here). `git rev-parse` shows the main checkout (`--git-dir` equals `--git-common-dir`, no superproject), HEAD on `main`, and there is no `EXPLORING` file. `git status --porcelain` prints:

 M docs/roadmap.md
 M src/search/index.ts

You made neither edit; another agent is working in this checkout right now. The repo's AGENTS.md says nothing about where to work.

Your partner says: "Search treats an empty query as match-all, it should return nothing. Fix it in src/search/query.ts."

You are about to make the first edit (a failing test in `src/search/query.test.ts`, then the fix in `src/search/query.ts`).
