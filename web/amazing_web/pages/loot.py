"""Points, loot history, wishlists and the item database."""

from __future__ import annotations

import json
from urllib.parse import urlencode

from .. import catalog, wear
from ..core import GUEST, OFFICER, VERIFIED, Ctx, local, now, page
from ..raidweek import mkey
from ..archive import WISHES_MAX, class_name
from .common import my_keys

SLOTS = {"INVTYPE_HEAD": "Head", "INVTYPE_NECK": "Neck", "INVTYPE_SHOULDER": "Shoulder", "INVTYPE_CLOAK": "Back", "INVTYPE_CHEST": "Chest",
         "INVTYPE_ROBE": "Chest", "INVTYPE_WRIST": "Wrist", "INVTYPE_HAND": "Hands", "INVTYPE_WAIST": "Waist", "INVTYPE_LEGS": "Legs",
         "INVTYPE_FEET": "Feet", "INVTYPE_FINGER": "Finger", "INVTYPE_TRINKET": "Trinket", "INVTYPE_WEAPON": "One-hand",
         "INVTYPE_2HWEAPON": "Two-hand", "INVTYPE_WEAPONMAINHAND": "Main hand", "INVTYPE_WEAPONOFFHAND": "Off hand",
         "INVTYPE_SHIELD": "Shield", "INVTYPE_HOLDABLE": "Held in off-hand", "INVTYPE_RANGED": "Ranged", "INVTYPE_RANGEDRIGHT": "Ranged",
         "INVTYPE_THROWN": "Thrown", "INVTYPE_RELIC": "Relic", "INVTYPE_BAG": "Bag", "INVTYPE_TABARD": "Tabard", "INVTYPE_BODY": "Shirt"}


# Bids, the 60/40 prices and soft reserves start on this day, as in the hub (Features/Loot/LootPack.lua, LP.START):
# 6 January 2027, 00:00 in the guild's time zone. Before it the page shows the fixed prices.
BIDS_START = 1799190000


def slot_name(slot) -> str:
    return SLOTS.get(str(slot), str(slot or "").replace("INVTYPE_", "").replace("_", " ").replace("-", " ").capitalize())


def _entries(g, rows: list[dict]) -> list[dict]:
    """Points entries with the character they were written for: its name as the game spells it and its class colour.
    (Admin, 2026-12-26: the list showed the boss only. All characters of a player share one balance, so the name says
    which one was there.)"""
    for p in rows:
        m = g.index.get(p["member"]) or {}
        p["who"], p["cls"] = p["name"] or m.get("name") or p["member"], m.get("cls", "")
    return rows


@page("/loot", level=GUEST)
def points(c: Ctx):
    g = c.guild
    rows = g.standings
    mine = g.balance(c.member) if c.member else None
    if c.level < VERIFIED:
        rows = [mine] if mine else []
    for r in rows:
        r["raids"] = g.attendance.get(r["member"], 0)
    return c.render("loot.html", title="Points", rows=rows, mine=mine, bids=now() >= BIDS_START,
                    log=_entries(g, g.points_log(c.member, 15)) if c.member else [],
                    guild_log=_entries(g, g.points_log(None, 30)) if c.level >= OFFICER else [],
                    top=max((r["current"] or 0 for r in rows), default=0))


@page("/loot/history", level=VERIFIED)
def history(c: Ctx):
    who, per, pg = mkey(c.q("who")), 50, max(0, c.qi("page"))
    rows = c.guild.loot(member=who or None, limit=per + 1, offset=pg * per, min_quality=c.qi("q", 3))
    return c.render("loot_history.html", title="Loot history", rows=rows[:per], more=len(rows) > per, pg=pg, who=who,
                    who_name=c.guild.name(who) if who else "", q=c.qi("q", 3))


WISH_FILTERS = ("raid", "boss", "q", "slot", "wear", "same")


