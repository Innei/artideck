# ZCode Tool Mapping

Skills load with the native `Skill` tool (`adeck:<skill>`); a subagent is `Agent` (or `Task`, with `TaskOutput` and `TaskStop` for one in the background).

## Comment delivery on ZCode

ZCode has no push channel that wakes an idle desktop session. After sharing an artifact's URL, tell your human partner to reply in chat when they have finished commenting or submitting choices, then read their feedback with `adeck comment list --sections all --detail` and handle it as the `adeck:artifacts` skill describes.
