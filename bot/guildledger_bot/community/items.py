"""/item and /catalog (docs/dev/archive/database-instructions.md B3, B6): the item database in Discord."""

from __future__ import annotations

import io
import json
from typing import TYPE_CHECKING

import discord as dpy
from discord import app_commands

from .. import catalog
from ..collection import loot, sources
from . import bank, crafts
from .common import esc, is_officer, reply, ts

if TYPE_CHECKING:
    from ..client import LedgerBot

RECIPES_SHOWN = 3
NONE = "No item matches that. Start typing and pick one of the suggestions."


def search(db, text: str, limit: int = 25) -> list[tuple[str, int]]:
    """Suggestions: the catalogue's items, then items only the guild has seen."""
    out = [(catalog.label(i), int(i["id"])) for i in catalog.search_items(text, limit)]
    t, have = (text or "").strip().lower(), {i for _, i in out}
    g = loot.main_guild(db)
    if g and len(t) >= 2:
        out += [(i["name"][:100], i["id"]) for i in sources.unknown_items(db, g)
                if t in i["name"].lower() and i["id"] not in have]
    return out[:limit]


def resolve(db, text: str) -> int | None:
    t = (text or "").strip()
    if t.isdigit():
        return int(t) if len(t) <= 9 else None
    hits = search(db, t)
    exact = [i for label, i in hits if (catalog.name_of(i) or label).lower() == t.lower()]
    return exact[0] if exact else hits[0][1] if hits else None


def answer(db, item: int) -> str:
    g = loot.main_guild(db)
    i = catalog.items().get(item)
    name = catalog.name_of(item) or (loot.item_names(db, g).get(item) if g else None)
    if name is None and g:
        name = next((u["name"] for u in sources.unknown_items(db, g) if u["id"] == item and u["name"]), None)
    if name is None:
        return NONE
    facts = []
    if i:
        facts = [catalog.QUALITY.get(i["quality"]), i.get("kind"),
                 i.get("slot") if i.get("slot") != i.get("kind") else None,
                 f"item level {i['ilvl']}" if i.get("ilvl") else None,
                 {1: "binds on pickup", 2: "binds on equip"}.get(i.get("bind"))]
    facts = [f for f in facts if f]
    lines = [f"**{esc(name)}**" + (f" ({', '.join(facts)})" if facts else "")]
    src = sources.for_item(db, g, item) if g else []
    if src:
        lines.append("Where the guild saw it drop:")
        lines += [f"- {esc(sources.place(s) or '?')}: {s['count']}x, last {ts(s['last_ts'], 'd')}"
                  + ("" if s["exact"] else " (estimated)") for s in src[:5]]
    have = {(s["instance_id"], s["encounter_id"]) for s in src}
    listed = [s for s in catalog.listed().get(item, []) if (s["instance_id"], s["encounter_id"]) not in have]
    if listed:
        lines.append("On public loot lists, not seen by the guild yet:")
        lines += [f"- {esc(sources.place(s) or '?')}" for s in listed[:5]]
    made = [r for r in catalog.recipes() if r.get("item") == item]
    crafters = crafts._crafters(db) if made else []
    for r in made[:RECIPES_SHOWN]:
        n = sum(1 for c in crafters if int(r["spell"]) in c["spells"])
        lines.append(f"Crafted: {esc(r['name'])} ({esc(r['profession'])}, {catalog.learn_text(r)}), "
                     + (f"{n} crafter{'s' if n != 1 else ''} in the guild: `/craft`" if n else "nobody in the guild yet"))
    if not src and not listed and not made:
        lines.append("The guild has not seen it drop yet.")
    held = sum(bank._holdings(db)[0].get(item, {}).values())
    if held:
        lines.append(f"Guild bank: {held}")
    won = db.execute("SELECT name, ts_utc FROM loot WHERE guild=? AND item_id=? ORDER BY ts_utc DESC LIMIT 5",
                     (g, item)).fetchall() if g else []
    if won:
        lines.append("Won by: " + ", ".join(f"{esc(w['name'])} ({ts(w['ts_utc'], 'd')})" for w in won))
    return "\n".join(lines)[:1900]


def status_text(db) -> str:
    g = loot.main_guild(db)
    if g is None:
        return "No data yet."
    s = sources.status(db, g)
    unknown = s["unknown"]
    names = ", ".join(esc(i["name"] or str(i["id"])) for i in unknown[:10]) + (" …" if len(unknown) > 10 else "")
    return "\n".join([
        "**Item database**",
        f"Game version {s['build'] or '?'} (made {s['made'] or '?'}): {s['items']} items, {s['recipes']} recipes",
        f"Seen by the guild: {s['sources']} drop sources ({s['bosses']} with the boss), {s['trainer']} trainer levels",
        f"Newest raid night counted: {ts(s['newest'])}",
        f"Items the database does not know: {len(unknown)}" + (f" ({names})" if unknown else ""),
    ])[:1900]


def export_bytes(db) -> bytes | None:
    g = loot.main_guild(db)
    return json.dumps(sources.export(db, g), ensure_ascii=False, indent=1).encode("utf-8") if g else None


def register_items(bot: "LedgerBot") -> None:
    def db():
        return bot._archive.db

    async def choices(inter: dpy.Interaction, current: str):
        hits = await bot._db(search, db(), current)
        return [app_commands.Choice(name=label[:100] or str(i), value=str(i)) for label, i in hits]

    @bot.tree.command(name="item", description="An item: where the guild saw it drop, who crafts it, the guild bank")
    @app_commands.autocomplete(query=choices)
    @app_commands.describe(query="An item (start typing, names are suggested)")
    async def item(inter: dpy.Interaction, query: str):
        iid = await bot._db(resolve, db(), query)
        await reply(inter, NONE if iid is None else await bot._db(answer, db(), iid))

    group = app_commands.Group(name="catalog", description="Officers: the guild's item database", guild_only=True,
                               default_permissions=dpy.Permissions(manage_roles=True))

    @group.command(name="status", description="What the item database knows and what it is missing")
    async def status(inter: dpy.Interaction):
        await reply(inter, await bot._db(status_text, db()) if is_officer(inter) else "Only officers can use this.")

    @group.command(name="export", description="What the guild saw, as a file for the database's next update")
    async def export(inter: dpy.Interaction):
        if not is_officer(inter):
            await reply(inter, "Only officers can use this.")
            return
        data = await bot._db(export_bytes, db())
        if not data:
            await reply(inter, "No data yet.")
            return
        await reply(inter, "Save this file, then follow docs/dev/DATABASE.md.",
                    file=dpy.File(io.BytesIO(data), "seen.json"))

    bot.tree.add_command(group)
