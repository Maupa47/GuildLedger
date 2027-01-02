"""Amazing Hub, Features/Roster: chat tags, alts, join dates, guests, one name for one player.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_own_chat_tag_replaces_the_alt_tag_for_everyone_who_reads_it():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local settings = {}
        sent = 0
        AmazingHub = { UI = {}, Colors = {},
            GetSetting = function(_, k) return settings[k] end, SetSetting = function(_, k, v) settings[k] = v end,
            GetPlayerKey = function(_, n) return n end,
            Compat = { PlayerName = function() return "Floyd Ledger" end },
            CommSystem = { BroadcastMyData = function(_, force) if force then sent = sent + 1 end end },
            db = { members = { ["Sha Rer"] = { chatTag = "S|h(re)|r", chatTagOff = false },
                               ["Old Hub"] = { name = "Old Hub" },
                               ["Quiet One"] = { chatTag = "Q", chatTagOff = true } } } }
    """)
    lua.execute((HUB / "Features/Roster/ChatTag.lua").read_text("utf-8"))
    lua.execute((HUB / "Features/Roster/ChatTweaks.lua").read_text("utf-8"))
    T = lua.globals().AmazingHub.ChatTag
    assert T.Clean("  [Floy]  ") == "Floy"
    assert T.Clean("ÄÖÜäöüßéèàçñ€abcdef") == "ÄÖÜäöüßéèàçñ€abc"  # 16 characters, no cut inside a letter
    assert T.Clean("|cffff0000Da|Hitem:1|h(mti)|h") == "cffff0000Da Hite"  # 16 characters
    assert T.For("Floyd Ledger") is None  # nothing chosen: the usual alt tag
    assert T.Set("Floy", False) is True and lua.eval("sent") == 1
    assert T.Set("Floy", False) is False and lua.eval("sent") == 1  # unchanged: nothing sent
    assert T.For("Floyd Ledger") == "Floy"
    assert T.For("Sha Rer") is None  # "S h re r": cleaned first, then checked against the name
    assert T.For("Old Hub") is None and T.For("Quiet One") is False and T.For("Nobody") is None
    out = lua.eval("""(function()
        local CT = AmazingHub.ChatTweaks
        local long = { level = true, altTag = true }
        local short = { level = true, altTag = true, altShort = true }
        local alt = { level = 11, altTag = "alt of Floyd Mainchar", shortTag = "[Floyd Mainchar]" }
        local function with(own) local i = {} for k, v in pairs(alt) do i[k] = v end i.own = own return i end
        return table.concat({ CT:_BuildPrefix(with("Floy"), long), CT:_BuildPrefix(with("Floy"), short),
            CT:_BuildPrefix(with(false), long), CT:_BuildPrefix(with(nil), long),
            CT:_BuildPrefix(with("Floy"), { level = true, altTag = false }) }, " ; ")
    end)()""")
    assert out.split(" ; ") == [
        "[11] |cff888888(Floy)|r", "[11] |cff888888[Floy]|r", "[11]",
        "[11] |cff888888(alt of Floyd Mainchar)|r", "[11]",
    ]


def test_own_tag_uses_only_letters_of_the_mains_name_in_their_order():
    """Admin, 2026-12-15: e.g. "Flom" for Floyd Mainchar. An alt's tag is checked against its main's name; a free text
    from an older hub counts as no tag of their own."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local settings = {}
        me = "Floyd Mainchar"
        AmazingHub = { UI = {}, Colors = {},
            GetSetting = function(_, k) return settings[k] end, SetSetting = function(_, k, v) settings[k] = v end,
            GetPlayerKey = function(_, n) return n .. "-Realm" end,
            Compat = { PlayerName = function() return me end },
            db = { altLinks = { ["Tiny Alt-Realm"] = "Floyd Mainchar-Realm", ["Old Alt-Realm"] = "Floyd Mainchar-Realm" },
                   members = { ["Floyd Mainchar-Realm"] = { name = "Floyd Mainchar", chatTag = "Flom" },
                               ["Tiny Alt-Realm"] = { name = "Tiny Alt", chatTag = "flmc" },
                               ["Old Alt-Realm"] = { name = "Old Alt", chatTag = "old" },
                               ["Shared One-Realm"] = { name = "Shared One", chatTag = "Anb" } } },
            PackOwner = function(key) if key == "Shared One-Realm" then return "Ann Brook" end end }
    """)
    lua.execute((HUB / "Features/Roster/ChatTag.lua").read_text("utf-8"))
    T = lua.globals().AmazingHub.ChatTag
    for tag, name, fits in [("Flom", "Floyd Mainchar", True), ("mf", "Floyd Mainchar", False),
                            ("ff", "Floyd Mainchar", False), ("rr", "Floyd Mainchar", False),
                            ("Fl1", "Floyd Mainchar", False), ("Fl Ma", "Floyd Mainchar", True),
                            ("ÄLÖ", "Älva Löwe", True), ("alo", "Älva Löwe", False), ("öä", "Älva Löwe", False),
                            ("Floyd Mainchar", "Floyd Mainchar", True)]:
        assert T.Fits(tag, name) is fits, (tag, name)
    assert T.For("Tiny Alt-Realm") == "flmc"     # the main's letters on the alt
    assert T.For("Old Alt-Realm") is None        # the alt's own letters, not the main's
    assert T.For("Shared One-Realm") == "Anb"    # the officers' alt list names the main
    ok, why = T.Set("boss", False)
    assert ok is False and "Floyd Mainchar" in why and T.Mine()[0] == ""
    lua.execute('me = "Tiny Alt"')
    assert T.Set("FloMa", False) is True and T.For("Tiny Alt-Realm") == "FloMa"
    assert T.Set("FloMa", True) is True and T.For("Tiny Alt-Realm") is False


