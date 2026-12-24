"""The roster and a character's page."""

from __future__ import annotations

from .. import badges
from ..blizzard import BOTTOM, LEFT, RIGHT, Blizzard
from ..core import OFFICER, VERIFIED, Ctx, now, page
from ..raidweek import mkey

SORTS = {"name": lambda m: m["member"], "level": lambda m: (-(m["level"] or 0), m["member"]),
         "rank": lambda m: (m["rank_index"] if m["rank_index"] is not None else 99, m["member"]),
         "class": lambda m: (m["class"] or "~", m["member"]), "raids": lambda m: (-m["raids"], m["member"]),
         "seen": lambda m: (-(m["last_seen"] or 0), m["member"])}


@page("/roster", level=VERIFIED)
def roster(c: Ctx):
    g = c.guild
    rows = []
    for m in g.members:
        own = g.owner(m["member"])
        rows.append({**m, "main": own if own != m["member"] else None, "alts": len(g.chars_of.get(m["member"], [])),
                     "raids": g.attendance.get(m["member"], 0) if own == m["member"] else 0,
                     "linked": m["member"] in g.uid_by_member or own in g.uid_by_member,
                     "profs": [p["name"] for p in g.profs if p["member"] == m["member"]]})
    cls, rank, view = c.q("class"), c.q("rank"), c.q("view")
    if cls:
        rows = [r for r in rows if r["cls"] == cls]
    if rank.isdigit():
        rows = [r for r in rows if r["rank_index"] == int(rank)]
    if view == "mains":
        rows = [r for r in rows if not r["main"]]
    sort = c.q("sort", "rank")
    rows.sort(key=SORTS.get(sort, SORTS["rank"]))
    classes = sorted({(m["cls"], m["class"]) for m in g.members if m["cls"]})
    ranks = sorted({(m["rank_index"], m["rank_name"]) for m in g.members if m["rank_index"] is not None})
    by_class = {}
    for m in g.members:
        if (m["level"] or 0) >= 60:
            by_class[m["cls"]] = by_class.get(m["cls"], 0) + 1
    return c.render("roster.html", title="Roster", rows=rows, classes=classes, ranks=ranks, sort=sort, cls=cls, rank=rank,
                    view=view, total=len(g.members), by_class=sorted(by_class.items(), key=lambda kv: -kv[1]),
                    sixty=sum(by_class.values()))


@page("/c/{name}", level=VERIFIED, methods=("GET", "POST"))
def character(c: Ctx):
    g = c.guild
    m = g.index.get(mkey(c.request.path_params["name"]))
    if not m:
        return c.not_found("character")
    own = g.owner(m["member"])
    mine = own == c.member and bool(c.member)
    if c.request.method == "POST":
        if c.level < OFFICER:
            return c.deny(OFFICER)
        if c.f("note"):
            c.db.x("INSERT INTO notes(member, text, by, name, at) VALUES(?,?,?,?,?)", (own, c.f("note", limit=1000), c.user["id"], c.name, now()))
        elif c.f("badge"):
            c.db.x("INSERT INTO awards(member, badge, note, by, at) VALUES(?,?,?,?,?)", (own, c.f("badge", limit=40), c.f("why", limit=200), c.name, now()))
            c.db.audit(c.user, "award", f"{own}: {c.f('badge', limit=40)}")
        elif c.f("del_note").isdigit():
            c.db.x("DELETE FROM notes WHERE id=?", (int(c.f("del_note")),))
        return c.redirect(f"/c/{m['name']}", "Saved.")
    family = [g.index[k] for k in [own] + g.chars_of.get(own, []) if k in g.index and k != m["member"]]
    bliz = None
    if c.on("blizzard"):
        bliz = Blizzard(c.db, c.cfg).character(m["name"])
    gear = (bliz or {}).get("gear") or {}
    return c.render(
        "character.html", title=m["name"], ch=m, own=own, mine=mine, family=family, is_main=own == m["member"],
        bliz=bliz, gear=gear, left=LEFT, right=RIGHT, bottom=BOTTOM,
        profs=[p for p in g.profs if p["member"] == m["member"]], balance=g.balance(m["member"]),
        log=g.points_log(m["member"], 8) if (mine or c.level >= OFFICER) else [],
        loot=g.loot(member=m["member"], limit=12), attended=g.attendance.get(own, 0),
        raids=[r for r in g.raids(limit=60) if any(mkey(p) in ([own] + g.chars_of.get(own, [])) for p in r["players"])][:6],
        badges=badges.of(g, c.db, m["member"]),
        wishes=g.wishlist(m["member"]) if (mine or c.level >= OFFICER) else None,
        notes=c.db.w("SELECT * FROM notes WHERE member=? ORDER BY at DESC", (own,)) if c.level >= OFFICER else [],
        signup=g.signups.get(own) if (mine or c.level >= OFFICER) else None)
