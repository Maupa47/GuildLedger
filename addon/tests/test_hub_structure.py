"""The hub's layout stays as cleanup C4 left it (cleanup C6): every loaded file in its place, no new giant file."""
from __future__ import annotations

import re

from test_hub import HUB

# Hub Lua files above 800 lines on 2026-12-14 (lines then). They may stay as they are (cleanup question C: the large
# files stay whole); a NEW file above 800 lines fails: split it by feature or step instead.
MAX_LINES = 800
LARGE_ALLOWED = {
    "Core/Commands.lua",  # 885
    "Core/CommSystem.lua",  # 944
    "Core/Compat.lua",  # 2715
    "Core/Core.lua",  # 1561
    "Core/DataCollector.lua",  # 819
    "Core/Utils.lua",  # 1382
    "Features/Bank/GuildBank.lua",  # 1760
    "Features/Bank/GuildBankPanel.lua",  # 1731
    "Features/Crafts/CraftOrders.lua",  # 919
    "Features/Crafts/CraftOrdersPanel.lua",  # 1137
    "Features/Crafts/RecipeTracker.lua",  # 841
    "Features/Groups/Groups.lua",  # 821
    "Features/Groups/GroupsPanel.lua",  # 1611
    "Features/Groups/LFGBoard.lua",  # 811
    "Features/Guild/CommunityPanel.lua",  # 996
    "Features/Leadership/ManagementPanel.lua",  # 1246
    "Features/Leadership/ModAlerts.lua",  # 824
    "Features/Loot/LootMaster.lua",  # 4302
    "Features/Loot/LootRule.lua",  # 2056
    "Features/Loot/LootWindow.lua",  # 1352
    "Features/Loot/Points.lua",  # 1633
    "Features/Raids/Calendar.lua",  # 1642
    "Features/Raids/CalendarPanel.lua",  # 890
    "Features/Raids/CoreManager.lua",  # 2307
    "Features/Raids/CorePanel.lua",  # 1011
    "Features/Raids/Org.lua",  # 1096
    "Features/Raids/OrgPlan.lua",  # 903
    "Features/Raids/RaidTracker.lua",  # 1528
    "Features/Roster/MemberDetail.lua",  # 1818
    "Features/Roster/RosterFrame.lua",  # 2761
    "Features/Web/CompanionExport.lua",  # 1237
    "Features/Web/CompanionImport.lua",  # 1884
    "Features/Web/WebPanel.lua",  # 917
    "UI/FeaturePanels.lua",  # 2684
    "UI/Helpers.lua",  # 1369
    "UI/SettingsPanel.lua",  # 1185
    "UI/Window.lua",  # 846
}
NOT_OURS_TO_SIZE = ("Libs/", "Data/", "Locales/")  # third-party, generated, translations

# Where a file the TOC loads may lie. Inbox.lua stays at the top: the companion writes it there.
PLACES = re.compile(r"^(Core|UI|Data|Libs|Locales)/|^Features/[A-Z][A-Za-z]*/")
TOP_LEVEL_ALLOWED = {"Inbox.lua"}


def _sizes() -> dict[str, int]:
    """Every hub Lua file but NOT_OURS_TO_SIZE, with its line count (CRLF and LF alike)."""
    out = {}
    for f in HUB.rglob("*.lua"):
        rel = f.relative_to(HUB).as_posix()
        if not rel.startswith(NOT_OURS_TO_SIZE):
            out[rel] = len(f.read_bytes().splitlines())
    return out


def test_no_new_hub_file_above_800_lines():
    sizes = _sizes()
    assert len(sizes) > 150
    new = sorted(f"{f} ({n} lines)" for f, n in sizes.items() if n > MAX_LINES and f not in LARGE_ALLOWED)
    assert not new, f"above {MAX_LINES} lines and not on LARGE_ALLOWED: {new}. Split it by feature or step."


def test_the_allow_list_has_no_stale_entry():
    """A file that was split, moved or shrank leaves the list, so the list only ever gets shorter."""
    sizes = _sizes()
    stale = sorted(f for f in LARGE_ALLOWED if sizes.get(f, 0) <= MAX_LINES)
    assert not stale, f"remove from LARGE_ALLOWED (gone or now at most {MAX_LINES} lines): {stale}"


def test_every_file_the_toc_loads_lies_in_its_place():
    loaded = [ln.strip().replace("\\", "/") for ln in (HUB / "AmazingHub.toc").read_text("utf-8").splitlines()
              if ln.strip() and not ln.startswith("#")]
    assert len(loaded) > 150
    wrong = [f for f in loaded if not PLACES.match(f) and f not in TOP_LEVEL_ALLOWED]
    assert not wrong, f"the TOC loads files outside Core/, UI/, Features/<Name>/, Data/, Libs/, Locales/: {wrong}"
    assert all((HUB / f).is_file() for f in loaded)
