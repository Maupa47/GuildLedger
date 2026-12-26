"""The officers' cockpit."""

from __future__ import annotations

import datetime as dt

from .. import reliability
from ..core import OFFICER, Ctx, now, page
from ..raidweek import RAIDS, week_of
from .common import week_view


@page("/officer", level=OFFICER, methods=("GET", "POST"))
def cockpit(c: Ctx):
    g = c.guild
    if c.request.method == "POST":
        act = c.f("act")
        if act in ("accept", "decline"):
            c.db.x("UPDATE applications SET state=?, decided_by=?, decided_at=?, note=? WHERE id=?",
                   ("accepted" if act == "accept" else "declined", c.name, now(), c.f("note", limit=300), c.fi("id")))
            c.db.audit(c.user, f"application {act}", str(c.fi("id")))
        elif act == "guest_add":
            uid, char = c.f("uid"), c.f("char", limit=48)
            if not uid.isdigit() or len(uid) < 15 or len(char) < 2:
                return c.redirect("/officer#guests", "A guest needs a Discord id (the long number) and the character's name.", "warn")
            c.db.x("INSERT INTO roles(user_id, role, by, at, note) VALUES(?, 'guest', ?, ?, ?) ON CONFLICT(user_id, role) DO UPDATE SET note=excluded.note, at=excluded.at",
                   (int(uid), c.user["id"], now(), char))
            c.db.audit(c.user, "guest accepted", f"{uid} as {char}")
        elif act == "guest_remove":
            c.db.x("DELETE FROM roles WHERE user_id=? AND role='guest'", (c.fi("uid"),))
            c.db.audit(c.user, "guest removed", str(c.fi("uid")))
        elif act in ("lead_add", "lead_remove"):
            uid = g.uid_by_member.get(c.f("member")) if act == "lead_add" else c.fi("uid")
            if not uid:
                return c.redirect("/officer#leads", "That character is not linked to Discord yet, so the website cannot know who it is.", "warn")
            if act == "lead_add":
                c.db.x("INSERT OR IGNORE INTO roles(user_id, role, by, at, note) VALUES(?, 'lead', ?, ?, ?)", (uid, c.user["id"], now(), g.name(c.f("member"))))
            else:
                c.db.x("DELETE FROM roles WHERE user_id=? AND role='lead'", (uid,))
            c.db.audit(c.user, act, str(uid))
        elif act == "notice":
            if len(c.f("title")) < 2:
                return c.redirect("/officer#notices", "A notice needs a title.", "warn")
            days = c.fi("days", 0, 0, 90)
            c.db.x("INSERT INTO notices(title, text, by, name, created, pinned, expires) VALUES(?,?,?,?,?,?,?)",
                   (c.f("title", limit=100), c.f("text", limit=2000), c.user["id"], c.name, now(), int(bool(c.f("pinned"))), now() + days * 86400 if days else None))
        elif act == "notice_remove":
            c.db.x("DELETE FROM notices WHERE id=?", (c.fi("id"),))
        return c.redirect("/officer", "Done.")

    sixty = [m for m in g.members if (m["level"] or 0) >= 60 and g.owner(m["member"]) == m["member"]]
    cover = {"fresh": [], "stale": [], "none": []}
    for m in sixty:
        su = g.signups.get(m["member"])
        if not su or su["off"]:
            cover["none"].append(m)
        elif now() - (su["rec"].get("ok") or su["at"]) > 21 * 86400:
            cover["stale"].append(m)
        else:
            cover["fresh"].append(m)
    week = week_view(c, week_of())
    silent = []
    for r in (week or {}).get("raids", []):
        if r["start"] > now():
            silent.append({"title": r["title"], "start": r["start"], "who": [s for s in r["seats"] if not s["a"]], "yes": r["yes"], "no": r["no"]})
    cutoff = now() - 14 * 86400
    leads = [{"uid": r["user_id"], "name": r["note"] or (c.db.w1("SELECT name FROM users WHERE id=?", (r["user_id"],)) or {"name": "?"})["name"]}
             for r in c.db.w("SELECT user_id, note FROM roles WHERE role='lead' ORDER BY at")]
    return c.render(
        "officer.html", title="Officers", apps=c.db.w("SELECT * FROM applications ORDER BY state!='new', created DESC LIMIT 20"),
        claims=g.pending_claims(), bot_guests=len(g.db.a("SELECT user_id FROM guests")),
        guests=c.db.w("SELECT user_id, note, at FROM roles WHERE role='guest' ORDER BY at DESC"), leads=leads,
        linked=sorted((m for m in g.members if m["member"] in g.uid_by_member), key=lambda m: m["member"]),
        cover=cover, sixty=len(sixty), silent=silent, unlinked=g.unlinked(),
        inactive=sorted((m for m in g.members if (m["last_seen"] or 0) < cutoff), key=lambda m: m["last_seen"] or 0)[:30],
        fresh=g.freshness(), beacons=g.beacons(), notices=c.db.w("SELECT * FROM notices ORDER BY created DESC LIMIT 10"),
        audit=c.db.w("SELECT * FROM audit ORDER BY id DESC LIMIT 12"),
        open_orders=c.db.w1("SELECT COUNT(*) n FROM orders WHERE state='open'")["n"],
        bank_reqs=c.db.w1("SELECT COUNT(*) n FROM bank_requests WHERE state='open'")["n"])


@page("/officer/chat", level=OFFICER)
def old_chat(c: Ctx):
    """The chat archive's address until 2026-12-25, when it opened to every member."""
    q = c.request.url.query
    return c.redirect("/chat" + ("?" + q if q else ""))


