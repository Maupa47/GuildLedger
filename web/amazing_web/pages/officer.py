"""The officers' cockpit and the in-game chat archive."""

from __future__ import annotations

import datetime as dt

from ..core import OFFICER, Ctx, now, page
from ..raidweek import week_of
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
def chat(c: Ctx):
    g = c.guild
    stream, text, before = c.q("stream"), c.q("q"), c.qi("before")
    day = c.q("day")
    if day and not before:
        try:
            before = int(dt.datetime.fromisoformat(day).replace(tzinfo=c.cfg.tz).timestamp()) + 86400
        except ValueError:
            pass
    rows = g.chat(stream, text, before, 200)
    groups: dict[str, list] = {}
    for r in reversed(rows):
        groups.setdefault(dt.datetime.fromtimestamp(r["ts_utc"], c.cfg.tz).strftime("%A %d %B %Y"), []).append(r)
    cls = {m["name"]: m["cls"] for m in g.all_members}
    return c.render("chat.html", title="Chat archive", groups=groups, streams=g.chat_streams(), stream=stream, q=text, day=day,
                    older=rows[-1]["ts_utc"] if len(rows) == 200 else 0, cls=cls)
