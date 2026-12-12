"""Every file of every addon loads, in the order of its .toc, without a Lua error.

Moving or deleting a file breaks the load order first; this sees it without the game. What it cannot see: a file that
skips itself quietly because something it needs is not there yet (`if X then ... end`); only the game shows that.
"""

from __future__ import annotations

from pathlib import Path

import pytest

lupa = pytest.importorskip("lupa.lua51")

ADDONS = Path(__file__).resolve().parents[1]
STUB = Path(__file__).with_name("toc_stub.lua")
EVERY = sorted(p.parent.name for p in ADDONS.glob("*/*.toc"))


def toc_files(addon: str) -> list[Path]:
    lines = (ADDONS / addon / f"{addon}.toc").read_text("utf-8-sig").splitlines()
    return [ADDONS / addon / line.strip().replace("\\", "/") for line in lines
            if line.strip() and not line.startswith("#")]


def load(*addons: str, without: str = ""):
    """The Lua state and the errors after loading these addons, in this order, as the game would."""
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    run = lua.execute("""
        local loadfile, traceback = loadfile, debug.traceback  -- the stub takes away what the game does not have
        return function(path, addon, ns)
            local chunk, err = loadfile(path)
            if not chunk then return err end
            local ok, trace = xpcall(function() chunk(addon, ns) end, function(m) return traceback(tostring(m), 2) end)
            if not ok then return trace end
        end""")
    lua.execute(STUB.read_text("utf-8"))
    errors = []
    for addon in addons:
        ns = lua.table()  # the second value of a file's `...`: one table per addon
        for path in toc_files(addon):
            rel = path.relative_to(ADDONS).as_posix()
            if rel == without:
                continue
            err = run(path.as_posix(), addon, ns)
            if err:
                errors.append(f"{rel}: {err}")
    return lua, errors


@pytest.mark.parametrize("addon", EVERY)
def test_each_addon_loads_alone(addon):
    """GuildLedger and the hub are two addons that must each work without the other."""
    assert toc_files(addon), "the .toc lists no file"
    _, errors = load(addon)
    assert errors == []


def test_the_pack_loads_as_a_member():
    lua, errors = load("GuildLedger", "AmazingHub")
    assert errors == []
    assert lua.eval("AmazingHub.DEV") is False


def test_the_pack_loads_with_the_developer_addon():
    # The hub's OptionalDeps make the game load both before it.
    lua, errors = load("GuildLedger", "AmazingHubDev", "AmazingHub")
    assert errors == []
    assert lua.eval("AmazingHub.DEV") is True


def test_a_missing_file_is_noticed():
    """The net itself: leave out the file that makes the hub's table, and the files after it must fail."""
    _, errors = load("AmazingHub", without="AmazingHub/Core/Config.lua")
    assert errors
