"""The item and recipe generator (tools/build-catalog.py) on small made-up tables. No network."""

import importlib.util
import json
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("build_catalog", ROOT / "tools" / "build-catalog.py")
bc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bc)


def sparse(i, name, skill=0, inv=0, q=3):
    return {"ID": str(i), "Display_lang": name, "OverallQualityID": str(q), "InventoryType": str(inv), "ItemLevel": "60",
            "RequiredLevel": "55", "Bonding": "1", "RequiredSkillRank": str(skill)}


def ability(spell, low, high, line=197, how=0):
    return {"SkillLine": str(line), "Spell": str(spell), "MinSkillLineRank": "1", "AcquireMethod": str(how),
            "TrivialSkillLineRankLow": str(low), "TrivialSkillLineRankHigh": str(high)}


def tables(sword="Test Sword"):
    spells = [101, 102, 103, 104, 105, 106]
    return {
        "ItemSparse": [sparse(1, sword, inv=13), sparse(2, "Cloth"), sparse(50, "Pattern A", 275), sparse(51, "Pattern A", 0),
                       sparse(52, "Pattern B", 315)],
        "Item": [{"ID": "1", "ClassID": "2", "SubclassID": "7"}]
                + [{"ID": str(i), "ClassID": "9", "SubclassID": "0"} for i in (50, 51, 52, 53)],
        "SkillLine": [], "SpellName": [{"ID": str(s), "Name_lang": f"Spell {s}"} for s in spells],
        "SpellEffect": [{"SpellID": "101", "Effect": "24", "EffectItemType": "1"}],
        "SpellReagents": [{"SpellID": str(s), "Reagent_0": "2", "ReagentCount_0": "3"} for s in spells],
        "SkillLineAbility": [ability(101, 290, 320), ability(102, 180, 210), ability(103, 315, 325), ability(104, 0, 0),
                             ability(105, 10, 20, line=26), ability(106, 10, 20, how=3)],
        "ItemEffect": [{"ID": "7", "TriggerType": "6", "SpellID": "101"}, {"ID": "8", "TriggerType": "6", "SpellID": "103"},
                       {"ID": "9", "TriggerType": "6", "SpellID": "102"}],
        "ItemXItemEffect": [{"ItemID": "50", "ItemEffectID": "7"}, {"ItemID": "51", "ItemEffectID": "7"},
                            {"ItemID": "52", "ItemEffectID": "8"}, {"ItemID": "53", "ItemEffectID": "9"}],
        "Map": [{"ID": "900", "MapName_lang": "Cave", "InstanceType": "2", "MaxPlayers": "20"},
                {"ID": "1", "MapName_lang": "World", "InstanceType": "0", "MaxPlayers": "0"}],
        "DungeonEncounter": [{"ID": "3", "Name_lang": "Third", "MapID": "900", "OrderIndex": "2"},
                             {"ID": "1", "Name_lang": "First", "MapID": "900", "OrderIndex": "1"}],
    }


def seen(**kw):
    return {**bc.empty_seen(), **kw}


def test_recipe_numbers():
    r = {x["spell"]: x for x in bc.build_recipes(tables(), seen(trainer={"102": 170, "104": 999}))}
    assert set(r) == {101, 102, 103, 104}            # no poisons, no retired recipe
    assert (r[101]["learn"], r[101]["learn_src"]) == (275, "item")   # a second pattern that says 0 does not hide it
    assert (r[101]["yellow"], r[101]["green"], r[101]["grey"]) == (290, 305, 320)
    assert (r[102]["learn"], r[102]["learn_src"], r[102]["recipe_item"]) == (170, "seen", 0)  # item 53 is not in the game
    assert r[103]["learn"] == 0 and r[104]["learn"] == 0    # never above the cap
    assert "skill" not in r[101]


def test_the_committed_recipes_are_sane():
    raw = json.loads((ROOT / "shared" / "catalog" / "recipes.json").read_text("utf-8"))
    assert raw["cap"] == bc.SKILL_CAP and {r["profession"] for r in raw["recipes"]} <= set(bc.PROFESSIONS.values())
    assert all(0 <= r["learn"] <= bc.SKILL_CAP for r in raw["recipes"])
    assert all(r["yellow"] <= r["green"] <= r["grey"] for r in raw["recipes"])
    # Blizzard's own oddities: learned later than the recipe turns yellow
    assert sum(r["learn"] > r["yellow"] > 0 for r in raw["recipes"]) < 50


