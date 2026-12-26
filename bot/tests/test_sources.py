"""Where items drop (docs/dev/archive/database-instructions.md B3, B4, B6): the time rule, seen drops, the export, /item.
Synthetic data only."""

import json

from guildledger import hubdata
from guildledger.svparse import parse
from guildledger_bot import catalog
from guildledger_bot.collection import loot, sources
from guildledger_bot.community import crafts, items
from guildledger_bot.store import Archive

G, T = "100200300", 1794420000
NEW = 99000001   # an item the game files do not have


def archive(tmp_path):
    a = Archive(tmp_path / "bot.db")
    a.db.execute("INSERT INTO guilds(guild, name) VALUES(?, 'Synthetic Guild')", (G,))
    return a


def raid(a, rid, inst, name, start, end, *bosses):
    a.db.execute("INSERT INTO raids(guild, id, instance_id, name, start_ts, end_ts, bosses) VALUES(?,?,?,?,?,?,?)",
                 (G, rid, inst, name, start, end, json.dumps([dict(zip(("id", "name", "ok", "t"), b)) for b in bosses])))


def award(a, lid, t, item, name="Item", raid_name=None):
    a.db.execute("INSERT INTO loot(guild, id, ts_utc, member, name, item_id, item_name, quality, raid)"
                 " VALUES(?,?,?,'alia testwood','Alia Testwood',?,?,4,?)", (G, lid, t, item, name, raid_name))


def got(a):
    sources.rebuild(a.db, G)
    return {(r["item_id"], r["instance_id"], r["encounter_id"]): (r["count"], r["exact"])
            for r in a.db.execute("SELECT * FROM item_sources")}


def test_the_time_rule(tmp_path):
    a = archive(tmp_path)
    raid(a, "r1", 900, "Cave", T, T + 7200, (1, "First", True, T + 1000), (2, "Second", False, T + 3000),
         (3, "Third", True, T + 5000))
    raid(a, "r2", 901, "Tower", T + 7000, T + 9000, (9, "Other", True, T + 7100))
    award(a, "a", T + 1500, 11)           # 500 s after First
    award(a, "b", T + 1700, 12)           # too late: the raid alone
    award(a, "c", T + 3100, 13)           # after a wipe
    award(a, "d", T + 500, 14)            # before the first kill
    award(a, "e", T + 7150, 15, raid_name="Cave")    # two raids overlap: the award names its own
    award(a, "f", T + 7150, 16)           # ... or else the newest kill of both
    award(a, "g", T - 5000, 17)           # no raid at all
    want = {(11, 900, 1): (1, 0), (12, 900, 0): (1, 0), (13, 900, 0): (1, 0), (14, 900, 0): (1, 0),
            (15, 900, 0): (1, 0), (16, 901, 9): (1, 0)}
    assert got(a) == want
    assert got(a) == want                 # again: the same


def hub(drops, trainer=""):
    return parse(f'AmazingHubDB = {{ ["Synthetic Guild-Forever"] = {{ ["packSeen"] = {{ ["trainerAt"] = {T},'
                 f' ["trainer"] = {{ {trainer} }}, ["drops"] = {{ {drops} }} }} }} }}')


def drop(t, e=3, b="Third", c=77, x=1, item=11):
    return (f'{{ ["t"] = {t}, ["i"] = 900, ["n"] = "Cave", ["k"] = "raid", ["e"] = {e}, ["b"] = "{b}", ["c"] = {c},'
            f' ["x"] = {x}, ["items"] = {{ {{ {item}, 4, "Item" }} }} }},')


def test_a_seen_drop_replaces_the_estimate(tmp_path):
    a = archive(tmp_path)
    raid(a, "r1", 900, "Cave", T, T + 7200, (1, "First", True, T + 1000), (3, "Third", True, T + 990))
    award(a, "a", T + 1500, 11)
    assert got(a) == {(11, 900, 1): (1, 0)}
    hubdata.import_hub(a.db, hub(drop(T + 1100)), {G: "Synthetic Guild"}, "Testa")
    hubdata.import_hub(a.db, hub(drop(T + 1310)), {G: "Synthetic Guild"}, "Second")   # the same corpse, another client
    assert got(a) == {(11, 900, 3): (1, 1)}
    hubdata.import_hub(a.db, hub(drop(T + 90000)), {G: "Synthetic Guild"}, "Testa")   # the next night
    assert got(a) == {(11, 900, 3): (2, 1)}