def test_alt_question_is_asked_once_and_remembered():
    """H8 (PLAN_COMMUNITY W18): upstream's fix, checked across logins: Not now and Link both stop the question."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_alts.lua"), HUB) == "ok"


def test_join_dates_from_guildledger_fill_the_member_history_read_only():
    """H10 (W21): Features/Roster/Joined.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        H = {
          ["Seen-Realm"]   = { stints = { { joinAt = 5000, joinEst = true } } },
          ["Exact-Realm"]  = { stints = { { joinAt = 5000 } } },
          ["Noted-Realm"]  = { stints = { { joinAt = 5000, joinEst = true, joinSrc = "note" } } },
          ["Gone-Realm"]   = { stints = { { joinAt = 5000, leftAt = 6000 } } },
          ["Back-Realm"]   = { stints = { { joinAt = 1000, leftAt = 3000 }, { joinAt = 5000, joinEst = true } } },
        }
        AmazingHub = { MemberHistory = {}, IsGuildmate = function(_, k) return k == "New-Realm" end }
        local MH = AmazingHub.MemberHistory
        function MH:Stints(key) return H[key] and H[key].stints or {} end
        function MH:JoinedAt(key)   -- hands its answer to Joined, as the real one does (cleanup C4b)
            local s = self:Stints(key); local last = s[#s]
            local t, est
            if last and last.leftAt == nil and last.joinAt then t, est = last.joinAt, last.joinEst == true end
            return AmazingHub.PackJoined.JoinedAt(self, key, t, est)
        end
        LEDGER = { Seen = 4000, Exact = 4000, Noted = 4000, Gone = 4000, Back = 2000, New = 4000, Stranger = 4000 }
        GuildLedgerAPI = { GetJoined = function(n) return LEDGER[n] and { t = LEDGER[n], estimated = true } end }
    """)
    lua.execute((HUB / "Features/Roster/Joined.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local MH, r = AmazingHub.MemberHistory, {}
        for _, k in ipairs({ "Seen", "Exact", "Noted", "Gone", "Back", "New", "Stranger" }) do
            local t, est = MH:JoinedAt(k .. "-Realm")
            r[#r + 1] = k .. "=" .. tostring(t) .. ":" .. tostring(est)
        end
        LEDGER.Seen = 6000
        local t = MH:JoinedAt("Seen-Realm"); r[#r + 1] = "later=" .. tostring(t)
        return table.concat(r, " ") .. " " .. tostring(H["Seen-Realm"].stints[1].joinAt)
    end)()""")
    assert out.split() == [
        "Seen=4000:true",       # only seen by a hub: GuildLedger's earlier date, estimated
        "Exact=5000:false",     # the game's own line stays
        "Noted=5000:true",      # a day from the note stays
        "Gone=nil:nil",         # not a member now
        "Back=5000:true",       # GuildLedger's date lies in the earlier stay: ignored
        "New=4000:true",        # no history yet, in the roster now
        "Stranger=nil:nil",     # not in the roster
        "later=5000",           # a later date changes nothing
        "5000",                 # nothing written into the history
    ]


