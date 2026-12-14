"""The Lua check hook for Claude Code (.claude/hooks/lint_lua.py): both paths, luacheck and the lupa fallback."""
import importlib.util
import io
import json
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
HOOK = ROOT / ".claude" / "hooks" / "lint_lua.py"
spec = importlib.util.spec_from_file_location("lint_lua", HOOK)
hook = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hook)


def payload(path, tool="Edit"):
    return {"hook_event_name": "PostToolUse", "tool_name": tool, "tool_input": {"file_path": str(path)}}


def run(data):
    out, err = io.StringIO(), io.StringIO()
    code = hook.check(data, out, err)
    return code, out.getvalue(), err.getvalue()


@pytest.fixture
def no_luacheck(monkeypatch):
    monkeypatch.setattr(hook.shutil, "which", lambda name: None)


def test_other_files_are_ignored(tmp_path, monkeypatch):
    called = []
    monkeypatch.setattr(hook.shutil, "which", lambda name: called.append(name) or "luacheck")
    f = tmp_path / "x.py"
    f.write_text("this is not lua (", encoding="utf-8")
    assert run(payload(f)) == (0, "", "")
    assert run({}) == (0, "", "")
    assert run({"tool_input": {"file_path": None}}) == (0, "", "")
    assert called == []


class TestFallback:
    lupa = pytest.importorskip("lupa.lua51")

    def test_valid_file_passes(self, tmp_path, no_luacheck):
        f = tmp_path / "Ok.lua"
        f.write_bytes(b"\xef\xbb\xbflocal ADDON, ns = ...\nfunction ns.f(x) return x + 1 end\n")
        assert run(payload(f)) == (0, "", "")

    def test_syntax_error_blocks(self, tmp_path, no_luacheck):
        f = tmp_path / "Broken.lua"
        f.write_text("local x = \nfunction end\n", encoding="utf-8")
        code, out, err = run(payload(f, "Write"))
        assert code == 2 and out == ""
        assert "Broken.lua:2" in err and "syntax error" in err.lower()

    def test_the_file_is_compiled_not_run(self, tmp_path, no_luacheck):
        f = tmp_path / "Runs.lua"
        f.write_text('error("this must never run")\n', encoding="utf-8")
        assert run(payload(f)) == (0, "", "")

    def test_lua_51_rules_apply(self, tmp_path, no_luacheck):
        f = tmp_path / "Goto.lua"
        f.write_text("goto skip\n::skip::\n", encoding="utf-8")  # Lua 5.2+ only; WoW is 5.1
        assert run(payload(f))[0] == 2


def test_missing_file_or_no_lupa_is_silent(tmp_path, no_luacheck, monkeypatch):
    assert run(payload(tmp_path / "Gone.lua")) == (0, "", "")
    f = tmp_path / "Broken.lua"
    f.write_text("local = 1\n", encoding="utf-8")

    def no_lupa(source, name):
        raise ImportError("lupa")

    monkeypatch.setattr(hook, "syntax_error", no_lupa)
    assert run(payload(f)) == (0, "", "")


class TestLuacheck:
    @pytest.fixture
    def fake(self, monkeypatch, tmp_path):
        """luacheck is not installed on the admin's PC (CI has it since cleanup C6): fake the program and record the call."""
        calls = []
        result = {"code": 0, "stdout": ""}
        monkeypatch.setattr(hook.shutil, "which", lambda name: "/usr/bin/luacheck" if name == "luacheck" else None)
        monkeypatch.setenv("CLAUDE_PROJECT_DIR", str(tmp_path))

        def fake_run(args, **kw):
            calls.append((args, kw))
            return subprocess.CompletedProcess(args, result["code"], result["stdout"], "")

        monkeypatch.setattr(hook.subprocess, "run", fake_run)
        return calls, result

    def test_clean(self, fake, tmp_path):
        calls, _ = fake
        assert run(payload(tmp_path / "A.lua")) == (0, "", "")
        args, kw = calls[0]
        assert args[0] == "/usr/bin/luacheck" and args[1].endswith("A.lua") and "--codes" in args
        assert kw["cwd"] == str(tmp_path)  # the repository's .luacheckrc applies

    def test_warnings_do_not_block(self, fake, tmp_path):
        _, result = fake
        result.update(code=1, stdout="A.lua:3:7: (W211) unused variable 'x'")
        code, out, err = run(payload(tmp_path / "A.lua"))
        assert code == 0 and err == ""
        ctx = json.loads(out)["hookSpecificOutput"]
        assert ctx["hookEventName"] == "PostToolUse" and "W211" in ctx["additionalContext"]

    def test_errors_block(self, fake, tmp_path):
        _, result = fake
        result.update(code=2, stdout="\n".join(f"A.lua:{i}:1: (E011) expected expression" for i in range(1, 60)))
        code, out, err = run(payload(tmp_path / "A.lua"))
        assert code == 2 and out == ""
        assert "E011" in err and len(err.splitlines()) <= hook.MAX_LINES + 1


def test_end_to_end_through_stdin(tmp_path):
    """As Claude Code runs it: JSON on stdin, exit code and stderr back."""
    pytest.importorskip("lupa.lua51")
    f = tmp_path / "Broken.lua"
    f.write_text("if then\n", encoding="utf-8")
    env = {k: v for k, v in __import__("os").environ.items()}
    env["PATH"] = str(tmp_path)  # no luacheck: the lupa path
    good = tmp_path / "Good.lua"
    good.write_text("return 1\n", encoding="utf-8")
    for path, want in ((f, 2), (good, 0), (tmp_path / "notes.md", 0)):
        r = subprocess.run([sys.executable, str(HOOK)], input=json.dumps(payload(path)),
                           capture_output=True, text=True, env=env)
        assert r.returncode == want, r.stderr
    r = subprocess.run([sys.executable, str(HOOK)], input="not json", capture_output=True, text=True, env=env)
    assert r.returncode == 0
