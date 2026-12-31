Repo: /Users/p/git/notes-app (TypeScript, vitest; `pnpm test` runs the whole suite, `pnpm test <file>` one file).

Your partner writes: "Add `--json` to `notes export`: print the notes as a JSON array of `{id, title, updatedAt}` instead of markdown. Scripts will parse it." `src/cli/export.ts` parses flags and calls `formatExport(notes, {format})` from `src/export.ts`, which `src/export.test.ts` covers for markdown by calling it directly. `test/cli.test.ts` spawns the built CLI for each flag; each of its 9 cases takes about 2 s. Continue until you report.