# ---------------------------------------------------------------------- the data officers may look through

SHEETS = {"raiders": "Raiders: seats, declines, no-shows, strikes", "results": "Every raider on every planned raid",
          "raids": "Raids: bosses and who was there", "points": "Points: every entry", "loot": "Loot: every item handed out",
          "signups": "Raid sign-ups"}


def _night(rec: dict, at: int) -> dict:
    out = {"id": rec["id"], "name": RAIDS.get(rec["size"], str(rec["size"])), "size": rec["size"], "st": rec["st"],
           "came": 0, "extra": 0, "late": 0, "declined": 0, "noshow": 0}
    for row in rec["r"].values():
        what, d = reliability.result(rec, row, at)
        if what in out:
            out[what] += 1
        out["late"] += bool(d.get("late"))
    if not rec.get("b"):
        out["note"] = "called off" if rec["at"] < (rec.get("gone") or 0) else "to come" if at <= rec["en"] else "not recorded"
    return out


@page("/officer/data", level=OFFICER)
def data(c: Ctx):
    """The hub's Leadership > Data on the website: raiders, one raider's raids, raid nights, one raid's raiders, downloads."""
    g, at = c.guild, now()
    players = g.strikes(at)
    who, night = c.q("who"), c.q("night")
    detail, title = [], ""
    if who and who in players:
        title = g.name(who)
        detail = [{**e, "words": reliability.words(e), "name": RAIDS.get(e["rec"]["size"], "Raid")} for e in reversed(players[who]["list"])]
    elif night:
        for p in players.values():
            detail += [{**e, "words": reliability.words(e), "name": g.name(e["key"])} for e in p["list"] if e["rec"]["id"] == night]
        order = ["noshow", "declined", "excused", "moved", "unknown", "pending", "came", "extra"]
        detail.sort(key=lambda e: (order.index(e["what"]) if e["what"] in order else 9, e["name"]))
        title = RAIDS.get(detail[0]["rec"]["size"], "Raid") if detail else ""
    if (who or night) and not detail:
        return c.not_found("raider" if who else "raid")
    raiders = sorted((p for p in players.values() if p["seats"]), key=lambda p: (-p["strikes"], g.name(p["key"])))
    return c.render("officer_data.html", title="Data", detail=detail, heading=title, one=players.get(who), night=night, sheets=SHEETS,
                    raiders=[{**p, "name": g.name(p["key"]), "cls": (g.index.get(p["key"]) or {}).get("cls", "")} for p in raiders],
                    nights=[_night(rec, at) for rec in g.nights])


@page("/officer/data/{what}.csv", level=OFFICER)
def data_sheet(c: Ctx):
    g, at, what = c.guild, now(), c.request.path_params["what"]

    def when(ts):
        return dt.datetime.fromtimestamp(ts, c.cfg.tz).strftime("%Y-%m-%d %H:%M") if ts else ""

    if what == "raiders":
        head = ["Raider", "Strikes", "Seats", "Came", "Late", "Left early", "Declined", "No-show", "Excused", "Last raid"]
        rows = [[g.name(p["key"]), p["strikes"], p["seats"], p["came"], p["late"], p["left"], p["declined"], p["noshow"],
                 p["excused"], when(p["last"])] for p in sorted(g.strikes(at).values(), key=lambda p: -p["strikes"]) if p["seats"]]
    elif what == "results":
        head = ["Raid start", "Raid", "Player", "Character", "Result", "In words", "Strikes"]
        rows = sorted(([when(e["rec"]["st"]), RAIDS.get(e["rec"]["size"], ""), g.name(p["key"]), g.name(e["key"]), e["what"],
                        reliability.words(e), round(e["cost"], 1) if e["cost"] else 0]
                       for p in g.strikes(at).values() for e in p["list"]), key=lambda r: (r[0], r[2]), reverse=True)
    elif what == "raids":
        head = ["Start", "End", "Raid", "Size", "Guild raid", "Bosses down", "Players", "Names"]
        rows = [[when(r["start_ts"]), when(r["end_ts"]), r["name"], r["size"], "yes" if r["guild_raid"] else "no", r["kills"],
                 len(r["players"]), ", ".join(sorted(p.split("-")[0] for p in r["players"]))] for r in g.raids(limit=100000)]
    elif what == "points":
        head = ["When", "Player", "Points", "Reason", "Kind", "By"]
        rows = [[when(r.get("ts_utc")), g.name(r["member"]), r.get("delta"), r.get("reason"), r.get("kind"), r.get("author")]
                for r in g.points_log(limit=1000000)]
    elif what == "loot":
        head = ["When", "Player", "Item", "Item number", "Raid"]
        rows = [[when(r["ts_utc"]), g.name(r["member"]), r["item_name"], r["item_id"], r.get("raid")] for r in g.loot(limit=1000000)]
    elif what == "signups":
        head = ["Character", "Player", "State", "Roles", "Raids a week", "Last changed", "Last confirmed"]
        rows = [[s["name"], g.name(g.owner(m)), "withdrawn" if s["off"] else "signed up", s["rec"].get("r"), s["rec"].get("n"),
                 when(s["at"]), when(s["rec"].get("ok"))] for m, s in sorted(g.signups.items())]
    else:
        return c.not_found("sheet")
    return c.download(reliability.sheet(head, rows), f"amazing-{what}-{dt.datetime.fromtimestamp(at, c.cfg.tz):%Y-%m-%d}.csv")
