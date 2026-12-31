"""Other addons (docs/dev/archive/compat-instructions.md, phase K1): the globals the pack reads and writes, exactly.

Every file of both addons is compiled by a real Lua 5.1 (lupa) and its bytecode read: SETGLOBAL is a global write,
GETGLOBAL a global read, inside functions too, whether or not that code ever runs in a test. That is stricter than
a trap on _G at run time (which only sees the paths a test happens to run) and needs no fake client.
"""

from __future__ import annotations

import struct
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
HUB = ROOT / "addon" / "AmazingHub"
GL = ROOT / "addon" / "GuildLedger"
GETGLOBAL, SETGLOBAL = 5, 7

# Every global the pack may write. A new one needs a reason here (and an entry in COMPAT_SURFACE.md).
ALLOWED_WRITES = {
    # GuildLedger: its saved data, the read-only bridge and its slash command
    "GuildLedgerDB", "GuildLedgerAPI", "SLASH_GUILDLEDGER1", "SLASH_GUILDLEDGER2",
    # Amazing Hub: the addon table, saved data, data files, slash, key binding texts
    "AmazingHub", "AmazingHubDB", "AmazingHubInbox", "AmazingHubItemCatalog", "AmazingHubRecipeLearn", "AmazingHubItemSources", "AmazingHubRaidBuffs",
    "SLASH_AMAZINGHUB1", "SLASH_AMAZINGHUB2", "BINDING_HEADER_AMAZINGHUB", "BINDING_NAME_AMAZINGHUB_TOGGLE",
    # the developer addon (admin's install only)
    "AmazingHubDevFeatures", "AmazingHubDevKit", "AmazingHubDevLab", "AmazingHubDevDB", "SLASH_AMAZINGHUBORGBENCH1", "SLASH_AMAZINGHUBDB1",
    "AmazingHubDevFix", "SLASH_AMAZINGHUBFIX1",   # the data editor (AmazingHubDev/Fix.lua)
    "AmazingHubDevStyleProbe",   # /amazing style probe (AmazingHubDev/StyleProbe.lua; in the hub until cleanup C4b)
    # the game's addon compartment calls the function the TOC names (Features/Compat/CompatLauncher.lua)
    "AmazingHub_OnAddonCompartmentClick",
}
# Names a careless addon leaves behind as globals: our code must never read them as globals (it would get
# theirs). This is the "foreign-global tolerance" check, done on the compiled code.
HOSTILE = {"UI", "L", "db", "C", "Helpers", "Style", "Utils", "Print", "Debug", "frame", "self", "i", "_", "ns",
           "Compat", "API", "Store", "Core", "SF", "W", "Plus", "Now", "data", "f", "t", "s", "n", "e", "x"}


def _dump(lua, path: Path) -> bytes:
    fn = lua.eval("function(s, n) local f, err = loadstring(s, n); if not f then return nil, err end; return string.dump(f) end")
    out = fn(path.read_bytes(), ("@" + path.name).encode())
    if isinstance(out, tuple):
        assert out[0] is not None, f"{path.name}: {out[1]!r}"
        out = out[0]
    return bytes(out)


class Reader:
    def __init__(self, b: bytes):
        assert b[:4] == b"\x1bLua" and b[4] == 0x51, "not Lua 5.1 bytecode"
        self.b, self.at = b, 12
        self.end = "<" if b[6] == 1 else ">"
        self.si, self.st, self.sn = b[7], b[8], b[10]

    def take(self, n):
        v = self.b[self.at:self.at + n]
        self.at += n
        return v

    def int(self):
        return int.from_bytes(self.take(self.si), "little" if self.end == "<" else "big")

    def size(self):
        return int.from_bytes(self.take(self.st), "little" if self.end == "<" else "big")

    def string(self):
        n = self.size()
        return self.take(n)[:-1].decode("utf-8", "replace") if n else None  # names are ASCII

    def function(self, found):
        self.string()
        self.int(); self.int()
        self.take(4)
        code = [struct.unpack(self.end + "I", self.take(4))[0] for _ in range(self.int())]
        consts = []
        for _ in range(self.int()):
            t = self.take(1)[0]
            if t == 1:
                consts.append(bool(self.take(1)[0]))
            elif t == 3:
                consts.append(self.take(self.sn))
            elif t == 4:
                consts.append(self.string())
            else:
                consts.append(None)
        for _ in range(self.int()):
            self.function(found)
        lines = [self.int() for _ in range(self.int())]
        for _ in range(self.int()):
            self.string(); self.int(); self.int()
        for _ in range(self.int()):
            self.string()
        for pc, ins in enumerate(code):
            op = ins & 0x3F
            if op in (GETGLOBAL, SETGLOBAL):
                name = consts[(ins >> 14) & 0x3FFFF]
                found.append(("set" if op == SETGLOBAL else "get", name, lines[pc] if pc < len(lines) else 0))


def globals_of(lua, path: Path) -> list[tuple[str, str, int]]:
    found = []
    Reader(_dump(lua, path)).function(found)
    return found


def _files():
    out = []
    for folder in (GL, HUB, ROOT / "addon" / "AmazingHubDev"):
        for f in sorted(folder.rglob("*.lua")):
            out.append((f.relative_to(folder.parent).as_posix(), f))
    return out


@pytest.fixture(scope="module")
def table():
    lupa = pytest.importorskip("lupa.lua51")
    lua = lupa.LuaRuntime(encoding=None)   # bytes in and out: the dump is binary
    return {rel: globals_of(lua, f) for rel, f in _files()}


def test_the_pack_writes_only_its_own_globals(table):
    wrong = sorted({f"{rel}:{line} {name}" for rel, found in table.items() if "/Libs/" not in rel
                    for how, name, line in found if how == "set" and name not in ALLOWED_WRITES})
    assert wrong == []


def test_bundled_libraries_write_only_their_own_names(table):
    # _ENV: LibSerialize locks its environment only where `require` exists, which WoW does not have.
    libs = {"LibStub", "ChatThrottleLib", "_ENV"}
    wrong = sorted({f"{rel}:{line} {name}" for rel, found in table.items() if "/Libs/" in rel
                    for how, name, line in found if how == "set" and name not in libs})
    assert wrong == []


def test_no_code_reads_a_name_a_careless_addon_could_leave_behind(table):
    wrong = sorted({f"{rel}:{line} {name}" for rel, found in table.items()
                    for how, name, line in found if how == "get" and name in HOSTILE})
    assert wrong == []


def test_compat_surface_is_current():
    r = subprocess.run([sys.executable, str(ROOT / "tools" / "compat-scan.py"), "--self", "--check"],
                       capture_output=True, text=True)
    assert r.returncode == 0, r.stderr
