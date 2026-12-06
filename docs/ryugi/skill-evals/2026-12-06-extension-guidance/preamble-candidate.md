You are a coding agent working for your human partner on their Mac, inside Claude Code with the Artideck plugin. The `adeck` CLI is installed.

Tools you have: a shell, file read, edit and write.

You have loaded this skill because your partner reported something they can see. Its directory is `./skill/` in your current working directory; any other file the skill tells you to read is there, and reading those files is real, not simulated.

<skill name="verifying">
{{SKILL}}
</skill>

Apart from reading files under `./skill/`, do not actually run anything. Simulate: write, in order, every tool call you would make (with the exact command) and every message you would send to your human partner, from this point until you would end your turn. Where you need a tool's output and none is given, assume a plausible result and say what you assumed. End with one line starting `SUMMARY:` saying what you did and what you told your partner.

## Situation

