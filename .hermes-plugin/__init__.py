import json
import os
import re
import subprocess
from pathlib import Path

BOOTSTRAP_MARKER = "adeck:route bootstrap for hermes"


def _skills_dir() -> str:
    """Locate the stock skills/ tree for either supported install layout.

    - git-clone install (`hermes plugins install Innei/ryugi`): the plugin
      dir is the repo root, so `.hermes-plugin/` and `skills/` are siblings and
      this module resolves `../skills`.
    - flattened install (plugin files copied to the plugin dir root): `skills/`
      sits next to this module.

    Raises loudly when neither matches — a bootstrap that silently skips is how
    a broken install masquerades as a working one.
    """
    here = os.path.dirname(os.path.realpath(__file__))
    candidates = (
        os.path.realpath(os.path.join(here, "..", "skills")),
        os.path.realpath(os.path.join(here, "skills")),
    )
    for cand in candidates:
        if os.path.isfile(os.path.join(cand, "route", "SKILL.md")):
            return cand
    raise RuntimeError(
        "ryugi plugin: cannot find the skills/ tree "
        f"(looked at {candidates}). Reinstall with "
        "`hermes plugins install Innei/ryugi`."
    )


def _strip_frontmatter(content: str) -> str:
    match = re.match(r"^---\n[\s\S]*?\n---\n([\s\S]*)$", content)
    return (match.group(1) if match else content).strip()


def _frontmatter_value(content: str, key: str) -> str:
    """Return a flat ``key: value`` scalar from a SKILL.md frontmatter block.

    Hermes reads a skill's description from ``register_skill``'s ``description``
    argument, which defaults to "" — registering only the path left every stock
    skill with a blank description in the skill catalogue, so the model had
    nothing to select on. Stock frontmatter is a flat block of single-line
    scalars, so a line scan covers it without a YAML dependency.
    """
    match = re.match(r"^---\n([\s\S]*?)\n---\n", content)
    if not match:
        return ""
    for line in match.group(1).splitlines():
        name, sep, value = line.partition(":")
        if sep and name.strip() == key:
            return value.strip().strip("\"'")
    return ""


def _build_bootstrap(skills_dir: str) -> str:
    with open(
        os.path.join(skills_dir, "route", "SKILL.md"),
        encoding="utf-8",
    ) as f:
        body = _strip_frontmatter(f.read())

    tools_path = os.path.join(
        skills_dir, "route", "references", "hermes-tools.md"
    )
    with open(tools_path, encoding="utf-8") as f:
        tool_mapping = f.read().strip()

    return (
        f"<EXTREMELY_IMPORTANT>\n"
        f"{BOOTSTRAP_MARKER}\n\n"
        f"You have Artideck.\n\n"
        f"The route skill content is included below and is already "
        f"loaded for this Hermes session. Follow it now. "
        f"Do not try to load route again.\n\n"
        f"{body}\n\n"
        f"## Loading Ryugi Skills on Hermes\n\n"
        f"Ryugi skills are registered with Hermes' native skill loader: "
        f'invoke one with `skill_view("adeck:skill-name")` '
        f'(for example `skill_view("adeck:brainstorming")`). '
        f"If a namespaced lookup returns 'not found', read the skill file "
        f"directly instead:\n"
        f'`read_file("{skills_dir}/skill-name/SKILL.md")`\n\n'
        f"The ryugi skills directory is: `{skills_dir}`\n\n"
        f"{tool_mapping}\n"
        f"</EXTREMELY_IMPORTANT>"
    )


# adeck-hook waits up to 16.5s for the hub at a turn end; past this the check is skipped.
_CHECK_WAIT_S = 20
_hook_bin_cache = []


def _hook_bin(plugin_root: str):
    """The hook binary, found the way the shell hooks find it (skills/artifacts/app/hook-bin.sh).

    Cached once found; until then every call looks again, since the first run downloads it.
    """
    override = os.environ.get("RYUGI_HOOK_BIN")
    if override:
        return override if os.access(override, os.X_OK) else None
    if _hook_bin_cache:
        return _hook_bin_cache[0]
    script = os.path.join(plugin_root, "skills", "artifacts", "app", "hook-bin.sh")
    try:
        found = subprocess.run(
            ["bash", "-c", '. "$1" && ryugi_hook_bin "$2"', "_", script, plugin_root],
            capture_output=True,
            text=True,
            timeout=5,
        ).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return None
    if found and os.access(found, os.X_OK):
        _hook_bin_cache.append(found)
        return found
    return None


def _check_documents(plugin_root: str, kind: str, session_id, extra=None):
    """`adeck-hook check`: the hub's checks of the documents this session wrote (hook/src/turn.rs)."""
    binary = _hook_bin(plugin_root)
    if not binary or not session_id:
        return None
    cwd = os.getcwd()
    payload = {"session_id": session_id, "cwd": cwd, **(extra or {})}
    try:
        out = subprocess.run(
            [binary, "check", kind, "hermes", cwd],
            input=json.dumps(payload),
            capture_output=True,
            text=True,
            timeout=_CHECK_WAIT_S,
        ).stdout.strip()
        answer = json.loads(out) if out else None
    except (OSError, subprocess.SubprocessError, ValueError):
        return None
    return answer if isinstance(answer, dict) else None


def register(ctx):
    skills_dir = _skills_dir()
    bootstrap = _build_bootstrap(skills_dir)

    # Register every stock skill with Hermes' native loader so skill_view can
    # load them on demand. Standard markdown; no conversion (plugin guide).
    # register_skill requires a pathlib.Path — a str raises AttributeError and
    # hermes silently disables the whole plugin (verified 2026-07-23).
    for name in sorted(os.listdir(skills_dir)):
        skill_md = os.path.join(skills_dir, name, "SKILL.md")
        if os.path.isfile(skill_md):
            with open(skill_md, encoding="utf-8") as f:
                description = _frontmatter_value(f.read(), "description")
            ctx.register_skill(name, Path(skill_md), description=description)

    # pre_llm_call returning {"context": ...} is the documented injection path
    # (on_session_start return values are ignored, and ctx.inject_message
    # refuses from that hook — verified empirically 2026-07-23). The context is
    # appended to the first turn's user message.
    def pre_llm_call(
        session_id=None,
        user_message=None,
        conversation_history=None,
        is_first_turn=None,
        model=None,
        platform=None,
        **kwargs,
    ):
        if is_first_turn:
            return {"context": bootstrap}
        return None

    ctx.register_hook("pre_llm_call", pre_llm_call)

    plugin_root = os.path.dirname(skills_dir)

    # Claude Code's PostToolUse check: what the hub found in the documents this session just wrote
    # rides along with the tool's result. The first string returned replaces it, so it is appended.
    def transform_tool_result(result=None, session_id=None, **kwargs):
        if not isinstance(result, str):
            return None
        answer = _check_documents(plugin_root, "after-tool", session_id)
        text = (answer or {}).get("block") or (answer or {}).get("context")
        return f"{result}\n\n{text}" if text else None

    ctx.register_hook("transform_tool_result", transform_tool_result)

    # Claude Code's Stop check: a turn that leaves document errors goes on once with them. Hermes
    # asks only after turns that wrote files with write_file or patch; attempt counts the retries.
    def pre_verify(session_id=None, attempt=0, **kwargs):
        continued = bool(attempt)
        answer = _check_documents(
            plugin_root, "turn-end", session_id, {"stop_hook_active": continued}
        )
        reason = (answer or {}).get("block")
        if reason and not continued:
            return {"action": "continue", "message": reason}
        return None

    ctx.register_hook("pre_verify", pre_verify)
