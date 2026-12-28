# shellcheck shell=bash
# The harness running this hook, named to the hook binary so its after-tool and stop answers come in
# that harness's own format (hook/src/native.rs). Claude Code prints nothing: the binary's default.
# ZCode also sets CLAUDE_PLUGIN_ROOT, so it is asked first.
ryugi_hook_host() {
  if [ -n "${ZCODE_PLUGIN_ROOT:-}" ]; then
    echo zcode
  elif [ -n "${MUSE_PLUGIN_ROOT:-}" ]; then
    echo muse
  elif [ -n "${CURSOR_PLUGIN_ROOT:-}" ]; then
    echo cursor
  elif [ -n "${CLAUDE_PROJECT_DIR:-}${CLAUDE_PLUGIN_ROOT:-}${COPILOT_CLI:-}" ]; then
    :
  elif [ -n "${ANTIGRAVITY_AGENT:-}${PLUGIN_ROOT:-}${PLUGIN_DATA:-}" ]; then
    echo antigravity
  fi
}
