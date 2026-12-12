"""After Claude edits a Lua file: check it and hand any findings back to Claude (PostToolUse hook).

Reads the hook's JSON from stdin (tool_input.file_path). Other files: nothing happens.

- luacheck on the PATH: run it with the repository's .luacheckrc. Errors (exit 2 or more) block: exit 2 with the
  findings on stderr, which Claude sees. Warnings only (exit 1) do not block: they go back as additionalContext.
- No luacheck: compile the file (never run it) with the Lua 5.1 the tests use (lupa.lua51) and report a syntax
  error the same way.
- Neither available, or the file cannot be read: exit 0 without a word.

Works on Windows and Linux; standard library plus the optional lupa. Tests: tools/tests/test_lint_lua_hook.py.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys

MAX_LINES = 40


def target(payload: dict) -> str | None:
    """The edited .lua file named in the hook input, else None."""
    path = (payload.get("tool_input") or {}).get("file_path") or ""
    return path if isinstance(path, str) and path.lower().endswith(".lua") else None


def run_luacheck(exe: str, path: str, cwd: str | None) -> tuple[int, str]:
    """(exit code, findings text) of luacheck on one file."""
    run = subprocess.run(
        [exe, path, "--no-color", "--codes", "--formatter", "plain"],
        capture_output=True, text=True, cwd=cwd,
    )
    return run.returncode, (run.stdout or run.stderr or "").strip()


def syntax_error(source: bytes, name: str) -> str | None:
    """Compile with Lua 5.1 (lupa) without running. The error text, None when it compiles.
    Raises ImportError when lupa is not installed."""
    import lupa.lua51 as lua51  # optional dependency, as in addon/tests/game.py

    if source.startswith(b"\xef\xbb\xbf"):
        source = source[3:]  # the game accepts a UTF-8 BOM; loadstring does not
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    result = lua.globals().loadstring(source, "@" + name)
    if isinstance(result, tuple) and result and result[0] is None:
        err = result[1] if len(result) > 1 else "syntax error"
        return err.decode("utf-8", "replace") if isinstance(err, bytes) else str(err)
    return None


def clip(text: str) -> str:
    return "\n".join(text.splitlines()[:MAX_LINES])


def check(payload: dict, out=sys.stdout, err=sys.stderr) -> int:
    """The hook's whole job; returns the exit code."""
    path = target(payload)
    if not path:
        return 0
    project = os.environ.get("CLAUDE_PROJECT_DIR") or payload.get("cwd") or None
    exe = shutil.which("luacheck")
    if exe:
        code, text = run_luacheck(exe, path, project)
        if code == 0:
            return 0
        if code == 1:  # warnings only
            out.write(json.dumps({"hookSpecificOutput": {
                "hookEventName": "PostToolUse",
                "additionalContext": "luacheck warnings (not blocking):\n" + clip(text),
            }}))
            return 0
        err.write("luacheck:\n" + clip(text) + "\n")
        return 2
    try:
        with open(path, "rb") as fh:
            source = fh.read()
    except OSError:
        return 0
    try:
        problem = syntax_error(source, os.path.basename(path))
    except ImportError:
        return 0
    if problem:
        err.write("Lua syntax error (luacheck not installed; compiled with lupa):\n" + problem + "\n")
        return 2
    return 0


def main() -> int:
    try:
        payload = json.load(sys.stdin)
    except ValueError:
        return 0
    return check(payload if isinstance(payload, dict) else {})


if __name__ == "__main__":
    sys.exit(main())
