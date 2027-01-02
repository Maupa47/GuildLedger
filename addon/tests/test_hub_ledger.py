"""Amazing Hub, Features/Ledger: the Ledger tab, the bridge to GuildLedger.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_ledger_tab():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_ledger.lua"), HUB) == "ok"


def test_ledger_tab_is_built_in():
    toc = (HUB / "AmazingHub.toc").read_text("utf-8")
    assert toc.rstrip().endswith(
        "Features\\Pack\\PackMigrate.lua\nFeatures\\Pack\\PackTweaks.lua\nFeatures\\Pack\\TableSort.lua\nFeatures\\Roster\\ChatTag.lua\nFeatures\\Loot\\WishImport.lua\nFeatures\\Ledger\\LedgerPanel.lua\nFeatures\\Pack\\SettingsPlus.lua\nFeatures\\Pack\\OfficerSettings.lua\nFeatures\\Pack\\Windows.lua\nFeatures\\Pack\\Links.lua\nFeatures\\Search\\ClearBox.lua\nFeatures\\Crafts\\Materials.lua\nFeatures\\Roster\\Joined.lua\nFeatures\\Search\\SearchBox.lua\nFeatures\\Crafts\\OrderWhisper.lua\nFeatures\\Pack\\WhisperBox.lua\nFeatures\\Now\\NowWidgets.lua\nUI\\Style\\StyleForever.lua\nUI\\Style\\StyleKit.lua\nUI\\Style\\StyleWire.lua\nUI\\Style\\Looks.lua\nUI\\Style\\Ink.lua\nUI\\Style\\SideMenu.lua\nUI\\Style\\Banners.lua\nUI\\Style\\ModernColours.lua\nFeatures\\Compat\\CompatGuard.lua\nFeatures\\Compat\\CompatLadder.lua\nFeatures\\Compat\\CompatLauncher.lua\nFeatures\\Now\\ServerClock.lua\nFeatures\\Raids\\OrgSolver.lua\nFeatures\\Raids\\OrgSeats.lua\nFeatures\\Raids\\Org.lua\nFeatures\\Raids\\OrgAlts.lua\nFeatures\\Raids\\OrgFix.lua\nFeatures\\Raids\\OrgPool.lua\nFeatures\\Raids\\OrgPlan.lua\nFeatures\\Raids\\OrgRecord.lua\nFeatures\\Raids\\OrgOld.lua\nFeatures\\Raids\\OrgStrikes.lua\nFeatures\\Raids\\OrgEdit.lua\nFeatures\\Raids\\OrgSecond.lua\nFeatures\\Raids\\OrgPlanning.lua\nFeatures\\Raids\\OrgDraft.lua\nFeatures\\Raids\\OrgInbox.lua\nFeatures\\Raids\\OrgWeek.lua\nFeatures\\Raids\\NightLoot.lua\nFeatures\\Raids\\NightCard.lua\nFeatures\\Raids\\OrgNight.lua\nFeatures\\Raids\\OrgForm.lua\nFeatures\\Raids\\OrgSteps.lua\nFeatures\\Raids\\OrgPanel.lua\nFeatures\\Loot\\LootPack.lua\nFeatures\\Loot\\LootScreens.lua\nFeatures\\Loot\\LootBids.lua\nFeatures\\Loot\\LootLead.lua\nFeatures\\Loot\\LootAlts.lua\nFeatures\\Loot\\PointsSync.lua\nFeatures\\Loot\\PracticeRoll.lua\nFeatures\\Tour\\Tour.lua\nFeatures\\Tour\\Lessons.lua\nFeatures\\Tour\\StartHere.lua\nFeatures\\Tour\\PageHelp.lua\nFeatures\\Roster\\Guest.lua\nData\\ItemCatalog.lua\nFeatures\\Crafts\\ItemCatalog.lua\nData\\RecipeLearn.lua\nFeatures\\Crafts\\RecipeSkill.lua\nFeatures\\Crafts\\TrainerSeen.lua\nFeatures\\Crafts\\DropSeen.lua\nFeatures\\Loot\\RaidDrops.lua\nFeatures\\Raids\\OrgReport.lua\nData\\ItemSources.lua\nFeatures\\Crafts\\ItemDB.lua\nFeatures\\Crafts\\ItemCard.lua\nFeatures\\Crafts\\DropShare.lua\nFeatures\\Wishes\\Wishes.lua\nFeatures\\Wishes\\Reserves.lua\nFeatures\\Wishes\\WearRules.lua\nFeatures\\Wishes\\GuestWishes.lua\nFeatures\\Loot\\LootReserves.lua\nFeatures\\Loot\\GuestReserves.lua\nFeatures\\Loot\\HandOver.lua\nFeatures\\Loot\\LootDesk.lua\nFeatures\\Wishes\\WishTips.lua\nFeatures\\Wishes\\WishPanel.lua\nFeatures\\Raids\\RaidFixes.lua\nFeatures\\Roster\\Names.lua\nFeatures\\Raids\\OrgUnusual.lua\nFeatures\\Raids\\RaidNews.lua\nFeatures\\Raids\\OrgRemind.lua\nFeatures\\Leadership\\PlayerSetup.lua\nFeatures\\Leadership\\DataPanel.lua\nData\\RaidBuffs.lua\nFeatures\\RaidLead\\Check.lua\nFeatures\\RaidLead\\Window.lua")
