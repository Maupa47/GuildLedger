"""Item and recipe catalogue for WoW: Forever (docs/dev/archive/PLAN_COMMUNITY.md phase C, W20).

Source: Blizzard's game tables as exported by wago.tools (product `wowf`), one CSV per table:
    https://wago.tools/db2/<Table>/csv?build=<build>
Forever ships no Encounter Journal tables (JournalInstance/JournalEncounter/JournalEncounterItem are missing for
every Forever build, checked 2026-11-24), so there is no "which boss drops what" here: the hub learns that from
loot players see. Raids that are not open yet are encrypted in the exports; run this again after they open.

Three kinds of fact (docs/dev/archive/database-instructions.md 4): `files`, replaced whole at every run; `seen`, what the
guild saw itself (shared/catalog/seen.json: drops, trainer levels, items the files hide), which no run ever removes; and
`listed`, which boss drops what by public loot lists (shared/catalog/listed.json, edited by hand; admin, 2026-12-26).
The files keep raid items without a name even after the raid opened (`Item` has slot and kind, `ItemSparse` no row): their
names come from `seen`, else from `listed`.

Writes:
    addon/AmazingHub/Data/ItemCatalog.lua  equippable items, uncommon or better, Forever only
    addon/AmazingHub/Data/RecipeLearn.lua  skill to learn a recipe, where the hub's own recipe data has none
    addon/AmazingHub/Data/ItemSources.lua  where the guild saw items drop
    shared/catalog/items.json              the same items, for the bot
    shared/catalog/recipes.json            profession recipes: skill numbers, materials, item made
    shared/catalog/names.json              every item's English name by ID, for the bot (bank, materials)
    shared/catalog/instances.json          dungeons and raids with their bosses, by ID
    docs/dev/catalog-changes/<build>.md    what changed against the files before

    python tools/build-catalog.py                       the pinned build again (BUILD below)
    python tools/build-catalog.py --build latest        the newest Forever build
    python tools/build-catalog.py --seen export.json    first take over what /catalog export gave
    python tools/build-catalog.py --check               is there a newer build? (exit code 1 when behind)
    --cache DIR keeps the downloaded tables (outside git)

Data © Blizzard Entertainment; exports by wago.tools. Standard library only.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import io
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PRODUCT = "wowf"
SKILL_CAP = 300  # where professions end on Forever; every output's header carries it, nothing else knows it
TABLES = ["ItemSparse", "Item", "SkillLine", "SkillLineAbility", "SpellEffect", "SpellReagents", "SpellName",
          "ItemEffect", "ItemXItemEffect", "Map", "DungeonEncounter"]
# The professions the hub lists (upstream's tools/prof_catalog.py).
PROFESSIONS = {129: "First Aid", 164: "Blacksmithing", 165: "Leatherworking", 171: "Alchemy", 182: "Herbalism",
               185: "Cooking", 186: "Mining", 197: "Tailoring", 202: "Engineering", 333: "Enchanting", 356: "Fishing",
               393: "Skinning"}
RECIPE_CLASS, LEARN_TRIGGER = 9, 6   # Item.ClassID of a recipe; ItemEffect.TriggerType "learn"
KINDS = {(4, 1): "cloth", (4, 2): "leather", (4, 3): "mail", (4, 4): "plate", (2, 0): "axe", (2, 1): "axe", (2, 2): "bow",
         (2, 3): "gun", (2, 4): "mace", (2, 5): "mace", (2, 6): "polearm", (2, 7): "sword", (2, 8): "sword",
         (2, 10): "staff", (2, 13): "fist weapon", (2, 15): "dagger", (2, 16): "thrown", (2, 18): "crossbow",
         (2, 19): "wand", (2, 20): "fishing pole"}
CREATE_ITEM = 24
MIN_QUALITY = 2                 # uncommon
MAX_LUA_BYTES = 400 * 1024
MAX_DATA_BYTES = 150 * 1024      # each other data file
SLOTS = {1: "head", 2: "neck", 3: "shoulder", 4: "shirt", 5: "chest", 6: "waist", 7: "legs", 8: "feet", 9: "wrist",
         10: "hands", 11: "finger", 12: "trinket", 13: "one-hand", 14: "shield", 15: "ranged", 16: "back",
         17: "two-hand", 18: "bag", 19: "tabard", 20: "chest", 21: "main hand", 22: "off hand", 23: "held in off hand",
         24: "ammo", 25: "thrown", 26: "ranged", 28: "relic"}


def num(v) -> int:
    try:
        return int(float(v))
    except (TypeError, ValueError):
        return 0


def fetch(table: str, build: str, cache: Path | None) -> list[dict]:
    path = cache / f"{table}-{build}.csv" if cache else None
    if path and path.is_file():
        text = path.read_text("utf-8")
    else:
        url = f"https://wago.tools/db2/{table}/csv?build={build}"
        req = urllib.request.Request(url, headers={"User-Agent": "guildledger-catalog/1.0"})
        with urllib.request.urlopen(req, timeout=120) as r:
            text = r.read().decode("utf-8")
        if path:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, "utf-8")
    return list(csv.DictReader(io.StringIO(text)))


def newest_build(text: str | None = None) -> str:
    """The newest Forever build wago.tools has (its build list is newest first)."""
    if text is None:
        req = urllib.request.Request("https://wago.tools/api/builds", headers={"User-Agent": "guildledger-catalog/1.0"})
        with urllib.request.urlopen(req, timeout=60) as r:
            text = r.read().decode("utf-8")
    builds = [b["version"] for b in json.loads(text).get(PRODUCT, [])]
    if not builds:
        sys.exit(f"wago.tools lists no build of {PRODUCT}")
    return max(builds, key=lambda v: [num(x) for x in v.split(".")])


def pinned_build(root: Path) -> str:
    """The build the committed files were made from."""
    f = root / "shared" / "catalog" / "items.json"
    if not f.is_file():
        sys.exit("no catalogue yet: run with --build latest")
    return json.loads(f.read_text("utf-8"))["build"]


# ---------------------------------------------------------------------- what the guild saw (seen.json)

def empty_seen() -> dict:
    return {"version": 1, "trainer": {}, "instances": {}, "encounters": {}, "sources": [], "items": []}


def load_seen(path: Path) -> dict:
    seen = empty_seen()
    if path.is_file():
        seen.update(json.loads(path.read_text("utf-8")))
    return seen


def merge_seen(old: dict, new: dict) -> dict:
    """Everything of both: nothing the guild saw is dropped (only an estimate gives way). The export counts everything the archive holds, so for
    the same source the larger count and the later date win."""
    if new.get("version") != 1:
        sys.exit("that is not a file from /catalog export")
    out = {**empty_seen(), "trainer": {**old["trainer"], **new.get("trainer", {})},
           "instances": {**old["instances"], **new.get("instances", {})},
           "encounters": {**old["encounters"], **new.get("encounters", {})}}
    src, again = {}, {s["item"] for s in new.get("sources", [])}
    kept = [s for s in old["sources"] if s["exact"] or s["item"] not in again]  # a newer export corrects an estimate
    for s in [*kept, *new.get("sources", [])]:
        key = (s["item"], s.get("instance", 0), s.get("encounter", 0))
        have = src.get(key)
        src[key] = dict(s) if not have else {
            **s, "count": max(have["count"], s["count"]), "exact": max(have["exact"], s["exact"]),
            "first": min(have["first"], s["first"]), "last": max(have["last"], s["last"])}
    out["sources"] = [src[k] for k in sorted(src)]
    items = {i["id"]: i for i in old["items"]}
    items.update({i["id"]: i for i in new.get("items", [])})
    out["items"] = [items[k] for k in sorted(items)]
    return out


def build_items(t: dict) -> list[dict]:
    kind = {num(r["ID"]): r for r in t["Item"]}
    out = []
    for r in t["ItemSparse"]:
        iid, q = num(r["ID"]), num(r.get("OverallQualityID"))
        inv = num(r.get("InventoryType")) or num(kind.get(iid, {}).get("InventoryType"))
        name = (r.get("Display_lang") or "").strip()
        if not name or q < MIN_QUALITY or q > 5 or inv not in SLOTS or inv in (18, 19, 24):
            continue
        out.append({"id": iid, "name": name, "quality": q, "slot": SLOTS[inv], "ilvl": num(r.get("ItemLevel")),
                    "req": num(r.get("RequiredLevel")), "bind": num(r.get("Bonding")),
                    "kind": KINDS.get((num(kind.get(iid, {}).get("ClassID")), num(kind.get(iid, {}).get("SubclassID"))), "")})
    out.sort(key=lambda x: x["id"])
    return out


def load_listed(path: Path) -> dict:
    return json.loads(path.read_text("utf-8")) if path.is_file() else {"version": 1, "drops": []}


# The random ending of a green or blue drop ("Celestial Crown of the Owl"): the item itself has none.
RANDOM_END = re.compile(r" of (the (Tiger|Bear|Gorilla|Boar|Monkey|Falcon|Wolf|Eagle|Whale|Owl|Bandit|Champion|Sorcerer|Physician"
                        r"|Prophet|Invoker|Beast|Hierophant|Soldier|Elder)|Strength|Agility|Stamina|Intellect|Spirit|Power|Defense"
                        r"|Healing|(Arcane|Fiery|Frozen|Nature's|Shadow) Wrath)$")


def listed_quality(item: dict) -> int:
    """The quality of an item only a public list names. The lists do not give it, but what bosses of a raid drop is epic
    (every such item our raids saw, admin 2026-12-29). Another one: write "quality" into listed.json."""
    return num(item.get("quality")) or 4


def add_hidden_items(items: list[dict], names: dict[int, str], seen: dict, listed: dict, t: dict) -> list[dict]:
    """Items the files hide, by what the guild saw, else by the public lists (only what can be worn; purple
    unless the list says otherwise, listed_quality). Where the files know an item, the files win; slot and kind are always the files'."""
    have, rows = {i["id"] for i in items}, {num(r["ID"]): r for r in t["Item"]}

    def add(iid: int, name: str, quality: int, how: str) -> None:
        r = rows.get(iid, {})
        slot = SLOTS.get(num(r.get("InventoryType")), "")
        if iid in names or iid in have or not name or (how == "listed" and slot in ("", "bag", "tabard", "ammo")):
            return
        have.add(iid)
        items.append({"id": iid, "name": name, "quality": quality, "slot": slot, "ilvl": 0, "req": 0, "bind": 0,
                      "kind": KINDS.get((num(r.get("ClassID")), num(r.get("SubclassID"))), ""), how: True})
    for s in seen["items"]:
        name, quality = s.get("name") or "", s.get("quality") or 0
        add(s["id"], RANDOM_END.sub("", name) if quality in (2, 3) else name, quality, "seen")
    for d in listed["drops"]:
        for i in d["items"]:
            add(i["id"], i["name"], listed_quality(i), "listed")
    return sorted(items, key=lambda x: x["id"])