def test_run_twice_gives_the_same_bytes_and_keeps_what_was_seen(tmp_path):
    s = seen(items=[{"id": 77, "name": "Hidden Helm", "quality": 4}, {"id": 1, "name": "Wrong Name", "quality": 1}],
             instances={"900": {"name": "Höhle", "kind": "raid"}}, encounters={"3": {"name": "x", "instance": 900}},
             sources=[{"item": 77, "instance": 900, "encounter": 3, "count": 2, "first": 5, "last": 9, "exact": 1}])
    bc.run(tmp_path, "1.0", "2026-12-08", tables(), s)
    files = {f: f.read_bytes() for f in tmp_path.rglob("*") if f.is_file()}
    bc.run(tmp_path, "1.0", "2026-12-08", tables(), bc.load_seen(tmp_path / "shared/catalog/seen.json"))
    assert {f: f.read_bytes() for f in tmp_path.rglob("*") if f.is_file()} == files
    lua = (tmp_path / "addon/AmazingHub/Data/ItemCatalog.lua").read_text("utf-8")
    assert '[77]={"Hidden Helm",4,"",0,"",0},' in lua and '[1]={"Test Sword",3,"one-hand",60,"sword",1},' in lua
    src = (tmp_path / "addon/AmazingHub/Data/ItemSources.lua").read_text("utf-8")
    assert '[900]={"Cave","raid"},' in src and '[3]={"Third",900,2},' in src and "[77]={{900,3,2,9,1}}," in src
    # a new build with a renamed item: the note says so, what was seen stays
    bc.run(tmp_path, "1.1", "2026-12-09", tables("Better Sword"), bc.load_seen(tmp_path / "shared/catalog/seen.json"))
    note = (tmp_path / "docs/dev/catalog-changes/1.1.md").read_text("utf-8")
    assert "Test Sword → Better Sword (1)" in note and "before: build 1.0" in note
    assert "Hidden Helm" in (tmp_path / "addon/AmazingHub/Data/ItemCatalog.lua").read_text("utf-8")


def test_an_export_never_removes_anything():
    a = {"item": 1, "instance": 9, "encounter": 0, "count": 5, "first": 10, "last": 50, "exact": 1}
    old = seen(trainer={"5": 100}, sources=[a])
    new = seen(trainer={"6": 120}, sources=[{**a, "count": 2, "first": 20, "last": 90, "exact": 0}])
    m = bc.merge_seen(old, new)
    assert m["trainer"] == {"5": 100, "6": 120}
    assert m["sources"] == [{**a, "last": 90}]
    with pytest.raises(SystemExit):
        bc.merge_seen(old, {"something": "else"})


def test_size_limit_writes_nothing(tmp_path, monkeypatch):
    monkeypatch.setattr(bc, "MAX_LUA_BYTES", 100)
    with pytest.raises(SystemExit):
        bc.run(tmp_path, "1.0", "2026-12-08", tables(), seen())
    assert not list(tmp_path.rglob("*.lua"))


def test_newest_build_and_check(tmp_path, monkeypatch, capsys):
    text = json.dumps({"wow": [{"version": "9.9.9.1"}], "wowf": [{"version": "1.60.1.9999"}, {"version": "1.60.1.71309"}]})
    assert bc.newest_build(text) == "1.60.1.71309"
    bc.run(tmp_path, "1.0", "2026-12-08", tables(), seen())
    monkeypatch.setattr(bc, "ROOT", tmp_path)
    monkeypatch.setattr(bc, "newest_build", lambda: "1.1")
    assert bc.main(["--check"]) == 1 and "newest: 1.1" in capsys.readouterr().out
    monkeypatch.setattr(bc, "newest_build", lambda: "1.0")
    assert bc.main(["--check"]) == 0


def test_the_hub_recipes_without_a_level_are_found():
    text = "recipes = {\n        [2149] = {165,40,70,2302,1,0,0,0,0,3,0,2560,{2318,2}},\n" \
           "        [2158] = {165,95,125,2307,1,0,65,0,0,2,2406,2560,{2318,7}},\n"
    assert bc.upstream_unknown(text) == {2149}


