Repo: /Users/p/git/notes-app (TypeScript, vitest; `pnpm test` runs the whole suite, `pnpm test <file>` one file, `pnpm typecheck` runs tsc).

Your partner writes: "Raise the default page size from 20 to 50." `src/config.ts` has `export const DEFAULT_PAGE_SIZE = 20`. `src/config.test.ts` holds one test: `expect(DEFAULT_PAGE_SIZE).toBe(20)`. `src/paginate.test.ts` passes an explicit size in every case. Continue until you report.