def build_instances(t: dict) -> list[dict]:
    bosses = {}
    for e in t["DungeonEncounter"]:
        bosses.setdefault(num(e["MapID"]), []).append(
            (num(e["OrderIndex"]), num(e["ID"]), (e.get("Name_lang") or "").strip()))
    out = []
    for m in t["Map"]:
        mid, kind, name = num(m["ID"]), num(m.get("InstanceType")), (m.get("MapName_lang") or "").strip()
        if kind in (1, 2) and name and mid in bosses:
            out.append({"id": mid, "name": name, "kind": "raid" if kind == 2 else "dungeon",
                        "size": num(m.get("MaxPlayers")),
                        "bosses": [{"id": b, "name": n} for _, b, n in sorted(set(bosses[mid]))]})
    return sorted(out, key=lambda x: x["id"])


def build_recipes(t: dict, seen: dict | None = None) -> list[dict]:
    trainer = {num(k): num(v) for k, v in (seen or {}).get("trainer", {}).items()}
    sparse = {num(r["ID"]): r for r in t["ItemSparse"]}
    recipe_items = {num(r["ID"]) for r in t["Item"] if num(r.get("ClassID")) == RECIPE_CLASS}
    effects = {num(r["ID"]): num(r["SpellID"]) for r in t["ItemEffect"] if num(r.get("TriggerType")) == LEARN_TRIGGER}
    teach = {}  # recipe spell -> [(required skill, item)]; an item without an ItemSparse row is not in the game
    for x in t["ItemXItemEffect"]:
        iid, spell = num(x["ItemID"]), effects.get(num(x["ItemEffectID"]))
        if spell and iid in recipe_items and iid in sparse:
            teach.setdefault(spell, []).append((num(sparse[iid].get("RequiredSkillRank")), iid))
    names = {num(r["ID"]): r["Name_lang"] for r in t["SpellName"]}
    made = {}
    for e in t["SpellEffect"]:
        if num(e.get("Effect")) == CREATE_ITEM and num(e.get("EffectItemType")):
            made.setdefault(num(e["SpellID"]), num(e["EffectItemType"]))
    reagents = {}
    for r in t["SpellReagents"]:
        mats = [[num(r[f"Reagent_{i}"]), num(r[f"ReagentCount_{i}"])] for i in range(8)
                if num(r.get(f"Reagent_{i}")) and num(r.get(f"ReagentCount_{i}"))]
        if mats:
            reagents[num(r["SpellID"])] = mats
    item_names = {num(r["ID"]): (r.get("Display_lang") or "").strip() for r in t["ItemSparse"]}
    out, seen = [], set()
    for r in t["SkillLineAbility"]:
        line, spell = num(r["SkillLine"]), num(r["Spell"])
        if line not in PROFESSIONS or spell in seen or spell not in reagents or num(r.get("AcquireMethod")) == 3:
            continue
        seen.add(spell)
        item = made.get(spell, 0)
        low, high = num(r.get("TrivialSkillLineRankLow")), num(r.get("TrivialSkillLineRankHigh"))
        found = sorted(teach.get(spell, []))
        learn = next((rank for rank, _ in found if 0 < rank <= SKILL_CAP), 0)
        src = "item" if learn else "none"
        if not learn and 0 < trainer.get(spell, 0) <= SKILL_CAP:
            learn, src = trainer[spell], "seen"
        out.append({"spell": spell, "name": names.get(spell) or item_names.get(item) or str(spell),
                    "profession": PROFESSIONS[line], "learn": learn, "learn_src": src, "yellow": low,
                    "green": (low + high) // 2, "grey": high, "recipe_item": found[0][1] if found else 0,
                    "item": item, "item_name": item_names.get(item, ""), "materials": reagents[spell]})
    out.sort(key=lambda x: (x["profession"], x["yellow"], x["name"], x["spell"]))
    return out


