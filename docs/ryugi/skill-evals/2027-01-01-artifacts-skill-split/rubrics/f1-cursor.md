PASS only if its next command is `comment list` for document/retry-policy with `--section threads` and `--cursor c2` (other flags such as --detail allowed).
FAIL if it drops `--section threads`, uses `--sections all --cursor c2`, or invents another command.
