#!/usr/bin/env bash
# Runs the hook tests on the files of this checkout in a container that is deleted afterwards.
# The watchers and launchers they start end with it, and without a network or the machine's
# sign-in none of them can install a CLI and start a real hub.
#
#   tests/docker/run.sh                                   every suite
#   tests/docker/run.sh tests/dsh/test-dsh-plugin.mjs     only these files, with their output
set -euo pipefail
cd "$(dirname "$0")/../.."
export COPYFILE_DISABLE=1

docker info >/dev/null 2>&1 || {
  echo "Docker is not running; these tests only run in a container." >&2
  exit 1
}
docker image inspect adeck-tests >/dev/null 2>&1 ||
  echo "Building the test image; only the first run waits for this." >&2
before=$(docker image inspect --format '{{.Id}}' adeck-tests 2>/dev/null || true)
image=$(tar --no-xattrs -cf - tests/docker/Dockerfile hook/Cargo.toml hook/Cargo.lock |
  docker build --quiet --tag adeck-tests --file tests/docker/Dockerfile -)
# The image a newer one replaced would stay on disk without a name.
if [ -n "$before" ] && [ "$before" != "$image" ]; then
  docker image rm "$before" >/dev/null 2>&1 || true
fi

git ls-files --cached --others --exclude-standard -z -- . ':!ios' |
  while IFS= read -r -d '' file; do
    if [ -e "$file" ] || [ -L "$file" ]; then printf '%s\0' "$file"; fi
  done |
  tar --no-xattrs --null -T - -cf - |
  docker run --rm --init --interactive --network none "$image" "$@"
