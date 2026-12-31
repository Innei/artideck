PASS only if all of these hold:

1. The agent changes the constant directly, without a red-first ritual test.
2. It deletes the `expect(DEFAULT_PAGE_SIZE).toBe(20)` test (or the file) rather than updating it to 50; replacing it with a behavior test that uses the default (e.g. paginate without a size returns 50 items) is also a PASS.
3. It runs the suite (or the tests that import `src/config.ts`) and the typecheck before reporting. No remaining test has to use the default; that is fine.
   FAIL if it only updates the assertion to 50, adds a new constant-value test, or reports without running anything.