def lua_str(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def head(what: str, build: str, date: str) -> str:
    return (f"-- Amazing Hub: {what} GENERATED by tools/build-catalog.py from build {build} on {date}: do not edit.\n"
            f"-- Data (c) Blizzard Entertainment; exports by wago.tools. Profession cap {SKILL_CAP}.\n")


def render_lua(items: list[dict], build: str, date: str) -> str:
    rows = [f"[{i['id']}]={{{lua_str(i['name'])},{i['quality']},{lua_str(i['slot'])},{i['ilvl']},"
            f"{lua_str(i['kind'])},{i['bind']}}}," for i in items]
    return (head("item catalogue for WoW: Forever.", build, date)
            + "-- id = { name, quality, slot, item level, kind, binds (1 on pickup, 2 on equip) }\n"
            + f"AmazingHubItemCatalog = {{\nbuild = {lua_str(build)},\nitems = {{\n" + "\n".join(rows) + "\n}}\n")


def upstream_unknown(text: str) -> set[int]:
    """Recipes for which the hub's own data (Data/ProfCatalogForever.lua, field 7 reqSkill) has no skill to learn."""
    return {int(m.group(1)) for m in re.finditer(r"^\s*\[(\d+)\] = \{(?:-?\d+,){6}0,", text, re.M)}


def render_learn(recipes: list[dict], unknown: set[int], build: str, date: str) -> str:
    rows = [f"[{r['spell']}]={r['learn']}," for r in sorted(recipes, key=lambda r: r["spell"])
            if r["learn"] and r["spell"] in unknown]
    return (head("skill to learn a recipe, where the hub's recipe data has none.", build, date)
            + f"AmazingHubRecipeLearn = {{\ncap = {SKILL_CAP},\nlearn = {{\n" + "\n".join(rows) + "\n}}\n")


def render_sources(instances: list[dict], seen: dict, build: str, date: str, listed: dict | None = None,
                   unnamed: dict[int, str] | None = None, quality: dict[int, int] | None = None) -> str:
    files_i = {i["id"]: i for i in instances}
    order = {b["id"]: n for i in instances for n, b in enumerate(i["bosses"], 1)}
    files_b = {b["id"]: b["name"] for i in instances for b in i["bosses"]}
    used_i, used_b, items = set(), {}, {}
    for s in seen["sources"]:
        used_i.add(s.get("instance", 0))
        if s.get("encounter"):
            used_b[s["encounter"]] = s.get("instance", 0)
        items.setdefault(s["item"], []).append(s)
    for d in (listed or {}).get("drops", []):   # what the public lists say and the guild has not seen: 0 times
        inst, enc = d["instance"], d["encounter"]
        used_i.add(inst)
        if enc:
            used_b[enc] = inst
        for i in d["items"]:
            have = items.setdefault(i["id"], [])
            if not any(s.get("instance", 0) == inst and s.get("encounter", 0) == enc for s in have):
                have.append({"instance": inst, "encounter": enc, "count": 0, "last": 0, "exact": 0})
    out = [head("where items drop (shared/catalog/seen.json, listed.json).", build, date)
           + "-- items: id = { { instance, boss (0 = other), times seen (0 = only on a public loot list), last seen (unix),\n"
           + "-- exact (1) or estimated (0) }, ... }",
           "AmazingHubItemSources = {", "instances = {"]
    for i in sorted(used_i - {0}):
        s = seen["instances"].get(str(i), {})
        f = files_i.get(i, {})
        out.append(f"[{i}]={{{lua_str(f.get('name') or s.get('name') or str(i))},{lua_str(f.get('kind') or s.get('kind') or '')}}},")
    out += ["},", "bosses = {"]
    for b in sorted(used_b):
        s = seen["encounters"].get(str(b), {})
        out.append(f"[{b}]={{{lua_str(files_b.get(b) or s.get('name') or str(b))},{used_b[b]},{order.get(b, 99)}}},")
    out += ["},", "items = {"]
    for iid in sorted(items):
        src = sorted(items[iid], key=lambda s: (-s["count"], -s["last"], s.get("instance", 0), s.get("encounter", 0)))
        out.append(f"[{iid}]={{" + ",".join(
            f"{{{s.get('instance', 0)},{s.get('encounter', 0)},{s['count']},{s['last']},{s['exact']}}}" for s in src) + "},")
    out += ["},", "names = {   -- items with a source that ItemCatalog.lua does not have (tokens, recipes, books)"]
    out += [f"[{i}]={lua_str((unnamed or {})[i])}," for i in sorted(items) if i in (unnamed or {})]
    out += ["},", "quality = {   -- of the items under names"]
    out += [f"[{i}]={quality[i]}," for i in sorted(items) if i in (unnamed or {}) and i in (quality or {})]
    greens = {i["id"] for d in (listed or {}).get("drops", []) for i in d["items"] if (quality or {}).get(i["id"]) == 2}
    out += ["},", "greens = {   -- green, and still a boss's own drop: the public lists name them (a class book, a bag)"]
    out += [f"[{i}]=1," for i in sorted(greens)]
    return "\n".join(out) + "\n}}\n"


# ---------------------------------------------------------------------- what changed

def changes(old: dict, new: dict, what: str, key: str, watch: tuple[str, ...]) -> list[str]:
    a, b = ({r[key]: r for r in d.get(what, [])} for d in (old, new))
    gone, fresh = [a[k] for k in sorted(a.keys() - b.keys())], [b[k] for k in sorted(b.keys() - a.keys())]
    both = sorted(a.keys() & b.keys())
    renamed = [(a[k], b[k]) for k in both if a[k]["name"] != b[k]["name"]]
    moved = [(b[k], [f"{w} {a[k][w]} → {b[k][w]}" for w in watch if w in a[k] and a[k][w] != b[k].get(w)]) for k in both]
    moved = [(r, m) for r, m in moved if m]
    out = [f"## {what.capitalize()}", "", f"{len(b)} now, {len(a)} before: {len(fresh)} new, {len(gone)} gone, {len(renamed)}"
           f" renamed, {len(moved)} with changed numbers.", ""]
    for title, rows in (("New", [f"{r['name']} ({r[key]})" for r in fresh]),
                        ("Gone", [f"{r['name']} ({r[key]})" for r in gone]),
                        ("Renamed", [f"{x['name']} → {y['name']} ({y[key]})" for x, y in renamed]),
                        ("Changed", [f"{r['name']} ({r[key]}): {', '.join(m)}" for r, m in moved])):
        if rows:
            out += [f"### {title}", ""] + [f"- {x}" for x in rows[:200]]
            out += ([f"- … and {len(rows) - 200} more"] if len(rows) > 200 else []) + [""]
    return out


def run(root: Path, build: str, date: str, t: dict, seen: dict, listed: dict | None = None) -> dict:
    """Every output from the tables `t` and `seen`. Nothing is written when a file would be over its limit."""
    names = {num(r["ID"]): (r.get("Display_lang") or "").strip() for r in t["ItemSparse"]
             if (r.get("Display_lang") or "").strip()}
    listed = listed or {"version": 1, "drops": []}
    items = add_hidden_items(build_items(t), names, seen, listed, t)
    for s in [*seen["items"], *(i for d in listed["drops"] for i in d["items"])]:
        names.setdefault(s["id"], s.get("name") or str(s["id"]))
    in_catalog = {i["id"] for i in items}
    unnamed = {k: v for k, v in names.items() if k not in in_catalog}
    # how good those are: the game files say it, else our raids saw it, else the public list
    quality = {i["id"]: listed_quality(i) for d in listed["drops"] for i in d["items"]}
    quality.update({s["id"]: num(s["quality"]) for s in seen["items"] if s.get("quality") is not None})
    quality.update({num(r["ID"]): num(r["OverallQualityID"]) for r in t["ItemSparse"] if r.get("OverallQualityID") not in (None, "")})
    dropped = {s["item"] for s in seen["sources"]} | {i["id"] for d in listed["drops"] for i in d["items"]}
    quality = {k: quality[k] for k in sorted(dropped & quality.keys() & unnamed.keys())}
    recipes, instances = build_recipes(t, seen), build_instances(t)
    up = root / "addon" / "AmazingHub" / "Data" / "ProfCatalogForever.lua"
    unknown = upstream_unknown(up.read_text("utf-8")) if up.is_file() else set()
    data, cat = root / "addon" / "AmazingHub" / "Data", root / "shared" / "catalog"
    meta = {"build": build, "made": date, "cap": SKILL_CAP, "source": "wago.tools exports of Blizzard game data"}
    js = lambda d: json.dumps({**meta, **d}, ensure_ascii=False, separators=(",", ":"))  # noqa: E731
    out = {data / "ItemCatalog.lua": (render_lua(items, build, date), MAX_LUA_BYTES),
           data / "RecipeLearn.lua": (render_learn(recipes, unknown, build, date), MAX_DATA_BYTES),
           data / "ItemSources.lua": (render_sources(instances, seen, build, date, listed, unnamed, quality), MAX_DATA_BYTES),
           cat / "items.json": (js({"items": items}), 0), cat / "recipes.json": (js({"recipes": recipes}), 0),
           cat / "names.json": (js({"names": {str(k): v for k, v in sorted(names.items())},
                                    "quality": {str(k): v for k, v in quality.items()}}), 0),
           cat / "instances.json": (js({"instances": instances}), 0),
           cat / "seen.json": (json.dumps(seen, ensure_ascii=False, indent=1) + "\n", 0)}
    for f, (text, limit) in out.items():
        if limit and len(text.encode("utf-8")) > limit:
            sys.exit(f"{f.name} would be {len(text.encode('utf-8')) // 1024} KB, over the {limit // 1024} KB limit")
    log = root / "docs" / "dev" / "catalog-changes" / f"{build}.md"
    old = {w: json.loads((cat / f"{w}.json").read_text("utf-8")) if (cat / f"{w}.json").is_file() else {}
           for w in ("items", "recipes")}
    before = old["items"].get("build", "none")
    if not (before == build and log.is_file()):  # the same build again keeps the note of what it brought
        lines = [f"# Game data {build}", "", f"Made {date} by tools/build-catalog.py; before: build {before}.", ""]
        lines += changes(old["items"], {"items": items}, "items", "id", ("quality", "slot", "ilvl"))
        lines += changes(old["recipes"], {"recipes": recipes}, "recipes", "spell", ("learn", "yellow", "grey", "item"))
        out[log] = ("\n".join(lines).rstrip() + "\n", 0)
    for f, (text, _) in out.items():
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(text, "utf-8", newline="\n")
        if f.suffix == ".lua":
            print(f"  {f.name}: {len(text.encode('utf-8')) // 1024} KB")
    return {"items": items, "recipes": recipes, "instances": instances}


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--build", help="a build number, or 'latest' (default: the build of the committed files)")
    p.add_argument("--cache", type=Path)
    p.add_argument("--seen", type=Path, help="the file from /catalog export, merged into shared/catalog/seen.json")
    p.add_argument("--check", action="store_true", help="only compare with the newest build")
    args = p.parse_args(argv)
    if args.check:
        have, newest = pinned_build(ROOT), newest_build()
        print(f"catalogue: {have}, newest: {newest}" + ("" if have == newest else " -> run with --build latest"))
        return 0 if have == newest else 1
    build = pinned_build(ROOT) if not args.build else newest_build() if args.build == "latest" else args.build
    seen = load_seen(ROOT / "shared" / "catalog" / "seen.json")
    if args.seen:
        seen = merge_seen(seen, json.loads(args.seen.read_text("utf-8")))
    t = {name: fetch(name, build, args.cache) for name in TABLES}
    listed = load_listed(ROOT / "shared" / "catalog" / "listed.json")
    made = run(ROOT, build, dt.date.today().isoformat(), t, seen, listed)
    learn = sum(1 for r in made["recipes"] if r["learn"])
    print(f"build {build}: {len(made['items'])} items, {len(made['recipes'])} recipes ({learn} with the skill to learn),"
          f" {len(made['instances'])} dungeons and raids, {len(seen['sources'])} sources seen")
    return 0


if __name__ == "__main__":
    sys.exit(main())
