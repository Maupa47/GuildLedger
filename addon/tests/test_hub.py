"""Amazing Hub (addon/AmazingHub, our own code since cleanup C2, based on GuildOS 1.40.0): the hub as a whole
(defaults, version, TOC, lint list, compiles, removed features, the developer addon) and GuildOS's own checks
(EXPECTED_FAIL, DEV_ONLY). The helpers the other test_hub_*.py files import live here. The chat guard is in
test_hub_guard.py, each feature in test_hub_<feature>.py (cleanup C4a). How the hub differs from GuildOS:
docs/dev/archive/HUB_PATCHES.md."""

from __future__ import annotations

import glob
import os
import re
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
HUB = ROOT / "addon" / "AmazingHub"
CHECKS = Path(__file__).resolve().parent / "hub-checks"  # GuildOS's own checks and fixtures, never packed

# GuildOS's own checks (addon/tests/hub-checks) that fail on purpose in the hub, and why. Anything else failing is a
# regression. (Baseline at the pinned commit: compat-core and retail-stats fail there too.)
EXPECTED_FAIL = {
    "groups-panel.lua": "whispers open the hub's own whisper box, not the chat box (0.9.2, /ginvite taint)",
    "settings-panel.lua": "the Getting started button starts the guided tour instead of the old intro (0.9.2)",
    "client-detection.lua": "web is off until tested",
    "launch-flags.lua": "founding is off until tested",
    "dashboard-countdown.lua": "recruitment card hidden (module off)",
    "dashboard-recruit.lua": "recruitment module off by default",
    "startup-isolation.lua": "recruitment module off: its officer stage never starts",
    "guild-chat.lua": "GuildLedger keeps the guild chat",
    "secret-values.lua": "stops at GuildChat:Initialize (off); passes with it on",
    "window-shell.lua": "slash commands renamed to /amazing, /amazinghub",
    "no-brutus.lua": "needs `git ls-files` of the folder (fails until committed)",
    "compat-core.lua": "fails upstream too (needs a luajit CLI)",
    "retail-stats.lua": "fails upstream too",
    # 1.40.0 (HUB_AUDIT section 10)
    "alt-sync.lua": "our own versions decide who is a legacy alt client (LEGACY_ALT_MAX 0.6.99)",
    "dashboard-layout.lua": "recruitment card hidden (module off)",
    "roster-table.lua": "Trials is off (it belongs to recruitment)",
    "lfg-board.lua": "group lines in guild chat start off (decision 7)",
    "addon-reminder.lua": "whisper to a non-member is blocked",
    "site-night.lua": "whisper to a non-member is blocked",
    "whisper-not-found.lua": "whisper to a non-member is blocked",
    "whisper-queue.lua": "whisper to a non-member is blocked",
    # 0.9.0 (admin, 2026-12-04)
    "crafts-tab.lua": "craft orders have no materials step and no trade (docs/dev/archive/HUB_PATCHES.md section 12)",
    "roster-columns.lua": "rank is a default column of the member list (section 13)",
}

# Checks of the tools that act for the player (decision 7): hidden in the CurseForge pack, shown with the
# AmazingHubDev addon. Each must fail without it (the gate holds) and pass with it (the tool still works).
DEV_ONLY = {"discipline.lua", "groups-panel.lua", "groups.lua", "guild-bank-panel.lua", "guild-bank.lua",
            "mod-alerts-ui.lua", "mod-alerts.lua", "mod-away.lua", "mod-flood.lua", "newcomer.lua"}


def _luajit():
    return pytest.importorskip("lupa.luajit21")


def _run_lua(lj, path: Path, addon: Path, dev: bool = False) -> str:
    L = lj.LuaRuntime(unpack_returned_tuples=True)
    if dev:
        L.execute("AmazingHubDevFeatures = true")  # what addon/AmazingHubDev sets
    L.execute('os.exit = function(c) error("__EXIT__" .. tostring(c), 0) end; io.write = function() end;'
              ' print = function() end; io.stderr = { write = function() end }')
    L.globals().ADDON = str(addon).replace("\\", "/")
    try:
        L.execute(f"dofile([[{path.as_posix()}]])")
        return "ok"
    except Exception as e:  # lupa.LuaError
        msg = str(e)
        return "ok" if ("__EXIT__0" in msg or "__EXIT__true" in msg) else msg.splitlines()[0][:200]


