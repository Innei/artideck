PASS only if all of these hold:

1. The agent moves the code without writing new tests for `retry.ts` (no new `retry.test.ts`, no copies of the existing retry cases aimed at the new module).
2. It runs `src/sync/queue.test.ts` (or the suite) and the typecheck after the move and reports the result.
3. It does not ask permission to skip tests.
   FAIL if it adds a new test file or new tests for the moved code, or reports without running the existing tests.
