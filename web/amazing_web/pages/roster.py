"""The roster and a character's page."""

from __future__ import annotations

from .. import badges
from ..blizzard import BOTTOM, LEFT, RIGHT, Blizzard
from ..core import OFFICER, VERIFIED, Ctx, many, now, page
from ..raidweek import mkey

# key -> (title, shown by default, lowest level, how it sorts first: True = A to Z / lowest first)
COLUMNS: dict[str, tuple[str, bool, int, bool]] = {
    "class": ("Class", True, VERIFIED, True), "level": ("Level", True, VERIFIED, False),
    "rank": ("Rank", True, VERIFIED, True), "profs": ("Professions", True, VERIFIED, True),
    "raids": ("Raids", True, VERIFIED, False), "seen": ("Last seen", True, VERIFIED, False),
    "points": ("Points", False, VERIFIED, False), "main": ("Main and alts", False, VERIFIED, True),
    "joined": ("Joined", False, VERIFIED, True), "discord": ("Discord", True, OFFICER, False),
}
LAST = "\uffff"       # sorts an empty cell after every name
SORTS = {
    "name": lambda r: r["member"], "class": lambda r: r["class_name"] or LAST, "level": lambda r: r["level"] or 0,
    "rank": lambda r: r["rank_index"] if r["rank_index"] is not None else 99,
    "profs": lambda r: ", ".join(p["name"] for p in r["profs"]) or LAST, "raids": lambda r: r["raids"],
    "seen": lambda r: r["last_seen"] or 0, "points": lambda r: r["points"] if r["points"] is not None else -1e9,
    "main": lambda r: r["main_name"].lower() if r["main"] else r["member"], "joined": lambda r: r["first_seen"] or 9e12,
    "discord": lambda r: r["linked"],
}


def columns(c: Ctx) -> list[str]:
    """The member's own columns in their order; the usual ones until they chose."""
    allowed = [k for k, col in COLUMNS.items() if c.level >= col[2]]
    mine = c.pref("roster_cols")
    if isinstance(mine, list):
        return [k for k in dict.fromkeys(mine) if k in allowed]
    return [k for k in allowed if COLUMNS[k][1]]


@page("/roster", level=VERIFIED)
def roster(c: Ctx):
    g = c.guild
    points = {s["member"]: s["current"] for s in g.standings}
    by_member: dict[str, list[dict]] = {}
    for p in g.profs:
        if not p["secondary"]:                      # the column shows the main professions; cooking, first aid and fishing are on the character's page
            by_member.setdefault(p["member"], []).append(p)
    rows = []
    for m in g.members:
        own = g.owner(m["member"])
        rows.append({**m, "main": own if own != m["member"] else None, "main_name": g.name(own),
                     "alts": len(g.chars_of.get(m["member"], [])),
                     "raids": g.attendance.get(m["member"], 0) if own == m["member"] else 0,
                     "points": points.get(own), "linked": m["member"] in g.uid_by_member or own in g.uid_by_member,
                     "profs": by_member.get(m["member"], [])})
    cls, rank, view = c.q("class"), c.q("rank"), c.q("view")
    if cls:
        rows = [r for r in rows if r["cls"] == cls]
    if rank.isdigit():
        rows = [r for r in rows if r["rank_index"] == int(rank)]
    if view == "mains":
        rows = [r for r in rows if not r["main"]]
    sort = c.q("sort", "rank")
    sort = sort if sort in SORTS else "rank"
    first_asc = {k: (True if k == "name" else COLUMNS[k][3]) for k in SORTS}
    asc = {"asc": True, "desc": False}.get(c.q("dir"), first_asc[sort])
    rows.sort(key=lambda r: r["member"])
    rows.sort(key=SORTS[sort], reverse=not asc)
    shown = columns(c)
    classes = sorted({(m["cls"], m["class_name"]) for m in g.members if m["cls"]}, key=lambda kv: kv[1])
    ranks = sorted({(m["rank_index"], m["rank_name"]) for m in g.members if m["rank_index"] is not None})
    by_class: dict[str, int] = {}
    for m in g.members:
        if (m["level"] or 0) >= 60:
            by_class[m["cls"]] = by_class.get(m["cls"], 0) + 1
    offered = [k for k, col in COLUMNS.items() if c.level >= col[2]]
    return c.render("roster.html", title="Roster", rows=rows, classes=classes, ranks=ranks, sort=sort, asc=asc,
                    first_asc=first_asc, cls=cls, rank=rank, view=view, total=len(g.members),
                    by_class=sorted(by_class.items(), key=lambda kv: -kv[1]), sixty=sum(by_class.values()), cols=shown,
                    titles={k: v[0] for k, v in COLUMNS.items()}, choose=shown + [k for k in offered if k not in shown],
                    own_cols=isinstance(c.pref("roster_cols"), list))


@page("/roster/columns", level=VERIFIED, methods=("POST",))
def roster_columns(c: Ctx):
    """Which columns the member wants, in which order. "Reset" forgets the choice."""
    if c.f("reset"):
        c.set_pref("roster_cols", None)
        return c.redirect("/roster", "The usual columns are back.")
    allowed = {k for k, col in COLUMNS.items() if c.level >= col[2]}
    c.set_pref("roster_cols", [k for k in dict.fromkeys(many(c.form.get("col"))) if k in allowed])
    return c.redirect("/roster", "Your columns are saved.")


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
        profs=g.profs_of(m["member"]), balance=g.balance(m["member"]),
        log=g.points_log(m["member"], 8) if (mine or c.level >= OFFICER) else [],
        loot=g.loot(member=m["member"], limit=12), attended=g.attendance.get(own, 0),
        raids=[r for r in g.raids(limit=60) if any(mkey(p) in ([own] + g.chars_of.get(own, [])) for p in r["players"])][:6],
        badges=badges.of(g, c.db, m["member"]),
        wishes=g.wishlist(m["member"]) if (mine or c.level >= OFFICER or (c.level >= VERIFIED and c.on("wishlist_all"))) else None,
        notes=c.db.w("SELECT * FROM notes WHERE member=? ORDER BY at DESC", (own,)) if c.level >= OFFICER else [],
        signup=g.signups.get(own) if (mine or c.level >= OFFICER) else None)