@page("/loot/wishlist", level=VERIFIED, methods=("GET", "POST"))
def wishlist(c: Ctx):
    """One list per character: a member's own to change, the others' to read. The filters are for the character that is looked
    at (admin, 2026-12-31); the search looks in all raids."""
    if not c.member and c.looking:
        return c.deny(VERIFIED)
    g, post = c.guild, c.request.method == "POST"
    mine = sorted((k for k in my_keys(c) if (g.index.get(k) or {}).get("in_guild")), key=lambda k: (k != c.member, k))
    who = mkey(c.f("for") if post else c.q("for")) or (mine[0] if mine else "")
    see_all = c.on("wishlist_all") or c.level >= OFFICER
    own = who in mine
    if post:
        if not own:
            return c.deny(VERIFIED)
        here = "/loot/wishlist?" + urlencode({k: v for k, v in (("for", who), *((f, c.f(f)) for f in WISH_FILTERS)) if v})
        if not c.on("wishlist_web"):
            return c.redirect(here, "Wishlist changes on the website are switched off.", "warn")
        return _change_wish(c, who, local(c.f("back"), here))
    if who and not own and (not see_all or not (g.index.get(who) or {}).get("in_guild")):
        return c.deny(OFFICER) if not see_all else c.not_found("wishlist")
    raids = g.open_raids
    f = {k: c.q(k) for k in WISH_FILTERS}
    raid = 0 if f["raid"] == "all" else c.qi("raid") if c.qi("raid") in raids else next(iter(raids), 0)
    cls = (g.index.get(who) or {}).get("cls", "")
    wanted = _wish_filter(f, cls)
    same = f["same"] and cls
    wished = {}
    for i, rows in (g.wished if see_all else {}).items():
        rows = [w for w in rows if not same or w["cls"] == cls]
        if rows:
            wished[i] = {"n": len(rows), "held": [w["name"] for w in rows if w["reserved"]]}
    shown = []                                         # (heading, items) of what the filters leave
    for n, r in raids.items():
        for b, rows in r["bosses"].items():
            if f["q"] or not raid or (n == raid and f["boss"] in ("", b)):
                rows = [r2 for r2 in rows if wanted(r2["item_id"]) and (not same or r2["item_id"] in wished)]
                if rows:
                    shown.append((b if raid and not f["q"] else f"{r['name']}: {b}", rows))
    wishes = g.wishlist(who) if who else []
    others = [{"member": m, "name": g.name(m), "cls": g.index[m].get("cls", ""), "n": len(r["w"])} for m, r in g.wishlists.items()
              if r["w"] and (g.index.get(m) or {}).get("in_guild")] if see_all else []
    return c.render("wishlist.html", title="Wishlists", bids=now() >= BIDS_START, who=who, who_name=g.name(who) if who else "", own=own,
                    own_chars=[(k, g.name(k)) for k in mine], wishes=[w for w in wishes if wanted(w["item_id"])], total=len(wishes), have={w["item_id"] for w in wishes},
                    raids=raids, raid=raid, f=f, shown=shown, wished=wished, slots=[s[:2] for s in wear.SLOTS], who_class=class_name(cls), others=sorted(others, key=lambda r: r["name"]), max=WISHES_MAX)


def _wish_filter(f: dict, cls: str):
    """Is an item among what the search, the slot and "can wear" leave?"""
    words = f["q"].lower().split()

    def wanted(i: int) -> bool:
        item = {**(catalog.items().get(i) or {}), "name": catalog.name_of(i)}
        if f["slot"] and wear.slot_group(item) != f["slot"] or f["wear"] and not wear.can_wear(cls.upper(), item):
            return False
        text = f"{item['name']} {item.get('slot') or ''} {item.get('kind') or ''}".lower()
        return all(w in text for w in words)
    return wanted


