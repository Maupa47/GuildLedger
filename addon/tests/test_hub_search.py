"""Amazing Hub, Features/Search: the title bar search and the clear buttons.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit


def test_search_fields_get_a_clear_button():
    """H3 (W13): Features/Search/ClearBox.lua. Which fields get the "x" is UI:CreateInput's own step since cleanup C4b
    (hub_search_hooks.lua, on the real function); here the "x" itself."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local function widget()
            local w = { shown = true, hooks = {}, scripts = {} }
            function w:SetSize() end
            function w:SetPoint() end
            function w:SetShown(v) self.shown = v end
            function w:SetScript(k, fn) self.scripts[k] = fn end
            function w:HookScript(k, fn) self.hooks[k] = self.hooks[k] or {}; table.insert(self.hooks[k], fn) end
            return w
        end
        function CreateFrame() return widget() end
        function makeInput()
            local b = widget()
            b.text = ""
            function b:GetText() return self.text end
            function b:SetText(t) self.text = t; for _, fn in ipairs(self.hooks.OnTextChanged or {}) do fn(self) end end
            function b:ClearFocus() end
            function b:SetTextInsets() end
            return b
        end
        AmazingHub = { UI = {
            CreateText = function() return { SetPoint = function() end } end,
            CreateInput = function() return makeInput() end,
        } }
        function AmazingHub:CreateRosterPanel(parent, host)
            host.searchBox = AmazingHub.UI:CreateInput(parent, 160, 22, { placeholder = "Search" })
            host.segment, host.classFilter, host.refreshed = "all", nil, 0
            function host:UpdateRailActive() end
            function host:SetSegment(id) self.segment = id; self:UpdateRailActive() end
            host.searchBox:HookScript("OnTextChanged", function(b) host.searchFilter = b:GetText() end)
        end
    """)
    lua.execute((HUB / "Features/Search/ClearBox.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local r = {}
        local plain = makeInput()
        local x = AmazingHub.PackClear.Attach(plain)
        r[#r + 1] = tostring(x ~= nil and plain.packClear == x and AmazingHub.PackClear.Attach(plain) == nil)
        r[#r + 1] = tostring(plain.packClear.shown)                 -- empty: no x
        plain:SetText("linen")
        r[#r + 1] = tostring(plain.packClear.shown)                 -- text: x
        plain.packClear.scripts.OnClick()
        r[#r + 1] = tostring(plain:GetText() == "" and not plain.packClear.shown)
        return table.concat(r, ",")
    end)()""")
    assert out == "true,false,true,true"


