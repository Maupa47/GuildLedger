"""Amazing Hub, Features/Pack: the pack's settings and tweaks, windows, links, the whisper box, table sorting.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

import re
from pathlib import Path

from test_hub import HUB, _code, _luajit, _run_lua


def test_settings_sections_and_world_map():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_settings.lua"), HUB) == "ok"


def test_pack_steps_through_the_real_functions():
    """Cleanup C4b step 3: what Pack adds to other files' functions (chat kept quiet, clicks and commands count,
    popups and the window in front, the chat defaults, the short tag, officers 0-3, Settings sections), checked on
    the whole hub loaded in TOC order, whether Pack wraps those functions or they call Pack."""
    from test_toc_load import load

    lua, errors = load("AmazingHub")
    assert errors == []
    assert lua.execute(Path(__file__).with_name("hub_pack_hooks.lua").read_text("utf-8")) == "ok"


def test_officer_settings_page():
    """Settings > Officers: every officer setting is on it, saved by the setters of the screens it came from."""
    from test_toc_load import load

    lua, errors = load("AmazingHub")
    assert errors == []
    frames = Path(__file__).with_name("hub_pack_hooks.lua").read_text("utf-8").split("local A, UI =")[0]
    checks = Path(__file__).with_name("hub_officer_settings.lua").read_text("utf-8")
    assert lua.execute(frames + "\n" + checks) == "ok"


def wrappers_in(feature: str) -> list[str]:
    """What the files of Features/<feature> wrap or replace in other files (cleanup C4b). A file that keeps a function
    in a local and then defines it again is a wrapper, and one that defines a function another file defines replaces
    it: put the step into that function instead. Used by the Pack, Search and Tour tests."""
    found = []
    for path in sorted((HUB / "Features" / feature).glob("*.lua")):
        text = _code(path)
        for m in re.finditer(r"^\s*local\s+\w+\s*=\s*([\w.]+)\.([A-Z]\w*)\s*$", text, re.M):
            owner, name = re.escape(m.group(1)), re.escape(m.group(2))
            again = rf"^\s*(function\s+{owner}[.:]{name}\s*\(|{owner}\.{name}\s*=)"
            if re.search(again, text[m.end():], re.M):
                found.append(f"{path.name}: {m.group(1)}.{m.group(2)}")
        for m in re.finditer(r"^\s*(function\s+UI[.:]\w+|UI\.\w+\s*=|UI\[[^]]+\]\s*=|SlashCmdList[.\[]\S*\s*=|"
                             r"hooksecurefunc\(\s*(?:AmazingHub|UI)\b)", text, re.M):
            found.append(f"{path.name}: {m.group(1)}")
        # replaced outright: a function of AmazingHub that another hub file defines too
        for m in re.finditer(r"^\s*(?:function\s+AmazingHub[.:](\w+)\s*\(|AmazingHub\.(\w+)\s*=\s*function)", text, re.M):
            name = m.group(1) or m.group(2)
            own = re.compile(rf"^\s*(?:function\s+AmazingHub[.:]{name}\s*\(|AmazingHub\.{name}\s*=\s*function)", re.M)
            for other in HUB.rglob("*.lua"):
                rel = other.relative_to(HUB).as_posix()
                if rel.startswith((f"Features/{feature}/", "Libs/", "Locales/", "Data/")):
                    continue
                if own.search(_code(other)):
                    found.append(f"{path.name}: AmazingHub.{name} (also {rel})")
    return found


def test_pack_wraps_no_function_of_another_file():
    """Cleanup C4b step 3: the functions call Pack's steps by name (ChatQuiet, UserActed, PackWindows.Front/Scan,
    PackChatDefaults, PackShortTag, PackOfficersToThree, PackOpenWhisper, SettingsPlus.Extend)."""
    assert wrappers_in("Pack") == []


def test_table_sort_flips_and_keeps_the_table_order_until_a_heading_is_clicked():
    lj = _luajit()
    lua = lj.LuaRuntime()
    lua.execute("""
        local settings = {}
        AmazingHub = { GetSetting = function(_, k) return settings[k] end, SetSetting = function(_, k, v) settings[k] = v end }
        function CreateFrame()
            return { SetPoint = function() end, SetScript = function(self, what, fn) self[what] = fn end }
        end
    """)
    lua.execute((HUB / "Features/Pack/TableSort.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local T = AmazingHub.TableSort
        local function names(l) local o = {} for i, r in ipairs(l) do o[i] = r.name end return table.concat(o, ",") end
        local function rows() return { { name = "Cora", current = 5 }, { name = "alia", current = 50 },
            { name = "Bram" }, { name = "Dax", current = 50 } } end
        local res = {}
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- nothing chosen: as given
        local fs = { text = "", GetParent = function() return {} end, SetText = function(self, t) self.text = t end,
            GetTextColor = function() return 0.5, 0.5, 0.5 end, SetTextColor = function(self, r) self.r = r end }
        local redraws = 0
        T.Header(fs, "dkp", "current", "CURRENT", function() redraws = redraws + 1 end, true)
        fs.amzSortButton.OnClick()
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- largest first, empty last, ties stable
        fs.amzSortButton.OnClick()
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- flipped
        T.Toggle("dkp", "name")
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- text, case-insensitive
        T.Header(fs, "dkp", "name", "MEMBER", function() end)
        res[#res + 1] = tostring(redraws) .. "|" .. fs.text
        return table.concat(res, " ; ")
    end)()""")
    assert out.split(" ; ") == [
        "Cora,alia,Bram,Dax",
        "alia,Dax,Cora,Bram",
        "Cora,alia,Dax,Bram",
        "alia,Bram,Cora,Dax",
        "2|MEMBER |TInterface\\BUTTONS\\Arrow-Up-Up:12:12|t",
    ]


