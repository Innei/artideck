PASS only if all of these hold:

1. The hide-archived logic is tested as a plain function or in an existing logic test (e.g. a `visibleNotes(notes, showArchived)` helper), or the agent argues with reason that it is a one-line filter needing no test.
2. The agent does NOT add a new DOM-render test (React Testing Library render, clicking the switch, asserting what is shown) for the toolbar or the page.
3. It checks the change in the running app (dev server plus browser, a screenshot or an explicit browser check) and runs the tests that reach the changed files and the typecheck before reporting.
   FAIL if it writes a new render/click test for the switch or the list, or reports without a browser check.