def test_title_bar_search_groups_its_results():
    """H2 (W12): Features/Search/SearchBox.lua's query, and the Settings index it reads (SettingsPlus)."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        opened = {}
        AmazingHub = {
            L = setmetatable({}, { __index = function(_, k) return k end }),
            UI = { featureOrder = { "roster", "bank", "settings", "dkp" },
                   features = { roster = { id = "roster", label = "Roster", tab = true },
                                bank = { id = "bank", label = "Bank", tab = true },
                                settings = { id = "settings", label = "Settings", tab = true },
                                dkp = { id = "dkp", label = "DKP", tab = false } },
                   OpenWindow = function(_, id, sub) opened[#opened + 1] = id .. ":" .. tostring(sub); return true end },
            IsFeatureEnabled = function() return true end,
            Search = { Query = function(_, q) return { members = q:find("^lin") and { { name = "Linnea", class = "MAGE", level = 30, online = true } } or {} } end },
            ProfDirectory = { RecipeRows = function(_, _, q)
                local out = {}
                for _, r in ipairs({ { id = 1, name = "Linen Bandage", out = 1251, crafters = {} },
                                     { id = 2, name = "Linen Cloak", out = 2570, crafters = { "a" } } }) do
                    if r.name:lower():find(q, 1, true) then out[#out + 1] = r end
                end
                return out
            end },
            Wishlist = { catalog = { [2589] = { name = "Linen Cloth" }, [4306] = { name = "Silk Cloth" } } },
            GuildBank = { Index = function() return { list = { { id = 2589, total = 40 } } } end,
                          ItemInfo = function() return {} end, CountOf = function(_, id) return id == 2589 and 40 or 0 end },
            SettingsPlus = { Index = function() return {
                { page = "chat", pageLabel = "Settings", label = "Chat" },
                { page = "interface", pageLabel = "Settings > Interface", label = "Online members first, whatever column is sorted",
                  section = "Member list" } } end, Reveal = function(e) opened[#opened + 1] = "reveal:" .. e.page end },
            Compat = {},
            SafeCall = function(_, fn, ...) return fn(...) end,
        }
        for i = 1, 20 do AmazingHub.Wishlist.catalog[10000 + i] = { name = "Linen Thing " .. i } end
        local guild = { { "Linnea Brook-Realm", "Officer", 30, "Mage", "MAGE" }, { "Ann Other-Realm", "Member", 60, "Priest", "PRIEST" } }
        function GetNumGuildMembers() return #guild end
        function GetGuildRosterInfo(i) local g = guild[i]; return g[1], g[2], 1, g[3], g[4], nil, nil, nil, true, nil, g[5] end
    """)
    lua.execute((HUB / "Features/Search/SearchBox.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local S, r = AmazingHub.PackSearch, {}
        r[#r + 1] = tostring(#S.Query("l"))                    -- one letter: nothing
        local g = S.Query("Lin")
        for _, x in ipairs(g) do r[#r + 1] = x.key .. "=" .. #x.rows end
        r[#r + 1] = g[2].rows[1].text:sub(1, 11)               -- a recipe the guild knows first
        r[#r + 1] = g[3].rows[1].text                          -- an item whose name starts with it first
        g[4].rows[1].go(); g[2].rows[1].go = g[2].rows[1].go
        local t = S.Query("bank")
        r[#r + 1] = t[#t].key .. ":" .. t[#t].rows[1].text     -- a tab
        local s = S.Query("online members")
        s[1].rows[1].go()
        r[#r + 1] = s[1].key
        -- 0.9.0: words in any order, joined words, rank and class, places
        r[#r + 1] = tostring(S.Match("Guild bank", "bank guild")) .. tostring(S.Match("Guild bank", "guildbank"))
            .. tostring(S.Match("Guild bank", "bank raid"))
        local b = S.Query("brook linnea")
        r[#r + 1] = b[1].key .. ":" .. #b[1].rows
        local o = S.Query("officer")
        r[#r + 1] = o[1].key .. ":" .. o[1].rows[1].text:sub(1, 12)
        local cl = S.Query("cloak linen")
        r[#r + 1] = cl[1].key .. ":" .. cl[1].rows[1].text:sub(1, 11)
        AmazingHub.UI.features.raids = { id = "raids", label = "Raids", tab = true }
        local pl = S.Query("raid sign")
        r[#r + 1] = pl[#pl].key .. ":" .. pl[#pl].rows[1].text:sub(1, 12)
        pl[#pl].rows[1].go()
        return table.concat(r, ",") .. ";" .. table.concat(opened, ",")
    end)()""")
    head, opened = out.split(";")
    assert head.split(",") == ["0", "members=1", "recipes=2", "items=8", "bank=1", "settings=1", "tabs=1", "Linen Cloak",
                               "Linen Cloth", "tabs:Bank", "settings", "truetruefalse", "members:1", "members:Linnea Brook",
                               "recipes:Linen Cloak", "tabs:Raid sign-up"]
    assert opened == "bank:nil,reveal:interface,raids:organisation"


def test_search_steps_through_the_real_functions():
    """Cleanup C4b, Search: the "×" and the Classic magnifier on search fields, the title-row search box when the
    window is made, and Search:Show / /amazing search with text, on the whole hub loaded in TOC order."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_search_hooks.lua") == "ok"


def test_search_wraps_no_function_of_another_file():
    """Cleanup C4b, Search: UI:CreateInput calls the "x" (PackClear.Attach) and the Classic step, the window takes the
    title-row box through UI:OnMainWindow, and Search:Show asks PackSearch.Open first."""
    from test_hub_pack import wrappers_in

    assert wrappers_in("Search") == []