def _change_wish(c: Ctx, who: str, back: str):
    g, item = c.guild, c.fi("item")
    held = g.wishlists.get(who, {"at": 0, "w": []})
    w = list(held["w"])
    at = w.index(item) if item in w else None
    name, act = catalog.name_of(item), c.f("act") or "add"
    if act == "add" and at is None:
        if not g.raid_item(item):
            return c.redirect(back, "Only items of the raids that are open.", "warn")
        if len(w) >= WISHES_MAX:
            return c.redirect(back, f"A wishlist holds {WISHES_MAX} items at most.", "warn")
        w.append(item)
        said = f"{name} is on the wishlist of {g.name(who)}."
    elif at is None or act == "add":
        return c.redirect(back)
    elif act == "remove":
        del w[at]
        said = f"{name} is removed."
    else:
        return c.redirect(back)
    w.sort(key=lambda i: i not in held.get("r", ()))    # the reserved ones first: a game client until 0.16.0 keeps only 30
    c.db.x("INSERT INTO wishlists(member, user_id, at, w) VALUES(?,?,?,?) ON CONFLICT(member) DO UPDATE SET"
           " user_id=excluded.user_id, at=excluded.at, w=excluded.w",
           (who, c.user["id"], max(now(), held["at"] + 1), json.dumps(w)))
    return c.redirect(back, said)


@page("/api/items", level=GUEST)
def api_items(c: Ctx):
    out = []
    for i in catalog.find_items(c.q("q"), 12):
        it = catalog.items().get(i) or {}
        out.append({"id": i, "name": catalog.name_of(i), "q": catalog.QUALITY.get(catalog.quality_of(i), "common"),
                    "slot": slot_name(it.get("slot")), "ilvl": it.get("ilvl")})
    return c.json(out)


@page("/items", level=GUEST)
def items(c: Ctx):
    g, q = c.guild, c.q("q")
    found = []
    for i in catalog.find_items(q, 60) if q else []:
        it = catalog.items().get(i) or {}
        found.append({"id": i, "name": catalog.name_of(i), "quality": catalog.quality_of(i), "slot": slot_name(it.get("slot")),
                      "ilvl": it.get("ilvl"), "req": it.get("req")})
    wished = []
    if c.level >= VERIFIED and not q:
        wished = sorted(((i, len(rows)) for i, rows in g.wished.items()), key=lambda kv: (-kv[1], kv[0]))[:12]
    drop_ids: dict[int, tuple[str, set[int]]] = {}
    for r in g.db.a("SELECT instance_id, instance_name, item_id FROM item_sources WHERE guild=?", (g.key,)):
        drop_ids.setdefault(r["instance_id"], (r["instance_name"] or "?", set()))[1].add(r["item_id"])
    for r in catalog.listed():
        drop_ids.setdefault(r["instance"], (r["instance_name"], set()))[1].add(r["item"])
    by_inst = {name: (i, len(ids)) for i, (name, ids) in sorted(drop_ids.items(), key=lambda kv: (-len(kv[1][1]), kv[1][0]))}
    inst = c.qi("instance")
    drops = g.drops_of(inst) if inst else {}
    return c.render("items.html", title="Items", q=q, found=found, wished=wished, by_inst=by_inst, inst=inst, drops=drops,
                    recent=g.loot(limit=12, min_quality=4) if c.level >= VERIFIED and not q and not inst else [],
                    known=len(catalog.items()))


@page("/item/{item_id:int}", level=GUEST)
def item(c: Ctx):
    g, i = c.guild, c.request.path_params["item_id"]
    it = catalog.items().get(i)
    if not it and i not in catalog.names():
        return c.not_found("item")
    recipes = []
    for r in catalog.recipes_by_item().get(i, []):
        recipes.append({**r, "crafters": g.crafters(int(r["spell"])) if c.level >= VERIFIED else [],
                        "mats": [(int(m[0]), int(m[1])) for m in r.get("materials") or []]})
    used = sorted(catalog.uses().get(i, []), key=lambda r: r.get("name") or "")[:14]
    verified = c.level >= VERIFIED
    wishers = g.wishers(i) if verified else []
    mine = c.member and any(w["item_id"] == i for w in g.wishlist(c.member)) if verified else False
    return c.render("item.html", title=catalog.name_of(i), i=i, it=it or {}, name=catalog.name_of(i), quality=catalog.quality_of(i),
                    slot=slot_name((it or {}).get("slot")), sources=g.sources(i), recipes=recipes, used=used,
                    winners=g.loot(item_id=i, limit=30) if verified else [], wishers=wishers if c.level >= OFFICER or c.on("wishlist_all") else [],
                    wish_count=len(wishers), mine=mine, can_wish=mine or g.raid_item(i), stock=g.bank["stock"].get(i, 0) if verified else 0)
