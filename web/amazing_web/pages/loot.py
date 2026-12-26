"""Points, loot history, wishlists and the item database."""

from __future__ import annotations

from .. import catalog
from ..core import GUEST, OFFICER, VERIFIED, Ctx, local, now, page
from ..raidweek import mkey

SLOTS = {"INVTYPE_HEAD": "Head", "INVTYPE_NECK": "Neck", "INVTYPE_SHOULDER": "Shoulder", "INVTYPE_CLOAK": "Back", "INVTYPE_CHEST": "Chest",
         "INVTYPE_ROBE": "Chest", "INVTYPE_WRIST": "Wrist", "INVTYPE_HAND": "Hands", "INVTYPE_WAIST": "Waist", "INVTYPE_LEGS": "Legs",
         "INVTYPE_FEET": "Feet", "INVTYPE_FINGER": "Finger", "INVTYPE_TRINKET": "Trinket", "INVTYPE_WEAPON": "One-hand",
         "INVTYPE_2HWEAPON": "Two-hand", "INVTYPE_WEAPONMAINHAND": "Main hand", "INVTYPE_WEAPONOFFHAND": "Off hand",
         "INVTYPE_SHIELD": "Shield", "INVTYPE_HOLDABLE": "Held in off-hand", "INVTYPE_RANGED": "Ranged", "INVTYPE_RANGEDRIGHT": "Ranged",
         "INVTYPE_THROWN": "Thrown", "INVTYPE_RELIC": "Relic", "INVTYPE_BAG": "Bag", "INVTYPE_TABARD": "Tabard", "INVTYPE_BODY": "Shirt"}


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
    return c.render("loot.html", title="Points", rows=rows, mine=mine,
                    log=_entries(g, g.points_log(c.member, 15)) if c.member else [],
                    guild_log=_entries(g, g.points_log(None, 30)) if c.level >= OFFICER else [],
                    top=max((r["current"] or 0 for r in rows), default=0))


@page("/loot/history", level=VERIFIED)
def history(c: Ctx):
    who, per, pg = mkey(c.q("who")), 50, max(0, c.qi("page"))
    rows = c.guild.loot(member=who or None, limit=per + 1, offset=pg * per, min_quality=c.qi("q", 3))
    return c.render("loot_history.html", title="Loot history", rows=rows[:per], more=len(rows) > per, pg=pg, who=who,
                    who_name=c.guild.name(who) if who else "", q=c.qi("q", 3))


@page("/loot/wishlist", level=VERIFIED, methods=("GET", "POST"))
def wishlist(c: Ctx):
    if not c.member:
        return c.deny(VERIFIED) if c.looking else c.not_found("wishlist")
    if c.request.method == "POST":
        if not c.on("wishlist_web"):
            return c.redirect("/loot/wishlist", "Wishlist changes on the website are switched off.", "warn")
        item = c.fi("item")
        if c.f("remove") and item:
            c.db.x("INSERT INTO wishes(member, item_id, item_name, offspec, at, removed) VALUES(?,?,?,?,?,1) ON CONFLICT(member, item_id)"
                   " DO UPDATE SET removed=1, at=excluded.at", (c.member, item, catalog.name_of(item), 0, now()))
            return c.redirect("/loot/wishlist", "Removed.")
        if item and (item in catalog.items() or item in catalog.names()):
            if len(c.guild.wishlist(c.member)) >= 30:
                return c.redirect("/loot/wishlist", "A wishlist holds 30 items at most.", "warn")
            c.db.x("INSERT INTO wishes(member, item_id, item_name, offspec, at, removed) VALUES(?,?,?,?,?,0) ON CONFLICT(member, item_id)"
                   " DO UPDATE SET removed=0, offspec=excluded.offspec, at=excluded.at",
                   (c.member, item, catalog.name_of(item), int(bool(c.f("offspec"))), now()))
            return c.redirect(local(c.f("back"), "/loot/wishlist"), f"{catalog.name_of(item)} is on your wishlist.")
        return c.redirect("/loot/wishlist", "Pick an item from the list that appears while you type.", "warn")
    return c.render("wishlist.html", title="My wishlist", wishes=c.guild.wishlist(c.member))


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
        count: dict[int, int] = {}
        for r in g.db.a("SELECT item_id, COUNT(*) n FROM wishes WHERE guild=? GROUP BY item_id", (g.key,)):
            count[r["item_id"]] = r["n"]
        wished = sorted(count.items(), key=lambda kv: -kv[1])[:12]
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
                    winners=g.loot(item_id=i, limit=30) if verified else [], wishers=wishers if c.level >= OFFICER else [],
                    wish_count=len(wishers), mine=mine, stock=g.bank["stock"].get(i, 0) if verified else 0)