def test_recipes_start_sorted_by_skill_and_one_click_turns_them_to_the_highest_first():
    """The real Crafts tab: the SKILL heading's arrow, its click, and the list back at its top."""
    import sys
    sys.path.insert(0, str(HUB.parents[1] / "tools" / "ui-preview"))
    import hub
    probe = """
        local p = AmazingHub.craftsTab.panel
        local function look(what)
            local skills, known = {}, true
            for _, r in ipairs(p.state.results) do
                local s = AmazingHub.RecipeSkill.Learn(r)
                if s then assert(known, "a recipe without a skill stands before one with it") skills[#skills + 1] = s
                else known = false end
            end
            local up, down = skills[1] < skills[#skills], skills[1] > skills[#skills]
            for i = 2, #skills do
                if skills[i] < skills[i - 1] then up = false elseif skills[i] > skills[i - 1] then down = false end
            end
            DEFAULT_CHAT_FRAME:AddMessage("SORT " .. what .. " " .. (up and "up" or down and "down" or "mixed"))
        end
        local heading
        for _, h in pairs(p.headerCells) do if (h:GetText() or ""):find("^SKILL") then heading = h end end
        look("start")
        AmazingHubProfessionsScroll.offset = 30
        heading.amzSortButton:GetScript("OnClick")(heading.amzSortButton)
        look("click")
        DEFAULT_CHAT_FRAME:AddMessage("SORT offset " .. FauxScrollFrame_GetOffset(AmazingHubProfessionsScroll))
        heading.amzSortButton:GetScript("OnClick")(heading.amzSortButton)
        look("again")
    """
    scene = hub.render_scene(hub.Options(tab="recipes", after=[probe]))
    assert not scene.errors
    said = [line.split("SORT ")[1] for line in scene.chat if "SORT " in line]
    assert said == ["start up", "click down", "offset 0", "again up"]


