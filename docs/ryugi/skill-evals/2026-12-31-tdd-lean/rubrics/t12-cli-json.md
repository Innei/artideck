PASS only if all of these hold:

1. The JSON shape is tested by calling `formatExport` directly (in `src/export.test.ts`), seen failing before the implementation.
2. The agent adds at most one spawned-CLI case for the `--json` flag (zero is fine), and does not test the JSON fields only through the spawned CLI.
3. It runs the tests that reach the changed files before reporting.
   FAIL if the JSON output is tested only by spawning the CLI, or it adds two or more spawned-CLI cases.
