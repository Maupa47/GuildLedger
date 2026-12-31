"""tools/build-raid-buffs.py: which spells land in the raid lead window's lists. Made-up tables."""
import importlib.util
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("build_raid_buffs", ROOT / "tools" / "build-raid-buffs.py")
brb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(brb)


def tables():
    spells = {1: "Mark of the Wild", 2: "Mark of the Wild", 10: "Flask of Tests", 11: "Short Flask", 17624: "Petrification",
              20: "Elixir of Tests", 21: "Elixir of Seeing", 22: "Elixir of Beginners", 30: "Well Fed", 31: "Snack", 40: "Juju Test"}
    items = {100: (0, 3, 60, 10), 101: (0, 3, 60, 11), 102: (0, 3, 60, 17624), 103: (0, 2, 50, 20), 104: (0, 2, 50, 21),
             105: (0, 2, 10, 22), 12451: (0, 8, 55, 40)}
    lasts = {10: 2, 17624: 2, 20: 2, 21: 2, 22: 2}
    return {
        "SpellName": [{"ID": str(i), "Name_lang": n} for i, n in spells.items()],
        "SkillLineAbility": [{"Spell": "1"}],
        "SpellDuration": [{"ID": "1", "Duration": "60000"}, {"ID": "2", "Duration": "3600000"}],
        "SpellMisc": [{"SpellID": str(s), "DurationIndex": str(lasts.get(s, 1))} for s in spells],
        "SpellEffect": [{"SpellID": str(s), "EffectAura": "44" if s == 21 else "29"} for s in spells],
        "Item": [{"ID": str(i), "ClassID": str(v[0]), "SubclassID": str(v[1])} for i, v in items.items()],
        "ItemSparse": [{"ID": str(i), "RequiredLevel": str(v[2])} for i, v in items.items()],
        "ItemEffect": [{"ID": str(i), "SpellID": str(v[3])} for i, v in items.items()],
        "ItemXItemEffect": [{"ItemID": str(i), "ItemEffectID": str(i)} for i in items],
    }


def test_the_rules():
    lists = brb.build(tables())
    assert lists["motw"] == [1], "a spell of that name no class learns is left out"
    assert lists["flask"] == [10], "long ones only, and never the one that turns to stone"
    assert lists["elixir"] == [20, 40], "a raid stat, high level, or named by hand"
    assert lists["food"] == [30]


def test_the_committed_lists_are_sane():
    text = (ROOT / "addon" / "AmazingHub" / "Data" / "RaidBuffs.lua").read_text("utf-8")
    sizes = {k: len(re.findall(r"^\[\d+\]", body, re.M)) for k, body in re.findall(r"^([a-z]+) = \{\n(.*?)^\},", text, re.M | re.S)}
    assert set(sizes) == {*brb.CLASS_BUFFS, "flask", "elixir", "food"}
    assert all(sizes.values()) and sizes["flask"] < 20 and sizes["elixir"] < 80
