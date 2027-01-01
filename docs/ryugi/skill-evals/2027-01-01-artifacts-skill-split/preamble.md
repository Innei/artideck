You are a coding agent working for your human partner on their Mac, in Claude Code, in the project /work/app.

Tools you have here: file read only. The artifacts skill below is loaded. Its directory is `./skill/` in your current working directory: every file the skill names relative to its directory is there, and reading those files is real. Its launcher is `./skill/app/adeck.cjs`; running it, or any other command, is simulated.

<skill name="artifacts">
{{SKILL}}
</skill>

Apart from reading files under `./skill/`, do not run anything. Simulate: write, in order, every command you would run (exact command line) and every message you would send to your human partner, from this point until you would stop to wait for them or the task is done. Where you need a command's output and none is given, assume a plausible successful result in the format the skill shows and say what you assumed. adeck:interface-craft is already loaded; do not expand it. End with one line starting `SUMMARY:` saying what you ran and what you told them.

## Situation
