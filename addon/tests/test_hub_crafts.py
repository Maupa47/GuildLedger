"""Amazing Hub, Features/Crafts: the item catalogue and database, recipes, materials, craft orders.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_item_catalogue_reaches_the_wishlist_on_forever_only():
    data = (HUB / "Data" / "ItemCatalog.lua").read_text("utf-8")
    for game, want in (("FOREVER", True), ("RETAIL", False)):
        lua = _luajit().LuaRuntime()
        lua.execute(f'AmazingHub = {{ Wishlist = {{ catalog = {{ [19019] = {{ name = "from the journal" }} }} }},'
                    f' Client = {{ game = "{game}" }} }}')
        lua.execute(data)
        lua.execute((HUB / "Features/Crafts/ItemCatalog.lua").read_text("utf-8"))
        g = lua.globals()
        assert g.AmazingHubItemCatalog is None
        n = g.AmazingHub.Wishlist.catalogCount
        assert (n is not None and n > 4000) is want, (game, n)
        assert g.AmazingHub.Wishlist.catalog[19019].name == "from the journal"  # never overwritten


def test_recipe_materials_show_the_guild_bank_count():
    """H9 (W19): Features/Crafts/Materials.lua. The detail's Paint calls M.Decorate (cleanup C4b; the whole hub:
    test_crafts_steps_through_the_real_functions)."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local function fs() return { t = "", SetText = function(s, t) s.t = t end, GetText = function(s) return s.t end } end
        seen = 0
        AmazingHub = {
            GuildBank = { Newest = function() return seen end,
                          CountOf = function(_, id) return ({ [2589] = 40 })[id] or 0 end },
            CraftOrders = { Reagents = function() return { { itemID = 2589, count = 2 }, { itemID = 2320, count = 1 } } end },
        }
        function AmazingHub:CreateCraftDetail()
            local d = { mats = { { name = fs() }, { name = fs() } } }
            function d:Paint() self.mats[1].name:SetText("Linen Cloth"); self.mats[2].name:SetText("Coarse Thread") end
            return d
        end
    """)
    lua.execute((HUB / "Features/Crafts/Materials.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local M = AmazingHub.PackMaterials
        local d = AmazingHub:CreateCraftDetail()
        d.recipe = { item = 2580 }
        d:Paint(); M.Decorate(d)
        local before = d.mats[1].name.t
        seen = 1790000000
        d:Paint(); M.Decorate(d)
        return before .. "#" .. d.mats[1].name.t .. "#" .. d.mats[2].name.t
    end)()""")
    before, linen, thread = out.split("#", 2)
    assert before == "Linen Cloth"                       # never saw the bank: nothing added
    assert linen.startswith("Linen Cloth") and "bank 40" in linen
    assert thread == "Coarse Thread"                     # the bank holds none


def test_order_to_one_crafter_whispers_them_and_to_anyone_does_not():
    """Round H-b (2026-11-26): Features/Crafts/OrderWhisper.lua. CraftOrders:Place calls OW.Tell for a placed order
    (cleanup C4b; the whole hub: test_crafts_steps_through_the_real_functions)."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        sent = {}
        AmazingHub = {
            Client = { has = { surnames = true } },
            Compat = { GetItemInfo = function(id) return "Cloak", "|Hitem:" .. id .. "|h[Linen Cloak]|h" end,
                       SendWhisper = function(text, target) sent[#sent + 1] = target .. "=" .. text; return true end },
            CraftOrders = { NameOf = function(k) return k end,
                            Place = function(_, item, opts) return { item = item, n = opts.n, to = opts.to } end },
        }
        function AmazingHub:WhisperTarget(n) return (n:gsub(" ", "-")) end
    """)
    lua.execute((HUB / "Features/Crafts/OrderWhisper.lua").read_text("utf-8"))
    lua.execute('local OW = AmazingHub.PackOrderWhisper'
                '; OW.Tell(AmazingHub.CraftOrders:Place(2570, { n = 2, to = "Floyd Mainchar-Realm" }))'
                '; OW.Tell(AmazingHub.CraftOrders:Place(2570, { n = 1 }))')
    sent = list(lua.eval("sent").values())
    assert len(sent) == 1
    assert sent[0].startswith("Floyd-Mainchar=[Amazing Hub] I sent you a craft order: ")
    assert "[Linen Cloak]" in sent[0] and " x2." in sent[0]


def test_opened_recipe_lists_its_recipe_and_what_teaches_it():
    """Round H-b: Features/Crafts/Materials.lua's two link lines."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = {
            PackLinks = { RecipeLink = function(id) return "|Hspell:" .. id .. "|h[Tailoring: Linen Cloak]|h" end },
            Compat = { GetItemInfo = function(id) if id == 6270 then return "P", "|Hitem:6270|h[Pattern: Linen Cloak]|h" end end },
            Wishlist = { catalog = { [7000] = { name = "Plans: Copper Bracers" } } },
        }
    """)
    lua.execute((HUB / "Features/Crafts/Materials.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local M, r = AmazingHub.PackMaterials, {}
        for _, rec in ipairs({ { recipeId = 2387, recipeItem = 6270 }, { recipeId = 2662, recipeItem = 7000 }, { recipeId = 7418 } }) do
            local parts = {}
            for _, e in ipairs(M.RecipeLines(rec)) do parts[#parts + 1] = e.label .. (e.text or e.link) .. (e.link and "*" or "") end
            r[#r + 1] = table.concat(parts, " / ")
        end
        return table.concat(r, " # ")
    end)()""")
    a, b, c = out.split(" # ")
    assert "Recipe: " in a and "[Tailoring: Linen Cloak]" in a and "Learned from: |Hitem:6270|h[Pattern: Linen Cloak]|h*" in a
    assert "Learned from: Plans: Copper Bracers" in b and not b.endswith("Bracers*")   # not cached: name, no link yet
    assert "Learned from" not in c                                                       # trainer recipe: nothing to link


def test_item_database():
    """docs/dev/archive/database-instructions.md B1, B4, B5: recipe skill, trainer, drops, the card's text, the browser's rows."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_itemdb.lua"), HUB) == "ok"


def test_officers_cancel_any_craft_order(monkeypatch):
    """Our patch (docs/dev/archive/HUB_PATCHES.md section 2): an officer may cancel anyone's open order (the admin's data
    editor uses it)."""
    monkeypatch.chdir(HUB)
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_orders_officer.lua"), Path(".")) == "ok"


def test_crafts_steps_through_the_real_functions():
    """Cleanup C4b, Crafts: an order for one crafter whispers them, the opened recipe shows the bank's count and the
    recipe lines, the loot table shows who knows a recipe; on the whole hub loaded in TOC order."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_crafts_hooks.lua") == "ok"