def test_role_icons_in_front_of_guild_chat_lines():
    """0.9.0: Features/Roster/ChatTag.lua puts the member's roles in front of their guild chat lines."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        settings = {}
        AmazingHub = {
            Compat = { PlayerName = function() return "Me Myself" end, TextureExists = function() return true end },
            db = { members = { ["Ann One-Realm"] = { prefRoles = { HEALER = true, DPS = true } } } },
            Org = { DB = function() return { signups = { ["Bob Two-Realm"] = { rec = { r = "TD" } } } } end },
            ChatTweaks = { _BuildPrefix = function(_, info, cfg) return AmazingHub.ChatTag.Prefix(info, "[60]") end },
        }
        function AmazingHub:GetSetting(k) return settings[k] end
        function AmazingHub:SetSetting(k, v) settings[k] = v end
        function AmazingHub:GetPlayerKey(n) return n .. "-Realm" end
        function AmazingHub:GetMyRoles() return { TANK = true } end
        C_Texture = { GetAtlasInfo = function(name) return { width = 16 } end }
    """)
    lua.execute((HUB / "Features/Roster/ChatTag.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local T, CT = AmazingHub.ChatTag, AmazingHub.ChatTweaks
        local r = {}
        local off = CT:_BuildPrefix({ fullKey = "Bob Two-Realm" }, {})   -- off by default
        settings.chatRoleIcons = true
        r[#r + 1] = T.RolesOf("Bob Two-Realm") .. "/" .. T.RolesOf("Ann One-Realm") .. "/" .. T.RolesOf("Me Myself-Realm")
            .. "/" .. T.RolesOf("Nobody-Realm")
        r[#r + 1] = CT:_BuildPrefix({ fullKey = "Bob Two-Realm" }, {})
        r[#r + 1] = CT:_BuildPrefix({ fullKey = "Nobody-Realm" }, {})
        settings.chatRoleIcons = false
        r[#r + 1] = CT:_BuildPrefix({ fullKey = "Bob Two-Realm" }, {})
        r[#r + 1] = T.RoleIcon("H", "file") .. "|" .. T.RoleIcon("D", "none")
        return off .. "~" .. table.concat(r, "~")
    end)()""")
    parts = out.split("~")
    assert parts.pop(0) == "[60]"                       # off until the player switches it on
    assert parts[0] == "TD/HD/T/"                       # sign-up order first, else the hub's roles
    assert parts[1] == "|A:UI-LFG-RoleIcon-Tank:13:13|a|A:UI-LFG-RoleIcon-DPS:13:13|a [60]"
    assert parts[2] == "[60]" and parts[3] == "[60]"    # none known, or switched off: the line as before
    assert parts[4].startswith("|TInterface\\LFGFrame\\UI-LFG-ICON-ROLES:13:13:0:0:256:256:67:134:0:67|t|")
    assert parts[4].endswith("D|r")


def test_guests_see_only_the_sign_up_and_reach_the_officers():
    """Guest mode: Features/Roster/Guest.lua; members keep everything as it was."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_guest.lua"), HUB) == "ok"


def test_one_name_for_one_player():
    """Features/Roster/Names.lua: whole names in a raid, one balance per name, typed names resolved."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_names.lua"), HUB) == "ok"


def test_guest_mode_through_the_real_functions():
    """Cleanup C4b, Roster: the functions guest mode wrapped before ask it by name, on the whole hub loaded in TOC
    order: a member keeps everything, a guest gets their tabs, quiet chat and their own data."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_guest_hooks.lua") == "ok"


def test_member_menu_has_no_rank_changes():
    """2027-01-01: Promote, Demote and Set Rank are gone from the right-click menu, also for somebody whose rank may
    do both (the game lets no addon change a rank); the other entries stay. Runs the menu's own piece of the file."""
    src = (HUB / "Features/Roster/RosterFrame.lua").read_text("utf-8")
    menu = src[src.index("local memberDropdown = CreateFrame"):src.index("-- Row tooltip (rich info on hover)")]
    lua = _luajit().LuaRuntime()
    lua.execute("""
        L = setmetatable({}, { __index = function(_, k) return k end })
        items = {}
        function CreateFrame() return {} end
        function UIDropDownMenu_CreateInfo() return {} end
        function UIDropDownMenu_AddButton(info) items[#items + 1] = info.text .. (info.hasArrow and " >" or "") end
        function UIDropDownMenu_Initialize(frame, init) init(frame, 1) end
        function ToggleDropDownMenu() end
        function GetRealmName() return "Realm" end
        local yes = function() return true end
        AmazingHub = {
            Compat = { PlayerName = function() return "Me" end, CanEditPublicNote = yes },
            GuildManager = { CanPromote = yes, CanDemote = yes, CanKick = yes },
        }
        function AmazingHub:IsOfficer() return true end
    """)
    lua.execute(menu + '\nAmazingHub:ShowMemberContextMenu(nil, { name = "Bob", key = "Bob-Realm", isOnline = true })')
    items = list(lua.eval("items").values())
    assert items[:4] == ["Bob", "Whisper", "Invite", "Inspect"]
    assert "|cffFF6666Remove from guild|r" in items and "Amazing Hub Detail" in items
    assert not [i for i in items if "romote" in i or "emote" in i or "Rank" in i or ">" in i]
