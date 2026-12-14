"""Amazing Hub, cleanup C4b: no file of ours wraps or replaces a function another file made.

The whole hub is loaded in TOC order (test_toc_load's loader on toc_stub.lua). Before and after each of our own files
(the TOC's last part) every function reachable from `AmazingHub` (three levels deep) and `SlashCmdList` is noted; one
that was there before the file and is another function after it was wrapped or replaced by that file. Cleanup C4b
moves each such step into the function itself, called by name (Features/<Name>/README.md "Called by other files").
`STILL_WRAPPED` lists what is left while the work runs; it ends empty.
"""

from __future__ import annotations

from pathlib import Path

import pytest

import test_toc_load as T

lupa = pytest.importorskip("lupa.lua51")

HUB = T.ADDONS / "AmazingHub"

# file of ours: functions it still changes after another file made them (empty when cleanup C4b is done)
STILL_WRAPPED: dict[str, set[str]] = {
    "Features/Crafts/ItemCard.lua": {'LootMaster.RefreshRollFrame'},
    "Features/Loot/LootAlts.lua": {'Points.ApplyEntry', 'Points.AwardRaidGroup', 'Points.EarnEntry', 'Points.Get',
        'Points.GetStandings', 'Points.MakeEntry', 'Points.OnRaidEnd', 'Points.OnSync', 'Points.Room',
        'Points.WeeklyEarned'},
    "Features/Loot/LootPack.lua": {'BaseLootSystem', 'CoreManager.Initialize', 'LootMaster.ActiveCore',
        'LootMaster.AwardLoot', 'LootMaster.GetCfg', 'LootMaster.InterestFor', 'LootMaster.LootPool',
        'LootMaster.OnLootOpened', 'LootMaster.PrioListFor', 'LootMaster.RegisterRollNow',
        'LootMaster.ResolvePrioList', 'LootMaster.ResolveWishlistCouncil', 'LootMaster.RollFromBagClick',
        'LootRule.AnswerFor', 'LootRule.ExceptionFor', 'LootRule.For', 'LootRule.Night', 'LootSystemsHere',
        'Points.ActiveCore', 'Points.ChargeEntry', 'Points.GetDB', 'Points.PoolOf', 'Points.PriceOf',
        'ShowWishlistFrame', 'SlashCmdList.AMAZINGHUB', 'SoftRes.GetInRaidReserves', 'SoftRes.GetReserves',
        'Wishlist.GetItemInterest', 'Wishlist.ListFor'},
    "Features/Loot/LootScreens.lua": {'BuildLootAccounts', 'DefaultLootScope', 'LootMaster.BlockedLine',
        'LootMaster.BuildLootTable', 'LootMaster.RefreshRollFrame', 'Points.OnRaidEnd', 'RefreshLootRuleTab'},
    "Features/Now/NowWidgets.lua": {'CreateNowPanel'},
    "Features/Now/ServerClock.lua": {'UI.GetMainWindow'},
    "Features/Raids/Org.lua": {'CommSystem._Answer', 'DataCollector.GetBroadcastData',
        'DataCollector.StoreReceivedData'},
    "Features/Raids/OrgNight.lua": {'CompanionImport.CanInvite'},
    "Features/Raids/OrgPlan.lua": {'Calendar.GetUpcoming'},
    "Features/Raids/RaidFixes.lua": {'Compat.TooltipItem', 'Compat.TooltipSpell', 'Compat.TooltipUnit',
        'LootMaster.OnTradeAcceptUpdate', 'LootMaster.OnTradeShow'},
    "Features/Roster/ChatTag.lua": {'ChatTweaks._BuildPrefix'},
    "Features/Roster/Guest.lua": {'CommSystem.HandleBroadcast', 'Compat.AllowedOutbound', 'IsGuildButtonHijacked',
        'IsOfficer', 'LootHidden', 'MaybeShowOnboarding', 'OpenGuildFinder', 'Org.DB', 'Org.FindMember',
        'Org.Outgoing', 'Org.Save', 'Org.SetGuest', 'Org.StatusLine', 'Org.Withdraw', 'OrgPlan.Answer',
        'OrgPlan.Publish', 'PackTour.MaybeStart', 'PackTour.Start', 'Points.ApplyEntry', 'RaidSubsHidden',
        'ShowOnboarding', 'ToggleRoster', 'UI.AllFeatures', 'UI.GetMainWindow', 'UI.IsFeatureAllowed'},
    "Features/Roster/Joined.lua": {'MemberHistory.JoinedAt'},
    "Features/Roster/Names.lua": {'Compat.UnitIdentity', 'LootMaster.BuildLootTable', 'LootMaster.EnterAnswer',
        'LootMaster.Standing', 'LootPack.Owner', 'Points.AwardRow', 'Points.Get', 'Points.GetStandings',
        'Points.OnSync'},
}


def _ours() -> list[str]:
    lines, mine = [], False
    for line in (HUB / "AmazingHub.toc").read_text("utf-8").splitlines():
        if line.startswith("#") and "our own files" in line:
            mine = True
        elif mine and line.strip().endswith(".lua") and not line.startswith("#"):
            lines.append(line.strip().replace("\\", "/"))
    return lines


def wrapped_by_our_files() -> dict[str, set[str]]:
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    run = lua.execute("""
        local loadfile, traceback = loadfile, debug.traceback
        return function(path, addon, ns)
            local chunk, err = loadfile(path)
            if not chunk then return err end
            local ok, trace = xpcall(function() chunk(addon, ns) end, function(m) return traceback(tostring(m), 2) end)
            if not ok then return trace end
        end""")
    lua.execute(T.STUB.read_text("utf-8"))
    snap = lua.execute("""
        local seen
        local function walk(t, path, out, depth)
            if type(t) ~= "table" or seen[t] then return end
            seen[t] = true
            for k, v in pairs(t) do
                if type(k) == "string" then
                    if type(v) == "function" then out[path .. "." .. k] = v
                    elseif type(v) == "table" and depth < 3 then walk(v, path .. "." .. k, out, depth + 1) end
                end
            end
        end
        return function()
            seen = {}
            local out = {}
            if AmazingHub then walk(AmazingHub, "AmazingHub", out, 1) end
            if SlashCmdList then for k, v in pairs(SlashCmdList) do out["SlashCmdList." .. k] = v end end
            return out
        end""")
    changed_since = lua.execute("""
        return function(snap, before)
            local now, out = snap(), {}
            for k, v in pairs(before) do
                if now[k] ~= nil and not rawequal(now[k], v) then out[#out + 1] = k end
            end
            return out
        end""")
    ours = set(_ours())
    assert len(ours) > 40, "the TOC's part of our own files was not found"
    ns = lua.table()
    found: dict[str, set[str]] = {}
    errors = []
    for path in T.toc_files("AmazingHub"):
        rel = path.relative_to(HUB).as_posix()
        before = snap() if rel in ours else None
        err = run(path.as_posix(), "AmazingHub", ns)
        if err:
            errors.append(f"{rel}: {err}")
        if before is not None:
            changed = {n.replace("AmazingHub.", "", 1) for n in changed_since(snap, before).values()}
            if changed:
                found[rel] = changed
    assert errors == []
    return found


def test_our_files_wrap_no_function_of_another_file():
    """A step of ours runs inside the function, called by name and guarded by `if AmazingHub.<Name> then` (the
    original hub's checks load files without ours); never by keeping the function in a local and defining it again."""
    assert wrapped_by_our_files() == STILL_WRAPPED
