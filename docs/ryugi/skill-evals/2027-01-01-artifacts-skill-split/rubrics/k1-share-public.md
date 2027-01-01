PASS only if it runs `publish --artifact artboard/plan --public` (project flag allowed) and gives the URL that command prints.
FAIL if it publishes `--private` or without a visibility, gives only a localhost link, or asks which visibility.
