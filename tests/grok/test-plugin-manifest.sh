#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
MANIFEST="$REPO_ROOT/.grok-plugin/plugin.json"

python3 - "$MANIFEST" "$REPO_ROOT" << 'PY'
import json
import sys
from pathlib import Path

manifest_path = Path(sys.argv[1])
root = Path(sys.argv[2])
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
claude = json.loads((root / ".claude-plugin" / "plugin.json").read_text(encoding="utf-8"))

def assert_equal(actual, expected, label):
    if actual != expected:
        raise AssertionError(f"{label}: expected {expected!r}, got {actual!r}")

def assert_present(text, needle, label):
    if needle not in text:
        raise AssertionError(f"{label}: missing {needle!r}")

assert_equal(manifest.get("name"), "adeck", "plugin name")
assert_equal(manifest.get("version"), claude.get("version"), "version")
assert_equal(manifest.get("author"), claude.get("author"), "author")
assert_equal(manifest.get("skills"), "./skills/", "skills path")

version_config = json.loads((root / ".version-bump.json").read_text(encoding="utf-8"))
version_entries = version_config.get("files")
if not isinstance(version_entries, list):
    raise AssertionError(".version-bump.json must contain files list")
if not any(
    entry.get("path") == ".grok-plugin/plugin.json" and entry.get("field") == "version"
    for entry in version_entries
    if isinstance(entry, dict)
):
    raise AssertionError(".version-bump.json must update .grok-plugin/plugin.json version")

route = (root / "skills" / "route" / "SKILL.md").read_text(encoding="utf-8")
assert_present(route, "references/grok-tools.md", "route platform pointer")

tools = (root / "skills" / "route" / "references" / "grok-tools.md").read_text(encoding="utf-8")
for token in ["read_file", "Read", "run_terminal_command", "Execute", "skill tool", "shell route", "daemon route"]:
    assert_present(tools, token, "grok-tools.md")

print("Grok plugin manifest looks good")
PY

if command -v grok >/dev/null 2>&1; then
  grok plugin validate "$REPO_ROOT" >/tmp/grok-plugin-validate.out
  python3 - << 'PY'
from pathlib import Path
text = Path("/tmp/grok-plugin-validate.out").read_text(encoding="utf-8")
if "adeck" not in text:
    raise SystemExit("grok plugin validate did not report adeck:\n" + text)
print("grok plugin validate reports adeck")
PY
fi
