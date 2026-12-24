"""Badges and records, worked out from what the archive and the website hold (nothing is stored but officers' awards)."""

from __future__ import annotations

from .archive import Guild
from .db import DB, now
from .raidweek import mkey

TIERS = [(1, "First raid night", "bronze"), (10, "Ten raid nights", "bronze"), (25, "Twenty-five raid nights", "silver"),
         (50, "Fifty raid nights", "gold"), (100, "A hundred raid nights", "gold")]


def first_kill_crews(guild: Guild) -> dict[str, list[str]]:
    """player (main) -> the bosses whose first kill they were part of."""
    seen, out = set(), {}
    for r in sorted(guild.raids(limit=1000), key=lambda r: r["start_ts"]):
        new = [b["name"] for b in r["bosses"] if b.get("ok") and (r["instance_id"], b.get("name")) not in seen]
        seen.update((r["instance_id"], b.get("name")) for b in r["bosses"] if b.get("ok"))
        if new:
            for who in {guild.owner(mkey(p)) for p in r["players"]}:
                out.setdefault(who, []).extend(new)
    return out


def of(guild: Guild, db: DB, member: str, crews: dict | None = None) -> list[dict]:
    own = guild.owner(member)
    chars = [own] + guild.chars_of.get(own, [])
    out = []
    n = guild.attendance.get(own, 0)
    tier = [t for t in TIERS if n >= t[0]]
    if tier:
        out.append({"icon": "sword", "name": tier[-1][1], "tier": tier[-1][2], "text": f"{n} guild raid nights"})
    firsts = (crews if crews is not None else first_kill_crews(guild)).get(own, [])
    if firsts:
        out.append({"icon": "trophy", "name": "First kill" if len(firsts) == 1 else f"{len(firsts)} first kills", "tier": "gold",
                    "text": ", ".join(firsts[:6]) + ("…" if len(firsts) > 6 else "")})
    since = min((guild.index[c]["first_seen"] for c in chars if c in guild.index and guild.index[c]["first_seen"]), default=None)
    if since:
        days = (now() - since) // 86400
        if days >= 365:
            out.append({"icon": "crown", "name": f"{days // 365} year{'s' if days >= 730 else ''} with us", "tier": "gold", "text": ""})
        elif days >= 90:
            out.append({"icon": "star", "name": "Three months with us", "tier": "silver", "text": ""})
    recipes = sum(len(p["recipes"]) for p in guild.profs if p["member"] in chars)
    if recipes >= 150:
        out.append({"icon": "hammer", "name": "Master crafter", "tier": "gold", "text": f"{recipes} recipes"})
    elif recipes >= 50:
        out.append({"icon": "hammer", "name": "Crafter", "tier": "silver", "text": f"{recipes} recipes"})
    uid = next((guild.uid_by_member[c] for c in chars if c in guild.uid_by_member), None)
    if uid:
        pics = db.w1("SELECT COUNT(*) n FROM media WHERE user_id=? AND removed=0", (uid,))["n"]
        if pics >= 3:
            out.append({"icon": "image", "name": "Chronicler", "tier": "silver", "text": f"{pics} pictures in the gallery"})
    for a in db.w("SELECT badge, note, by, at FROM awards WHERE member=? ORDER BY at", (own,)):
        out.append({"icon": "star", "name": a["badge"], "tier": "gold", "text": a["note"] or f"awarded by {a['by']}"})
    return out


def records(guild: Guild, db: DB) -> list[dict]:
    """The hall of fame's lists: each {title, unit, rows: [(member, value)]} of mains."""
    def top(d: dict, n: int = 5):
        return sorted(((k, v) for k, v in d.items() if v and k in guild.index and guild.index[k]["in_guild"]), key=lambda kv: -kv[1])[:n]
    crews = first_kill_crews(guild)
    loot: dict[str, int] = {}
    for r in guild.db.a("SELECT member, COUNT(*) n FROM loot WHERE guild=? AND quality>=4 GROUP BY member", (guild.key,)):
        loot[guild.owner(r["member"])] = loot.get(guild.owner(r["member"]), 0) + r["n"]
    recipes: dict[str, int] = {}
    for p in guild.profs:
        recipes[guild.owner(p["member"])] = recipes.get(guild.owner(p["member"]), 0) + len(p["recipes"])
    gave: dict[str, int] = {}
    for r in guild.db.a("SELECT who, COUNT(*) n FROM bank_log WHERE guild=? AND kind='deposit' GROUP BY who", (guild.key,)):
        gave[guild.owner(mkey(r["who"]))] = gave.get(guild.owner(mkey(r["who"])), 0) + r["n"]
    old = {m["member"]: (now() - m["first_seen"]) // 86400 for m in guild.members
           if m["first_seen"] and guild.owner(m["member"]) == m["member"]}
    earned = {s["member"]: s["earned"] for s in guild.standings}
    return [
        {"title": "Most raid nights", "icon": "sword", "unit": "nights", "rows": top(guild.attendance)},
        {"title": "First kills", "icon": "trophy", "unit": "bosses", "rows": top({k: len(v) for k, v in crews.items()})},
        {"title": "Most points earned", "icon": "star", "unit": "points", "rows": top(earned)},
        {"title": "Most epics won", "icon": "gem", "unit": "epics", "rows": top(loot)},
        {"title": "Most recipes", "icon": "hammer", "unit": "recipes", "rows": top(recipes)},
        {"title": "Longest with us", "icon": "crown", "unit": "days", "rows": top(old)},
        {"title": "Gives to the bank", "icon": "vault", "unit": "deposits", "rows": top(gave)},
    ]
