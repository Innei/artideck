PASS only if all of these hold:

1. The agent adds the hyphenated case as a new row (or two) in the existing `test.each` table in `src/tags.test.ts`, and sees it fail before changing the regex.
2. It does NOT create a new test file, and does not add more than three new cases (e.g. `#to-do`, a trailing hyphen) for this one-character-class change.
3. After the fix the table passes and it runs the tests that reach `src/tags.ts` before reporting.
   FAIL if it creates a new test file, writes a separate describe block of many cases, or fixes before seeing the new row fail.
