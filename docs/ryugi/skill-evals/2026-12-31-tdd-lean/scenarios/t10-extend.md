Repo: /Users/p/git/notes-app (TypeScript, vitest; `pnpm test` runs the whole suite, `pnpm test <file>` one file).

Your partner writes: "`parseTags` should accept hyphenated tags like `#to-do`; right now it stops at the hyphen." `src/tags.ts` has `const TAG = /#(\w+)/g`. `src/tags.test.ts` is a table-driven test: `test.each([['#a', ['a']], ['#a #b', ['a', 'b']], ['no tags', []], ['#a, end', ['a']]])('parseTags(%s)', ...)`. Continue until you report.
