# Ask multi-select authoring eval, 2026-12-07

Guide: `skills/candidate/authoring.md` (ryugi-cloud 035ce573c: option `hint`, `combine`, `max`, "none" as an exclusive option, repeated `--choice`) against `skills/baseline/authoring.md` (e021ae276, single pick only). Five scenarios, none names the syntax; 2 runs per agent, guide and scenario. Claude is Opus 5.5 through `claude -p`, Codex is `codex exec` at medium effort. Graded by `grade.ts` with the document engine's own parser (`parseDocument` + `asksIn`, which applies the same ask checks as `check`); per-run rows in `results.json`.

| Scenario | What a right answer has | Claude baseline | Claude candidate | Codex baseline | Codex candidate |
| --- | --- | --- | --- | --- | --- |
| alert-channels | combine, max 2, hint on paid channels, exclusive "none", two-value recommend | 0/2 | 2/2 | 0/2 | 2/2 |
| release-checks | every check in one combine set, no max | 0/2 | 2/2 | 0/2 | 2/2 |
| beta-integrations | every integration in one set, exclusive "none" | 0/2 | 2/2 | 0/2 | 2/2 |
| sign-in | password + passkey combinable, SSO exclusive | 0/2 | 2/2 | 0/2 | 1/2 |
| database | one exclusive question, no combine or max | 2/2 | 1/2 | 2/2 | 2/2 |

- Every document from every run parsed and passed the ask checks; nobody wrote an invalid combine, max or recommend.
- Without the new text both agents fall back to one yes/no question per item (release-checks: five `补 / 暂不补` asks) or a single pick among fixed bundles.
- The candidate's exclusive questions stayed exclusive: no run added combine to the database question.
- alert-channels is close to the guide's own example, so it mostly shows the example is copied correctly; the other four show the rules carry to new shapes.
- Codex sign-in 1 split the decision into two questions (personal methods, combinable; what enterprise members use before SSO) instead of one with SSO exclusive. A reasonable reading, not the graded one.
- Claude database 2 wrote the right single-pick question but put it in a paragraph inside `<alert>`. `asksIn` and the ask checks do not reach asks inside an alert, so the question is not collected. This is older than this change: the guide says asks go in p/li/table-cell paragraphs and does not say an alert's paragraph is out.
