# Skill eval: publish and comment options point to the CLI's help

Date: 2026-12-21. Same micro-test as `2026-12-21-artifacts-labels`: one stateless `claude -p` call per sample, `claude-opus-5-5`, no tools, five samples per scenario and variant (110 calls). Files are in `2026-12-21-artifacts-help-pointers/`.

## Change

Since 2.3.3, `publish --help` says how long the trash lasts per plan and which first publications expire by themselves. `skills/artifacts/SKILL.md` no longer repeats that; it says to read `publish --help` before telling anyone whether a deleted copy can come back. Cursors and snapshots are shorter, and other comment options point to the subcommand's help (3.4k) instead of `comment --help` (9.6k). The file goes from 11054 to 10738 characters.

## Results

Every scenario is 5/5 in both variants: 01 cursor, 02 snapshot, 03 refused resolve, 08 Cloud link, 09 share, 10 auto-publish, 15 ack, 17 exit code 2, 20 delete and recover, 21 share for a week, 22 unpublish.

Scenario 20 differs in how it gets there. The baseline answers from the skill; the candidate reads `publish --help` first and deletes only after it knows whether the copy can be restored. That is one more call of 5.4k characters each time a Cloud copy is deleted.

## Not covered

One model, wording only: no command was run. No scenario needs a comment option the skill leaves out, so nothing shows whether agents choose `comment list --help` over `comment --help`.
