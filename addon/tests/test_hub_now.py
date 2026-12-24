"""Amazing Hub, Features/Now: the Now page and the server clock.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_now_page_is_a_grid_of_widgets_the_player_chooses():
    """0.8.0: Features/Now/NowWidgets.lua. Which widgets show, how many in a row, how tall."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local settings = {}
        function GetServerTime() return 1790000000 end
        AmazingHub = { GuildBank = {}, db = {}, UI = { Agora = { Notices = function() return NOTICES or {} end } },
                       Colors = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end }),
                       CraftOrders = {
                           IsActive = function(o) return o.st ~= "done" end,
                           StateOf = function(o) return o.st end,
                           NameOf = function(k) return k end,
                           Rows = function(_, view)
                               if view == "forme" then return { { id = "a", item = 1, n = 2, who = "Buyer", st = "open" } } end
                               return { { id = "b", item = 2, n = 1, who = "Me", to = "Smith", st = "accepted", cr = "Smith" },
                                        { id = "c", item = 3, n = 1, who = "Me", st = "done" },
                                        { id = "a", item = 1, n = 2, who = "Buyer", st = "open" } }
                           end } }
        function AmazingHub:GetSetting(k) return settings[k] end
        function AmazingHub:SetSetting(k, v) settings[k] = v end
        function AmazingHub.UI:IsFeatureAllowed() return true end
        function AmazingHub.UI:GetFeature(id) return id end
        function AmazingHub:CreateNowPanel() end
    """)
    lua.execute((HUB / "Features/Now/NowWidgets.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local N, r = AmazingHub.NowWidgets, {}
        local cards = {}
        for _, w in ipairs(N.WIDGETS) do cards[w.id] = { id = w.id } end
        local function ids()
            local t = {}
            for _, e in ipairs(N.Shown(cards)) do t[#t + 1] = e.id end
            return table.concat(t, ",")
        end
        r[#r + 1] = ids()                                   -- defaults: no notice, no recruitment
        NOTICES = { {} }
        N.SetOn("recruit", true); N.SetOn("activity", false)
        r[#r + 1] = ids()
        local cols, cw, ch, used = N.Grid(1000, 7, 12)       -- 3 in a row by default, medium
        r[#r + 1] = cols .. "/" .. cw .. "/" .. ch .. "/" .. used
        N.SetPerRow(9); N.SetSize("large")
        cols, cw, ch, used = N.Grid(1000, 7, 12)             -- at most 4, and only while each keeps 240
        r[#r + 1] = cols .. "/" .. ch .. "/" .. used
        cols = N.Grid(400, 7, 12)
        r[#r + 1] = tostring(cols)
        N.SetSize("huge")                                    -- not a size: stays
        r[#r + 1] = N.Size()
        local lines, waiting = N.OrderLines()
        r[#r + 1] = #lines .. "/" .. waiting .. "/" .. lines[1].who .. "/" .. lines[2].who .. "/" .. tostring(lines[2].mine)
        return table.concat(r, "#")
    end)()""")
    first, second, grid, big, narrow, size, orders = out.split("#")
    assert first == "adjust,needs,raid,orders,chat,activity,event,pulse,bank,ready"   # loot: no tracker in this fake
    assert second == "adjust,needs,raid,orders,chat,bulletin,event,pulse,bank,ready,recruit"
    moved = lua.eval("""(function()
        local N, r = AmazingHub.NowWidgets, {}
        local function ids() local t = {}; for i, w in ipairs(N.Ordered()) do if i <= 3 then t[#t + 1] = w.id end end; return table.concat(t, ",") end
        r[1] = tostring(N.Move("adjust", -1)) .. ":" .. ids()      -- already first
        r[2] = tostring(N.Move("raid", -1)) .. ":" .. ids()
        r[3] = tostring(N.Move("adjust", 1)) .. ":" .. ids()
        AmazingHub:SetSetting("nowOrder", { "bank", "gone", "bank" })   -- an unknown and a repeated name
        r[4] = ids() .. "/" .. #N.Ordered()
        N.ResetOrder()
        r[5] = ids()
        return table.concat(r, "#")
    end)()""")
    assert moved == ("false:adjust,needs,raid#true:adjust,raid,needs#true:raid,adjust,needs"
                     "#bank,adjust,needs/14#adjust,needs,raid")
    folded = lua.eval("""(function()
        local N = AmazingHub.NowWidgets
        AmazingHub.db.rosterLog = { events = {
            { action = "promote", timestamp = 1000 }, { action = "promote", timestamp = 990 },
            { action = "demote", timestamp = 980 }, { action = "promote", timestamp = 100 }, { action = "join", timestamp = 970 } } }
        local out = N.FoldActivity({
            { ts = 1005, text = "loot" }, { ts = 1000, text = "p1", id = "management", sub = "log" }, { ts = 990, text = "p2" },
            { ts = 980, text = "d1" }, { ts = 970, text = "joined" }, { ts = 100, text = "p-old" } })
        local t = {}
        for _, v in ipairs(out) do t[#t + 1] = v.text end
        return table.concat(t, "|") .. "#" .. tostring(out[2].id) .. "#" .. #N.FoldActivity({ { ts = 1000, text = "p1" }, { ts = 990, text = "p2" } })
    end)()""")
    assert folded == "loot|3 rank changes|joined|p-old#management#2"   # three in a row fold; two do not

    assert grid == "3/325/190/594"
    assert big == "4/250/512"            # 9 asked: at most 4, which 1000 px just holds
    assert narrow == "1"
    assert size == "large"
    assert orders == "2/1/Buyer/Smith/true"   # for me first; my own running order; finished and repeats left out


def test_now_page_builds_places_and_fills_its_widgets():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_now.lua"), HUB) == "ok"


def test_server_clock_shows_my_time_only_when_it_differs():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        zone, server = 3600, 3600
        local real = os.date
        function date(f, t) if f:sub(1, 1) == "!" then return real(f, t) end return real("!" .. f, t + zone) end
        function GetServerTime() return 1796900000 end
        C_DateAndTime = { GetServerTimeLocal = function() return 1796900000 + server end }
        AmazingHub = { UI = {} }
    """)
    lua.execute((HUB / "Features/Now/ServerClock.lua").read_text("utf-8"))
    yours = lambda: lua.eval("AmazingHub.ServerClock.Yours(1200, 1320)")
    assert yours() == "" and "your time" not in lua.eval("AmazingHub.ServerClock.Text()")
    lua.execute("zone = 0")
    assert yours() == " (19:00 to 21:00 your time)" and "your time" in lua.eval("AmazingHub.ServerClock.Text()")
    lua.execute("zone = 5 * 3600 + 1800; server = -8 * 3600")
    assert yours() == " (09:30 to 11:30 your time)"


def test_now_steps_through_the_real_functions():
    """Cleanup C4b, Now: the server clock on the window once it is made (UI:OnMainWindow), the Now page handed over to
    the pack's grid of widgets; on the whole hub loaded in TOC order."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_now_hooks.lua") == "ok"


def test_since_your_last_login_starts_at_the_last_logout():
    """Admin, 2026-12-15: the window showed things of the day before, seen while online."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_digest.lua"), HUB) == "ok"
