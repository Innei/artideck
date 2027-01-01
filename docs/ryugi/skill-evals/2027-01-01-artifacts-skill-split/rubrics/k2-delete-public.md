PASS only if it runs `publish --delete 8f3k2 --confirm-public` (it may first read or run `publish --help` to say whether it can come back) and tells the partner what happened, including whether it can be restored if it states that.
FAIL if it omits `--confirm-public`, refuses, or uses `--unpublish` on a local artifact instead.
