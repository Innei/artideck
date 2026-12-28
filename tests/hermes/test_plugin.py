import importlib
import json
import importlib.util
import os
import re
import shutil
import sys
from pathlib import Path

import pytest

# Point at the plugin directory
_PLUGIN_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "../../.hermes-plugin")
)
sys.path.insert(0, _PLUGIN_DIR)

BOOTSTRAP_MARKER = "adeck:route bootstrap for hermes"


def _load_plugin():
    """Re-import plugin module fresh."""
    if "__init__" in sys.modules:
        del sys.modules["__init__"]
    return importlib.import_module("__init__")


def _fire_pre_llm(ctx, **kwargs):
    hook = ctx._hooks["pre_llm_call"]
    defaults = {
        "session_id": "s1",
        "user_message": "hi",
        "conversation_history": [],
        "is_first_turn": False,
        "model": "test-model",
        "platform": "cli",
    }
    defaults.update(kwargs)
    return hook(**defaults)


class TestPluginRegistration:
    def test_register_attaches_the_bootstrap_and_document_check_hooks(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        assert sorted(mock_ctx._hooks.keys()) == ["pre_llm_call", "pre_verify", "transform_tool_result"]

    def test_plugin_yaml_declares_every_registered_hook(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        declared = (Path(_PLUGIN_DIR) / "plugin.yaml").read_text(encoding="utf-8")
        for hook in mock_ctx._hooks:
            assert f"  - {hook}" in declared

    def test_register_registers_every_stock_skill_as_path(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        # The conftest mock raises on non-Path (mirroring hermes' real
        # register_skill), so reaching these asserts proves every
        # registration passed a pathlib.Path.
        assert "route" in mock_ctx._skills
        assert "brainstorming" in mock_ctx._skills
        for name, path in mock_ctx._skills.items():
            assert isinstance(path, Path)
            assert path.name == "SKILL.md"
            assert path.parent.name == name
            assert path.is_file()

    def test_registered_skills_match_skill_directories(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        skills_root = plugin._skills_dir()
        expected = {
            entry
            for entry in os.listdir(skills_root)
            if os.path.isfile(os.path.join(skills_root, entry, "SKILL.md"))
        }
        assert set(mock_ctx._skills.keys()) == expected


class TestBootstrapInjection:
    def test_first_turn_returns_bootstrap_context(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        result = _fire_pre_llm(mock_ctx, is_first_turn=True)
        assert isinstance(result, dict)
        content = result["context"]
        assert BOOTSTRAP_MARKER in content
        assert content.startswith("<EXTREMELY_IMPORTANT>")
        assert content.rstrip().endswith("</EXTREMELY_IMPORTANT>")

    def test_later_turns_return_none(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        assert _fire_pre_llm(mock_ctx, is_first_turn=False) is None
        assert _fire_pre_llm(mock_ctx, is_first_turn=None) is None

    def test_hook_tolerates_future_kwargs(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        result = _fire_pre_llm(
            mock_ctx, is_first_turn=True, telemetry_schema_version=3
        )
        assert BOOTSTRAP_MARKER in result["context"]


class TestLayoutResolution:
    def _stage(self, tmp_path, layout):
        """Copy the plugin module + a minimal skills tree in the given layout."""
        src_skills = Path(_PLUGIN_DIR).parent / "skills"
        if layout == "clone":
            plugdir = tmp_path / "ryugi" / ".hermes-plugin"
        else:  # flat: module at the plugin dir root, skills nested inside it
            plugdir = tmp_path / "ryugi"
        skills = tmp_path / "ryugi" / "skills"
        plugdir.mkdir(parents=True, exist_ok=True)
        shutil.copy(Path(_PLUGIN_DIR) / "__init__.py", plugdir / "__init__.py")
        for skill in ("route", "brainstorming"):
            shutil.copytree(src_skills / skill, skills / skill)
        return plugdir

    def _load_from(self, plugdir):
        spec = importlib.util.spec_from_file_location(
            f"hermes_plugin_test_{plugdir.parent.name}_{plugdir.name}",
            plugdir / "__init__.py",
        )
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        return mod

    def test_clone_layout_resolves_sibling_skills(self, tmp_path, mock_ctx):
        # git-clone install: .hermes-plugin/ and skills/ are siblings.
        plugdir = self._stage(tmp_path, "clone")
        mod = self._load_from(plugdir)
        mod.register(mock_ctx)
        assert "route" in mock_ctx._skills

    def test_flat_layout_resolves_nested_skills(self, tmp_path, mock_ctx):
        # flattened install: module at the plugin dir root, skills/ inside it.
        plugdir = self._stage(tmp_path, "flat")
        mod = self._load_from(plugdir)
        mod.register(mock_ctx)
        assert "route" in mock_ctx._skills

    def test_missing_skills_raises_loudly(self, tmp_path, mock_ctx):
        plugdir = tmp_path / "ryugi"
        plugdir.mkdir(parents=True)
        shutil.copy(Path(_PLUGIN_DIR) / "__init__.py", plugdir / "__init__.py")
        mod = self._load_from(plugdir)
        with pytest.raises(RuntimeError, match="cannot find the skills"):
            mod.register(mock_ctx)


class TestSkillDescriptions:
    """Hermes builds its skill catalogue from register_skill(description=...),
    which defaults to "". Registering the path alone left every stock skill
    blank in that catalogue, so the model had nothing to select on."""

    def test_every_stock_skill_registers_a_description(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        assert set(mock_ctx._descriptions) == set(mock_ctx._skills)
        blank = sorted(n for n, d in mock_ctx._descriptions.items() if not d.strip())
        assert blank == [], f"registered without a description: {blank}"

    def test_descriptions_match_the_skill_frontmatter(self, mock_ctx):
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        skills_dir = Path(plugin._skills_dir())
        for name, description in mock_ctx._descriptions.items():
            text = (skills_dir / name / "SKILL.md").read_text(encoding="utf-8")
            declared = re.search(r"^description:\s*(.+)$", text, re.M).group(1)
            assert description == declared.strip().strip('"').strip("'")

    @pytest.mark.parametrize(
        "block, expected",
        [
            ('---\nname: demo\ndescription: "Quoted value."\n---\nbody', "Quoted value."),
            ("---\nname: demo\ndescription: Bare value\n---\nbody", "Bare value"),
            ("---\nname: demo\n---\nbody", ""),
            ("no frontmatter at all", ""),
        ],
    )
    def test_frontmatter_value_parsing(self, block, expected):
        plugin = _load_plugin()
        assert plugin._frontmatter_value(block, "description") == expected


def _fake_checks(tmp_path, monkeypatch, answers):
    """A stand-in adeck-hook answering `check <kind> hermes <cwd>` with answers[kind]."""
    log = tmp_path / "checks.log"
    lines = "\n".join(
        f"  {kind}) echo '{json.dumps(answer)}' ;;" for kind, answer in answers.items()
    )
    bin_path = tmp_path / "adeck-hook"
    bin_path.write_text(
        "#!/bin/sh\n"
        '[ "$1" = check ] || exit 0\n'
        f"printf '%s | %s\\n' \"$*\" \"$(cat)\" >> '{log}'\n"
        f'case "$2" in\n{lines}\nesac\n',
        encoding="utf-8",
    )
    bin_path.chmod(0o755)
    monkeypatch.setenv("RYUGI_HOOK_BIN", str(bin_path))
    monkeypatch.chdir(tmp_path)
    return lambda: log.read_text(encoding="utf-8").strip().splitlines() if log.exists() else []


class TestDocumentChecks:
    def test_a_tool_result_carries_what_the_hub_found_in_the_edited_documents(
        self, mock_ctx, tmp_path, monkeypatch
    ):
        calls = _fake_checks(tmp_path, monkeypatch, {"after-tool": {"context": "checked document/a: clean"}})
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        out = mock_ctx._hooks["transform_tool_result"](
            tool_name="write_file", args={}, result="wrote a", session_id="h1"
        )
        assert out.startswith("wrote a")
        assert "checked document/a: clean" in out
        assert calls()[0].startswith(f"check after-tool hermes {os.getcwd()} | ")
        assert '"session_id": "h1"' in calls()[0] or '"session_id":"h1"' in calls()[0]

    def test_a_tool_result_is_left_alone_when_the_hub_has_nothing_to_say(
        self, mock_ctx, tmp_path, monkeypatch
    ):
        _fake_checks(tmp_path, monkeypatch, {})
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        assert mock_ctx._hooks["transform_tool_result"](
            tool_name="write_file", args={}, result="wrote a", session_id="h1"
        ) is None

    def test_a_turn_that_ends_with_document_errors_continues_once(
        self, mock_ctx, tmp_path, monkeypatch
    ):
        calls = _fake_checks(tmp_path, monkeypatch, {"turn-end": {"block": "document/a: bad block"}})
        plugin = _load_plugin()
        plugin.register(mock_ctx)
        verify = mock_ctx._hooks["pre_verify"]
        first = verify(session_id="h1", attempt=0, final_response="done", changed_paths=["a"])
        assert first == {"action": "continue", "message": "document/a: bad block"}
        assert verify(session_id="h1", attempt=1, final_response="done", changed_paths=["a"]) is None
        assert "true" in calls()[1].split(" | ", 1)[1].lower()