def test_upload_rows_and_bad_rows(tmp_path):
    a = archive(tmp_path)
    res = hubdata.import_hub(a.db, hub(drop(T), "[2387] = 120, [2389] = 5000"), {G: "Synthetic Guild"}, "Testa")
    assert (res.trainer, res.drops, res.skipped) == (1, 1, 1)
    pend = hubdata.pending(a.db, G)
    assert {k for k, _ in pend} == {"trainer", "drop"}
    b = archive(tmp_path / "b" if (tmp_path / "b").mkdir() is None else tmp_path)
    for kind, r in pend:
        hubdata.merge(b.db, G, kind, [r], "Testa")
    assert b.db.execute("SELECT instance, encounter, exact FROM drops").fetchone()[:] == ("Cave", "Third", 1)
    hubdata.mark_uploaded(a.db, G, pend)
    assert hubdata.pending(a.db, G) == []


def test_export_status_and_item(tmp_path):
    a = archive(tmp_path)
    raid(a, "r1", 900, "Cave", T, T + 7200, (1, "First", True, T + 1000))
    award(a, "a", T + 1500, NEW, "Brand New Blade")
    hubdata.merge(a.db, G, "trainer", [{"spell": 2387, "skill": 120, "seen": T}], "Testa")
    e = sources.export(a.db, G, now=T)
    assert e["version"] == 1 and e["trainer"] == {"2387": 120} and e["instances"]["900"]["name"] == "Cave"
    assert e["encounters"] == {"1": {"name": "First", "instance": 900}}
    assert e["sources"] == [{"item": NEW, "instance": 900, "encounter": 1, "count": 1, "first": T + 1500,
                             "last": T + 1500, "exact": 0}]
    assert e["items"] == [{"id": NEW, "name": "Brand New Blade", "quality": 4}]
    assert "does not know: 1 (Brand New Blade)" in items.status_text(a.db)
    assert items.search(a.db, "brand new") == [("Brand New Blade", NEW)]
    text = items.answer(a.db, items.resolve(a.db, "Brand New Blade"))
    assert "Cave, First: 1x" in text and "(estimated)" in text and "Won by: Alia Testwood" in text
    assert items.answer(a.db, 999999998) == items.NONE
    assert "Crafted: Linen Cloak (Tailoring" in items.answer(a.db, 2570)


def test_item_says_what_only_a_public_list_knows(tmp_path):
    a = archive(tmp_path)
    text = items.answer(a.db, items.resolve(a.db, "Dreamcaller's Visage"))
    assert "On public loot lists" in text and "- Hyjal Summit, Bandalar, Summit Guardian" in text
    raid(a, "r1", 2981, "Hyjal Summit", T, T + 7200, (3337, "Bandalar, Summit Guardian", True, T + 1000))
    award(a, "a", T + 1100, 278206)
    text = items.answer(a.db, 278206)
    assert "Where the guild saw it drop:" in text and "public loot lists" not in text


def test_loot_posts_name_the_boss(tmp_path):
    a = archive(tmp_path)
    raid(a, "r1", 900, "Cave", T, T + 7200, (1, "First", True, T + 1000))
    award(a, "a", T + 1500, 11, "Blade", "Cave")
    posts = []

    class Hook:
        def post(self, **kw):
            posts.append(kw)
    loot.LootPoster(a.db, Hook(), None, now=lambda: T + 5000).run(0)
    assert "got **[Blade]** (Cave, First)" in posts[0]["content"]


def test_recipe_words():
    r = {"yellow": 180, "green": 195, "grey": 210}
    assert catalog.steps(r, 300) == "orange to 180, yellow to 195, green to 210"
    assert catalog.steps({"yellow": 285, "green": 300, "grey": 315}, 300) == "orange to 285, then yellow"
    assert catalog.steps({"yellow": 280, "green": 295, "grey": 310}, 300) == "orange to 280, yellow to 295, then green"
    assert catalog.steps({"yellow": 315, "green": 320, "grey": 325}, 300) == "always orange"
    assert catalog.steps({"yellow": 0, "green": 0, "grey": 0}, 300) == ""
    assert catalog.meta()["cap"] == 300
    assert catalog.learn_text({"learn": 275}) == "learn 275" and catalog.learn_text({"learn": 0}) == "trainer"
    assert catalog.learn_text({"learn": 0, "recipe_item": 5}) == "recipe"
    assert all(r["learn"] <= 300 for r in catalog.recipes())


def test_craft_never_says_skill_1(tmp_path):
    a = archive(tmp_path)
    text = crafts.answer(a.db, 2387)
    assert "skill 1" not in text and ("(Tailoring, trainer)" in text or "(Tailoring, learn" in text)