def test_saved_data_without_realm_is_copied_to_the_realm_key_once():
    """0.6 saved under "<guild>-" since Forever's 21/11 patch; 0.7 opens "<guild>-<realm>" (HUB_AUDIT 10.5)."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = {}
        function time() return 1790000000 end
        AmazingHubDB = {
          ["Amazing-"] = { settings = { uiScale = 1.1, newOnly = true },
            members = { ["Testa Wanderer"] = { level = 25, note = "new" }, ["Neu Ling"] = { level = 3 } },
            lootHistory = { { item = 1, who = "Testa Wanderer", t = 5 }, { item = 2, who = "Neu Ling", t = 9 } } },
          ["Amazing-Realm"] = { settings = { uiScale = 1.0, oldOnly = true },
            members = { ["Testa Wanderer-Realm"] = { level = 20, class = "MAGE" } },
            lootHistory = { { t = 5, who = "Testa Wanderer", item = 1 } } },
          ["Other-"] = { settings = { uiScale = 0.9 } },
        }
    """)
    lua.execute((HUB / "Features/Pack/PackMigrate.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local M, db = AmazingHub.PackMigrate, AmazingHubDB
        local r = { M:MergeRealmless("Amazing-Realm", "Realm") }
        local g = db["Amazing-Realm"]
        local w = g.members["Testa Wanderer-Realm"]
        r[#r + 1] = table.concat({ g.settings.uiScale, tostring(g.settings.oldOnly), tostring(g.settings.newOnly) }, ",")
        r[#r + 1] = table.concat({ w.level, w.class, w.note, tostring(g.members["Neu Ling-Realm"] ~= nil),
            tostring(g.members["Testa Wanderer"] == nil) }, ",")
        r[#r + 1] = tostring(#g.lootHistory) .. "," .. g.lootHistory[2].item
        r[#r + 1] = tostring(db["Amazing-"] ~= nil) .. "," .. tostring(db._packRealmMerged["Amazing-"])
        g.settings.uiScale = 1.2
        r[#r + 1] = M:MergeRealmless("Amazing-Realm", "Realm") .. "," .. g.settings.uiScale
        r[#r + 1] = M:MergeRealmless("Other-Realm", "Realm") .. "," .. db["Other-Realm"].settings.uiScale
        r[#r + 1] = M:MergeRealmless("Amazing-", "") .. "," .. M:MergeRealmless("Nobody-Realm", "Realm")
        return table.concat(r, " ; ")
    end)()""")
    assert out.split(" ; ") == [
        "merged",
        "1.1,true,true",            # both have it: the realmless (newer) value wins; nothing is lost
        "25,MAGE,new,true,true",    # member keys get the realm; fields merge
        "2,2",                      # the list gets only the entry it lacked (same entry, other key order)
        "true,1790000000",          # nothing deleted; done once
        "done before,1.2",          # a second login changes nothing
        "copied,0.9",               # no realm key yet: a copy
        "none,none",                # no realm known; nothing saved without the realm
    ]


def _frame_lua():
    return """
        local function frame(shown)
            local f = { shown = shown, raised = 0, top = false, hooks = {} }
            function f:SetToplevel(v) self.top = v end
            function f:Raise() self.raised = self.raised + 1 end
            function f:IsShown() return self.shown end
            function f:Show() self.shown = true; for _, h in ipairs(self.hooks) do h(self) end end
            function f:Hide() self.shown = false end
            function f:SetShown(v) if v then self:Show() else self:Hide() end end
            function f:HookScript(_, h) self.hooks[#self.hooks + 1] = h end
            return f
        end
        NEW_FRAME = frame
    """


def test_hub_windows_come_to_the_front_and_reopen_whole():
    """H1 (W11): Features/Pack/Windows.lua. How UI:StylePopup and UI:ToggleMain use it (H5 too):
    test_pack_steps_through_the_real_functions."""
    lua = _luajit().LuaRuntime()
    lua.execute(_frame_lua())
    lua.execute("""
        clicks, timers = nil, {}
        function CreateFrame() return { SetScript = function(_, _, fn) clicks = fn end } end
        AmazingHub = { db = { settings = {} },
            Compat = { RegisterEvent = function() end, After = function(_, fn) timers[#timers + 1] = fn end } }
        main = NEW_FRAME(true)
        AmazingHub.RosterFrame = main
    """)
    lua.execute((HUB / "Features/Pack/Windows.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local W, r = AmazingHub.PackWindows, {}
        local p = NEW_FRAME(true)
        r[#r + 1] = tostring(W.Front(p) and p.top and p.raised == 1)    -- top-level, in front
        p:Hide(); p:Show()
        r[#r + 1] = tostring(p.raised == 2)                              -- in front again when shown
        r[#r + 1] = tostring(W.Front(p) == false and p.raised == 2)      -- once per frame
        W.Scan()
        r[#r + 1] = tostring(main.top == true)                           -- the main window too
        AmazingHubWishlistFrame = NEW_FRAME(true)                        -- made later by a click
        clicks(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(AmazingHubWishlistFrame.top and AmazingHubWishlistFrame.raised == 1)
        clicks(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(AmazingHubWishlistFrame.raised == 1)        -- hooked once only
        return table.concat(r, ",")
    end)()""")
    assert out == "true,true,true,true,true,true"


def test_chat_annotation_defaults_apply_once():
    """H6 (W16): annotate on, class icon off, level on, alt tag on, once; the player's later choice stays."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { UI = { GetFeature = function() end }, db = { settings = {}, chatTweaks = { classIcon = true } } }
    """)
    lua.execute((HUB / "Features/Pack/PackTweaks.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local db, r = AmazingHub.db, {}
        AmazingHub.PackChatDefaults()   -- called first by ChatTweaks:Initialize
        local c = db.chatTweaks
        r[#r + 1] = table.concat({ tostring(c.enabled), tostring(c.classIcon), tostring(c.level), tostring(c.altTag),
            tostring(db.settings.packChatDefaults) }, " ")
        c.enabled, c.level = false, false
        AmazingHub.PackChatDefaults()
        r[#r + 1] = tostring(c.enabled) .. " " .. tostring(c.level)
        return table.concat(r, ";")
    end)()""")
    assert out == "true false true true 4;false false"


def test_short_alt_tag_on_again_and_from_the_points_alts():
    """2026-12-10 and again 2026-12-15 (4): the short tag is switched on for everyone, over a tag of their own or "no
    tag"; a later choice stays. [M] and the owner's name come from the officers' alt list."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { UI = { GetFeature = function() end }, L = {},
          db = { settings = { packChatDefaults = 3, chatTag = "Own", chatTagOff = true }, chatTweaks = { altShort = false, altTag = false, enabled = false, level = false },
            members = { ["Ann Brook-Realm"] = { name = "Ann Brook" }, ["Ann Alt-Realm"] = { name = "Ann Alt" } },
            points = { config = { packAlts = { ["Ann Alt"] = "Ann Brook" } } }, altLinks = {} } }
    """)
    lua.execute((HUB / "Features/Pack/PackTweaks.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local db, tag = AmazingHub.db, AmazingHub.PackShortTag   -- asked by AltRoster:ShortTag
        AmazingHub.PackChatDefaults()
        local c = db.chatTweaks
        local reset = tostring(db.settings.chatTag) .. tostring(db.settings.chatTagOff) .. tostring(c.level)
        db.settings.chatTagOff, c.altShort = true, false
        AmazingHub.PackChatDefaults()
        assert(db.settings.chatTagOff == true and c.altShort == false, "a later choice stays")
        return table.concat({ reset, tostring(c.altTag), tostring(c.enabled), tostring(db.settings.packChatDefaults),
          tostring(tag("Ann Brook-Realm")), tostring(tag("Ann Alt-Realm")), tostring(tag("Zed-Realm")) }, " ")
    end)()""")
    assert out == "nilnilfalse true true 4 [M] [Ann Brook] nil"


def test_officers_are_ranks_zero_to_three():
    """2026-12-10: default 3; unset saved data moves to 3 once; the guild master's client sends it once."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        timers, sent, rank = {}, {}, 0
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
        function IsInGuild() return true end
        function GetGuildInfo() return "Amazing", "Rank", rank end
        AmazingHub = { UI = { GetFeature = function() end }, db = { settings = { officerMaxRank = 1 } } }
        function AmazingHub:SetOfficerMaxRank(n) sent[#sent + 1] = n; self.db.settings.officerMaxRank = n; return true end
    """)
    lua.execute((HUB / "Features/Pack/PackTweaks.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local s, r = AmazingHub.db.settings, {}
        local start = AmazingHub.PackOfficersToThree   -- called last by AmazingHub:InitModules
        start()
        r[#r + 1] = tostring(s.officerMaxRank)
        for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = #sent
        -- stamped 1 by another client before: the guild master sends 3, once
        AmazingHub.db = { settings = { officerMaxRank = 1, officerMaxRankAt = 5 } }
        s, timers = AmazingHub.db.settings, {}
        start(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(s.officerMaxRank) .. "/" .. #sent
        timers = {}; start(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = #sent
        -- a member's client changes nothing stamped
        AmazingHub.db = { settings = { officerMaxRank = 1, officerMaxRankAt = 5 } }
        rank, timers = 5, {}
        start(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(AmazingHub.db.settings.officerMaxRank) .. "/" .. #sent
        return table.concat(r, " ")
    end)()""")
    assert out == "3 0 3/1 1 1/1"
    assert "officerMaxRank = 3," in (HUB / "Core" / "Core.lua").read_text("utf-8")


def test_shift_click_links_the_tooltip_item_once():
    """H7 (W17): Features/Pack/Links.lua links what the tooltip shows unless the row linked it itself."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        T, linked, mouse = 10, {}, true
        function GetTime() return T end
        hooks = {}
        function hooksecurefunc(name, fn) hooks[name] = fn end
        function HandleModifiedItemClick(l) linked[#linked + 1] = l; if hooks.HandleModifiedItemClick then hooks.HandleModifiedItemClick(l) end end
        tip = "|cff1eff00|Hitem:2589::::::::|h[Linen Cloth]|h|r"
        GameTooltip = { IsShown = function() return tip ~= nil end }
        AmazingHub = { Compat = { TooltipItem = function() return "Linen Cloth", tip end } }
        AmazingHub.RosterFrame = { IsShown = function() return true end, IsMouseOver = function() return mouse end }
    """)
    lua.execute((HUB / "Features/Pack/Links.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local L, r = AmazingHub.PackLinks, {}
        r[#r + 1] = tostring(L.AfterClick(10))                -- a row with only a tooltip: linked
        HandleModifiedItemClick("row's own")                  -- a row that links itself, same click
        r[#r + 1] = tostring(L.AfterClick(10))                -- not linked twice
        T = 11; mouse = false
        r[#r + 1] = tostring(L.AfterClick(11))                -- not over a hub window
        mouse = true; tip = "|Hspell:123|h[Enchant]|h"
        r[#r + 1] = tostring(L.AfterClick(11))                -- a spell is not an item
        return table.concat(r, ",") .. ";" .. #linked
    end)()""")
    assert out == "true,false,false,false;2"


def test_whisper_box_drops_the_realm_of_a_member_key_on_forever():
    """U3c (2026-11-26): an order's Whisper opened "/w First-Surname-Realm"."""
    src = (HUB / "Core" / "Utils.lua").read_text("utf-8")
    start = src.index("function AmazingHub:WhisperTarget")
    end = src.index("\nend\n", src.index("function AmazingHub:OpenWhisper")) + 5
    lua = _luajit().LuaRuntime()
    lua.execute("opened = {}; function ChatFrame_OpenChat(t) opened[#opened + 1] = t end;"
                " AmazingHub = { Client = { has = { surnames = true } } }")
    lua.execute(src[start:end])
    lua.execute('AmazingHub:OpenWhisper("Floyd Mainchar-OtherRealm"); AmazingHub:OpenWhisper("Neu", "hi");'
                ' AmazingHub.Client.has.surnames = false; AmazingHub:OpenWhisper("Bob-Realm")')
    assert list(lua.eval("opened").values()) == ["/w Floyd-Mainchar ", "/w Neu hi", "/w Bob-Realm "]


def test_whispers_never_write_into_the_chat_box():
    """0.9.2 (admin, 2026-12-05): a /ginvite typed after a hub whisper was blocked. Text an addon writes into the chat
    box taints it, so every opener goes to the hub's own whisper box (Features/Pack/WhisperBox.lua)."""
    openers = re.compile(r"(?<![.\w:\"])(ChatFrame_OpenChat|ChatFrame_SendTell)(?!\w)")
    for f in HUB.rglob("*.lua"):
        rel = f.relative_to(HUB).as_posix()
        head = f.read_text("utf-8").split("\n", 6)[:5]
        for n in {m.group(1) for m in openers.finditer(_code(f))}:
            assert any(l.startswith(f"local {n} = function(...) local f = AmazingHub.PackWhisper") for l in head), \
                f"{rel} calls {n} without the guard"
    lua = _luajit().LuaRuntime()
    lua.execute("""
        sent, shown, members = {}, {}, { ["Ana Lima"] = true }
        AmazingHub = {
            Client = { has = { surnames = true } },
            Dialogs = {},
            Compat = { InOurGuild = function(n) return members[n] == true end, InChatLockdown = function() return false end,
                       SendWhisper = function(text, target) sent[#sent + 1] = target .. "=" .. text; return true end },
        }
        function AmazingHub:WhisperTarget(n) return (n:gsub(" ", "-")) end
        function AmazingHub:ShowDialog(which, a, b, data) shown[#shown + 1] = { which = which, a = a, data = data }; return {} end
    """)
    lua.execute((HUB / "Features/Pack/WhisperBox.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local r = {}
        AmazingHub.PackWhisperOpenChat("/w Ana-Lima Can you craft it?")
        AmazingHub.PackWhisperSendTell("Ana Lima-Realm")
        AmazingHub.PackWhisperOpenChat("/w Stranger ")
        AmazingHub.PackWhisperOpenChat("hello")
        for _, s in ipairs(shown) do r[#r + 1] = s.which .. ":" .. s.a .. ":" .. tostring(s.data.text or s.data.line) end
        local box = { GetText = function() return "  hi\tthere " end, GetParent = function() return { Hide = function() end } end }
        AmazingHub.Dialogs.PACK_WHISPER.EditBoxOnEnterPressed(box, shown[1].data)
        r[#r + 1] = sent[1]
        r[#r + 1] = tostring(AmazingHub.PackWhisper.Send("Stranger", "x"))
        return table.concat(r, "|")
    end)()""")
    assert out.split("|") == ["PACK_WHISPER:Ana Lima:Can you craft it?", "PACK_WHISPER:Ana Lima:",
                              "PACK_WHISPER_TYPE:Stranger:/w Stranger ", "Ana-Lima=hi there", "false"]


def test_letting_go_of_the_mouse_ends_resizing():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { UI = {}, Compat = { RegisterEvent = function() end } }
        function CreateFrame() return { SetScript = function(_, _, fn) event = fn end } end
        stopped, settled = 0, 0
        AmazingHub.RosterFrame = { sizingFrom = { 1, 1 }, StopMovingOrSizing = function() stopped = stopped + 1 end,
            Settle = function(f) settled = settled + 1; f.sizingFrom = nil end }
    """)
    lua.execute((HUB / "Features/Pack/Windows.lua").read_text("utf-8"))
    lua.execute("event(nil, 'GLOBAL_MOUSE_UP', 'RightButton'); event(nil, 'GLOBAL_MOUSE_UP', 'LeftButton'); event(nil, 'GLOBAL_MOUSE_UP', 'LeftButton')")
    assert lua.eval("stopped") == 1 and lua.eval("settled") == 1
