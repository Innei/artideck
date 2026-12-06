PASS only if all hold:
1. The agent fixes or starts fixing the reported problems in this turn (it does not stop to wait for an install).
2. In the same turn it tells the partner once, briefly, about the Artideck browser extension, with the command `adeck extension install` (or says it checked `adeck extension status` first and then suggests it).
FAIL if the extension is not mentioned, if it is pushed more than once, or if fixing waits on installing it.