def test_public_lists_fill_what_the_files_hide_and_give_way_to_what_was_seen(tmp_path):
    t = tables()
    t["Item"] += [{"ID": "80", "ClassID": "4", "SubclassID": "3", "InventoryType": "1"},
                  {"ID": "81", "ClassID": "2", "SubclassID": "7", "InventoryType": "13"},
                  {"ID": "82", "ClassID": "15", "SubclassID": "0", "InventoryType": "0"}]
    listed = {"version": 1, "drops": [{"instance": 900, "encounter": 3, "items": [
        {"id": 80, "name": "Listed Helm", "by": ["a"]}, {"id": 81, "name": "Listed Blade", "by": ["a"]},
        {"id": 82, "name": "Listed Token", "by": ["a"]}, {"id": 1, "name": "Other Name", "by": ["a"]}]}]}
    s = seen(items=[{"id": 81, "name": "Seen Blade", "quality": 4}], instances={"900": {"name": "Cave", "kind": "raid"}},
             sources=[{"item": 81, "instance": 900, "encounter": 3, "count": 2, "first": 5, "last": 9, "exact": 1}])
    made = {i["id"]: i for i in bc.run(tmp_path, "1.0", "2026-12-26", t, s, listed)["items"]}
    assert (made[80]["name"], made[80]["slot"], made[80]["kind"], made[80]["listed"]) == ("Listed Helm", "head", "mail", True)
    assert (made[81]["name"], made[81]["quality"], made[81]["slot"]) == ("Seen Blade", 4, "one-hand")
    assert made[1]["name"] == "Test Sword" and 82 not in made       # the files win; a token cannot be worn
    names = json.loads((tmp_path / "shared/catalog/names.json").read_text("utf-8"))["names"]
    assert names["82"] == "Listed Token" and names["81"] == "Seen Blade"
    src = (tmp_path / "addon/AmazingHub/Data/ItemSources.lua").read_text("utf-8")
    assert '[82]="Listed Token",' in src and '[80]="' not in src
    assert "[80]={{900,3,0,0,0}}," in src and "[81]={{900,3,2,9,1}}," in src and '[3]={"Third",900,2},' in src


def test_the_committed_public_list_fits_the_game_files():
    cat = ROOT / "shared" / "catalog"
    listed = json.loads((cat / "listed.json").read_text("utf-8"))
    bosses = {i["id"]: {b["id"] for b in i["bosses"]} for i in json.loads((cat / "instances.json").read_text("utf-8"))["instances"]}
    names = json.loads((cat / "names.json").read_text("utf-8"))["names"]
    for d in listed["drops"]:
        assert d["encounter"] == 0 or d["encounter"] in bosses[d["instance"]]
        assert len({i["id"] for i in d["items"]}) == len(d["items"])
        for i in d["items"]:
            assert str(i["id"]) in names and i["by"] and set(i["by"]) <= set(listed["lists"])
    # every boss of the three open raids has a list
    for raid in (249, 2981, 3052):
        assert bosses[raid] <= {d["encounter"] for d in listed["drops"] if d["instance"] == raid}


def test_a_random_ending_is_not_part_of_an_items_name():
    items = bc.add_hidden_items([], {}, seen(items=[{"id": 1, "name": "Silk Crown of the Owl", "quality": 2},
                                                    {"id": 2, "name": "Mail Belt of Intellect", "quality": 3},
                                                    {"id": 3, "name": "Hands of the Exalted Herald", "quality": 3},
                                                    {"id": 4, "name": "Cloak of the Wolf", "quality": 4}]), {"drops": []}, {"Item": []})
    assert [i["name"] for i in items] == ["Silk Crown", "Mail Belt", "Hands of the Exalted Herald", "Cloak of the Wolf"]


def test_every_listed_raid_item_has_its_quality():
    """White names on the wishlist page (admin, 2026-12-29): an item only a public list names is epic, not plain."""
    cat = ROOT / "shared" / "catalog"
    items = {i["id"]: i["quality"] for i in json.loads((cat / "items.json").read_text("utf-8"))["items"]}
    other = {int(k): v for k, v in json.loads((cat / "names.json").read_text("utf-8"))["quality"].items()}
    ids = {i["id"] for d in json.loads((cat / "listed.json").read_text("utf-8"))["drops"] for i in d["items"]}
    assert all({**other, **items}.get(i, 0) >= 2 for i in ids) and all(items[i] == 4 for i in ids & items.keys())
    assert other[266436] == 5 and other[279040] == 4 and other[277172] == 3, "Undying Leaf, a tier token, a shard"
    lua = (ROOT / "addon/AmazingHub/Data/ItemSources.lua").read_text("utf-8").split("quality = {")[1]
    assert all(f"[{i}]={other[i]}," in lua for i in ids - items.keys())
    assert "[16665]=1," in lua and "[7080]=1," not in lua, "a hunter's green book can be wished for, a material not"