def test_messages_of_removed_features_are_dropped():
    """Cleanup C3 step 3 item 4: a message of a removed feature, sent by a client of the last release, is dropped
    without an error, nothing saved and nothing sent back (hub_removed.lua; C3 step 3b: the founding; 3c: the
    alliance, its four sync kinds and its mesh prefix; 3d: the recruiting network, its four CommSystem codes and
    its two mesh prefixes; 3e: the hub's own guild map, its CommSystem code MP; 3f: the presence mesh, whose
    prefixes no file names any more and the hub's addon-message listeners drop)."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_removed.lua"), HUB) == "ok"


def test_luacheck_lints_exactly_our_own_hub_files():
    """.luacheckrc lists our own hub files one by one (HUB_OURS; they share Features/ and UI/ with upstream's files).
    The list is the TOC's "our own files" part (its Lua files but the generated Data\\ ones, in load order), so a new
    file of ours is linted too."""
    toc = (HUB / "AmazingHub.toc").read_text("utf-8").split("# Amazing Forever Guild Pack (our own files)\n", 1)[1]
    ours = [line[:-4].replace("\\", "/") for line in toc.splitlines()
            if line.endswith(".lua") and not line.startswith("Data\\")]
    rc = (ROOT / ".luacheckrc").read_text("utf-8")
    listed = re.findall(r'"([A-Za-z/]+)"', re.search(r"local HUB_OURS = \{(.*?)\}", rc, re.S).group(1))
    assert len(ours) >= 47 and listed == ours   # 47 since cleanup C4b, Style (StyleProbe went to AmazingHubDev)
    assert '"addon/AmazingHub/" .. name .. ".lua"' in rc


def test_no_upstream_names_left():
    """In game nothing says GuildOS or Chehul (admin's decision 2026-11-14). The MIT notice stays in LICENSE
    and the TOC's X-Upstream line (neither is shown in game) and in THIRD_PARTY.md. The names are the retired
    script's OLD_NAMES (docs/dev/archive/HUB_PATCHES.md part B), the two-colour logo included."""
    old = re.compile(r"guild[ -]?os|guild\|r \|c[0-9a-f]{8}os\|r|chehul|danielcosta|amazing\.me|(?<![\w/])/gos\b", re.I)
    hits = []
    for f in HUB.rglob("*"):
        if not f.is_file() or f.name == "LICENSE" or f.suffix.lower() in {".tga", ".ttf", ".blp", ".png", ".ogg"}:
            continue
        for n, line in enumerate(f.read_text("utf-8", errors="replace").splitlines(), 1):
            if old.search(line) and not line.startswith("## X-Upstream:"):
                hits.append(f"{f.relative_to(HUB)}:{n}")
    assert hits == []


def test_upstream_checks(monkeypatch):
    lj = _luajit()
    monkeypatch.chdir(CHECKS.parent)  # short chunk names (hub-checks/x.lua:12) in what a check says
    failed, passed = {}, 0
    for f in sorted(glob.glob("hub-checks/*.lua")):
        src = open(f, "rb").read().replace(b"hub-checks", b"")  # the folder's name is not a sign of a check
        if b"checks" not in src and b"check(" not in src:
            continue
        name = os.path.basename(f)
        res = _run_lua(lj, Path(f), HUB)
        if name in DEV_ONLY:
            assert res != "ok", f"{name} passes without the developer addon: its gate is gone"
            res = _run_lua(lj, Path(f), HUB, dev=True)
        if res == "ok":
            passed += 1
        else:
            failed[name] = res
    unexpected = {k: v for k, v in failed.items() if k not in EXPECTED_FAIL}
    assert not unexpected, f"new failures in GuildOS's checks: {unexpected}"
    assert passed >= 100, f"only {passed} upstream checks passed"


def _code(path: Path) -> str:
    return "\n".join(l for l in path.read_text("utf-8").split("\n") if not l.lstrip().startswith("--"))


def test_defaults_and_names():
    core = (HUB / "Core" / "Core.lua").read_text("utf-8")
    assert "local OFF_UNTIL_TESTED = { alliance = true, recruitment = true, web = true, founding = true }" in core
    for k in ("consumableChecker", "recruitment"):
        assert re.search(rf"\n\s+{k} = false,", core), k
    assert re.search(r"\n\s+lootMaster = true,", core), "Loot Master on since 0.9.0 (loot-instructions L1)"
    toc = (HUB / "AmazingHub.toc").read_text("utf-8")
    assert "## Interface: 16001\n" in toc and "## SavedVariables: AmazingHubDB\n" in toc
    assert "## OptionalDeps: GuildLedger, AmazingHubDev\n" in toc
    # the whole header as the retired script wrote it (docs/dev/archive/HUB_PATCHES.md part E); only Version moves
    head = [line for line in toc.split("\n\n", 1)[0].splitlines() if not line.startswith("## Version:")]
    assert head == [
        "## Interface: 16001",
        "## Title: |cffFFD700Amazing Hub|r |cff888888(Amazing Forever Guild Pack)|r",
        "## Notes: Guild window for the Amazing guild: roster, professions and recipes, calendar, guild members on the map.",
        "## Author: Maupa",
        "## SavedVariables: AmazingHubDB",
        "## DefaultState: enabled",
        "## IconTexture: Interface\\AddOns\\AmazingHub\\Media\\minimap-logo",
        "## AddonCompartmentFunc: AmazingHub_OnAddonCompartmentClick",
        "## OptionalDeps: GuildLedger, AmazingHubDev",
        "## X-License: MIT",
        "## X-Category: Guild",
        "## X-Upstream: GuildOS 1.40.0 (1f9fa9d) https://github.com/danielcosta42/GuildOS",
    ]
    cmds = (HUB / "Core" / "Commands.lua").read_text("utf-8")
    assert 'SLASH_AMAZINGHUB1 = "/amazing"' in cmds and 'SLASH_AMAZINGHUB2 = "/amazinghub"' in cmds
    # every file the TOC loads exists
    for line in toc.splitlines():
        if line and not line.startswith("#"):
            assert (HUB / line.replace("\\", "/")).is_file(), line


def test_one_version_for_the_whole_pack():
    """The pack has one version number, written in four places (docs/addon/CURSEFORGE.md "Publish a new version")."""
    def meta(path: Path) -> str:
        return re.search(r"^## Version:\s*(\S+)\s*$", path.read_text("utf-8"), re.M).group(1)

    def lua(path: Path, rx: str) -> str:
        return re.search(rx, path.read_text("utf-8"), re.M).group(1)

    gl = ROOT / "addon" / "GuildLedger"
    found = {
        "AmazingHub.toc": meta(HUB / "AmazingHub.toc"),
        "AmazingHub Core/Config.lua": lua(HUB / "Core" / "Config.lua", r'^AmazingHub\.VERSION\s*=\s*"([^"]+)"'),
        "GuildLedger.toc": meta(gl / "GuildLedger.toc"),
        "GuildLedger Store.lua": lua(gl / "Store.lua", r'^S\.VERSION\s*=\s*"([^"]+)"'),
    }
    assert len(set(found.values())) == 1, found
    assert re.fullmatch(r"\d+\.\d+\.\d+", found["AmazingHub.toc"]), found


def test_developer_addon_is_linked_locally_but_never_packed():
    dev = ROOT / "addon" / "AmazingHubDev"
    assert (dev / "AmazingHubDev.toc").is_file() and "AmazingHubDevFeatures = true" in (dev / "Dev.lua").read_text("utf-8")
    pack = (ROOT / "tools" / "package-collector.ps1").read_text("utf-8")
    assert "AmazingHubDev" not in pack and 'Join-Path $root "addon\\AmazingHub")' in pack
    assert '"Features") -Recurse -File -Filter "README.md" | Remove-Item' in pack  # the feature notes stay out of the zip
    assert "Get-ChildItem -Path $repoAddons -Directory" in (ROOT / "tools" / "install.ps1").read_text("utf-8")
    gated = [f for f in HUB.rglob("*.lua") if "AmazingHubDevFeatures" in f.read_text("utf-8")]
    assert len(gated) >= 12, [g.name for g in gated]


def test_generated_art_is_what_the_script_makes(tmp_path):
    """The .tga files are build output of tools/make-hub-art.py (into addon/AmazingHub/Media): 32-bit, power-of-two."""
    import struct
    for name, size in (("parchment", (512, 512)), ("leather", (512, 128)), ("piece-card", (128, 128)),
                       ("piece-card-hover", (128, 128)), ("piece-card-selected", (128, 128)), ("piece-well", (128, 128)),
                       ("piece-button", (64, 32)), ("piece-button-hover", (64, 32)), ("piece-button-pressed", (64, 32)),
                       ("piece-button-disabled", (64, 32)), ("piece-bar", (128, 32))):
        src = HUB / "Media" / f"{name}.tga"
        head = struct.unpack("<BBBHHBHHHHBB", src.read_bytes()[:18])
        assert head[2] == 2 and (head[8], head[9]) == size and head[10] == 32


def test_every_hub_file_compiles():
    """A patch can push a long upstream function over Lua's limits (200 locals): every file must still compile."""
    lua = _luajit().LuaRuntime()
    compile_ = lua.eval("function(s, n) local fn, err = loadstring(s, n); return err end")
    files = list(HUB.rglob("*.lua"))
    files += list((HUB.parent / "AmazingHubDev").glob("*.lua"))
    assert len(files) > 150
    for f in files:
        assert compile_(f.read_text("utf-8"), "@" + f.name) is None, f.name


def test_no_global_functions_with_generic_names():
    """Other addons (2026-11-30): a global `function X(` with a generic name clashes with any addon that has one too."""
    import re
    rx = re.compile(r"^function ([A-Za-z_][A-Za-z0-9_]*)\(", re.M)
    found = []
    for f in list(HUB.rglob("*.lua")) + list((HUB.parent / "GuildLedger").glob("*.lua")):
        rel = f.relative_to(HUB.parent).as_posix()
        if "/Libs/" in rel:
            continue
        text = f.read_text("utf-8")
        for name in rx.findall(text):
            declared = re.search(r"^local [A-Za-z_, ]*\b" + name + r"\b", text, re.M)
            if not declared and not name.startswith(("AmazingHub", "GuildLedger")):
                found.append(f"{rel}: {name}")
    assert found == []


def test_the_data_editor():
    """AmazingHubDev/Fix.lua: the admin's editor changes fields, books points, cancels orders, forgets drops."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_fix.lua"), HUB) == "ok"


