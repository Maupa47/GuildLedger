"""Home: the member's own start page, built from widgets they pick, order and size (as the hub's Now tab)."""

from __future__ import annotations

import datetime as dt

from .. import gamelists
from ..core import GUEST, OFFICER, VERIFIED, Ctx, many, now, page
from ..raidweek import week_of
from .common import my_keys, my_raids, signup_state, week_view

# id -> (title, lowest level, shown by default, default width: 1 half or 2 full, the switch it needs)
WIDGETS: dict[str, tuple[str, int, bool, int, str | None]] = {
    "raid": ("Next raid", GUEST, True, 2, None),
    "needs": ("Needs me", GUEST, True, 1, None),
    "signup": ("Raid sign-up", GUEST, True, 1, None),
    "points": ("Points", GUEST, True, 1, None),
    "ready": ("Your readiness", GUEST, True, 1, None),
    "bulletin": ("Bulletin (only while a notice runs)", GUEST, True, 2, None),
    "activity": ("Activity", VERIFIED, True, 1, None),
    "chat": ("Guild chat", VERIFIED, True, 1, None),
    "event": ("Next event, with your answer", GUEST, True, 1, None),
    "myraids": ("My raids", GUEST, True, 1, None),
    "orders": ("Craft orders", VERIFIED, True, 1, "orders"),
    "loot": ("Your loot", VERIFIED, True, 1, None),
    "pulse": ("Guild pulse", VERIFIED, True, 1, None),
    "bank": ("Guild bank", VERIFIED, True, 1, None),
}


def offered(c: Ctx) -> list[str]:
    return [k for k, (_, lvl, _, _, sw) in WIDGETS.items() if c.level >= lvl and (sw is None or c.on(sw))]


def layout(c: Ctx) -> list[dict]:
    """Every widget this member may have, in their order: {id, title, on, span}. A widget added to the website
    later joins the end of a saved arrangement with its usual setting."""
    can = offered(c)
    out, seen = [], set()
    saved = c.pref("home")
    for row in saved if isinstance(saved, list) else []:
        if isinstance(row, list) and len(row) == 3 and row[0] in can and row[0] not in seen:
            seen.add(row[0])
            out.append({"id": row[0], "title": WIDGETS[row[0]][0], "on": bool(row[1]), "span": 2 if row[2] == 2 else 1})
    out += [{"id": k, "title": WIDGETS[k][0], "on": WIDGETS[k][2], "span": WIDGETS[k][3]} for k in can if k not in seen]
    return out


def needs(c: Ctx, seats: list[dict], signup: dict) -> list[dict]:
    """What waits for this member, most pressing first: {icon, text, url, go}."""
    out = []
    for r in seats:
        if not r["me"]["a"]:
            out.append({"icon": "sword", "text": f"Say whether you come to {r['title']}", "url": "/raids", "go": "Answer", "t": r["start"]})
    if signup["state"] == "none" and c.on("signup_web"):
        out.append({"icon": "edit", "text": "Sign up for raids, so the planner knows you want a seat", "url": "/raids/signup", "go": "Sign up"})
    elif signup["state"] in ("aging", "stale"):
        out.append({"icon": "refresh", "text": "Your raid sign-up is getting old: confirm it or change it", "url": "/raids/signup", "go": "Confirm"})
    uid = c.user["id"]
    if c.level >= VERIFIED and c.on("polls"):
        for p in c.db.w("SELECT id, title FROM polls WHERE closed=0 AND (closes IS NULL OR closes>?) AND id NOT IN"
                        " (SELECT poll_id FROM poll_votes WHERE user_id=?) ORDER BY created DESC LIMIT 3", (now(), uid)):
            out.append({"icon": "check", "text": f"Poll: {p['title']}", "url": f"/polls#p{p['id']}", "go": "Vote"})
    for e in c.db.w("SELECT id, title, start FROM events WHERE start>? AND start<? AND min_level<=? AND id NOT IN"
                    " (SELECT event_id FROM event_rsvp WHERE user_id=?) ORDER BY start LIMIT 3",
                    (now(), now() + 14 * 86400, c.level, uid)):
        out.append({"icon": "calendar", "text": f"Event: {e['title']}", "url": f"/calendar?e={e['id']}", "go": "Answer", "t": e["start"]})
    if c.level >= VERIFIED and c.on("orders"):
        mine = my_keys(c)
        for o in c.db.w("SELECT id, what, name, spell FROM orders WHERE state='open' AND user_id!=? AND spell IS NOT NULL ORDER BY created LIMIT 40", (uid,)):
            if any(p["member"] in mine for p in c.guild.crafters(o["spell"])):
                out.append({"icon": "hammer", "text": f"{o['name']} asks for {o['what']}: you know the recipe", "url": "/crafts/orders", "go": "Look"})
                if sum(1 for x in out if x["icon"] == "hammer") >= 3:
                    break
        for o in gamelists.orders(c.guild, mine, now()):
            if o["state"] == "open" and (o["i_can"] or o["for_me"]) and sum(1 for x in out if x["icon"] == "hammer") < 3:
                out.append({"icon": "hammer", "text": f"{o['name']} asks for {o['what']} in the game", "url": "/crafts/orders#game", "go": "Look"})
    if c.level >= OFFICER:
        n = c.db.w1("SELECT COUNT(*) n FROM applications WHERE state='new'")["n"]
        if n:
            out.append({"icon": "user", "text": f"{n} new application{'' if n == 1 else 's'}", "url": "/officer", "go": "Open"})
        n = c.db.w1("SELECT COUNT(*) n FROM bank_requests WHERE state='open'")["n"]
        n += sum(1 for r in gamelists.bank_requests(c.guild, set(), True, now()) if r["state"] == "open")
        if n:
            out.append({"icon": "vault", "text": f"{n} open bank request{'' if n == 1 else 's'}", "url": "/bank", "go": "Open"})
    return out


def next_guild_raid(c: Ctx) -> dict | None:
    """The soonest raid of the published weeks that has not started, whoever sits in it."""
    wk = week_of()
    coming = [r for week in (wk, wk + 1) for r in (week_view(c, week) or {}).get("raids", []) if r["start"] > now()]
    return min(coming, key=lambda r: r["start"]) if coming else None


@page("/home", level=GUEST)
def home(c: Ctx):
    g = c.guild
    lay = [w for w in layout(c) if w["on"]]
    want = {w["id"] for w in lay}
    seats = my_raids(c)
    signup = signup_state(c)
    uid = c.user["id"]
    d: dict = {"seats": seats, "signup": signup}
    if "needs" in want:
        d["needs"] = needs(c, seats, signup)
    if want & {"points", "ready"}:
        d["balance"] = g.balance(c.member) if c.member else None
        d["attended"] = g.attendance.get(c.member, 0) if c.member else 0
        d["wishes"] = len(g.wishlist(c.member)) if c.member and c.level >= VERIFIED else 0
    if "ready" in want:
        d["guild_raid"] = next_guild_raid(c)
    if "bulletin" in want:
        d["notices"] = c.db.w("SELECT * FROM notices WHERE expires IS NULL OR expires>? ORDER BY pinned DESC, created DESC LIMIT 4", (now(),))
        d["game_notices"] = gamelists.bulletin(g, now()) if c.level >= VERIFIED else []
    if "activity" in want:
        d["feed"] = g.feed(limit=10)
    if "chat" in want:
        d["chat"] = g.chat(("g",), limit=9)            # newest first, as on the chat page
    if "event" in want:
        ev = c.db.w1("SELECT * FROM events WHERE start>? AND min_level<=? ORDER BY start LIMIT 1", (now() - 3600, c.level))
        d["event"] = ev
        near = gamelists.events(g, now() - 3600, ev["start"] if ev else now() + 60 * 86400) if c.level >= VERIFIED else []
        d["game_event"] = near[0] if near else None
        d["event_answer"] = (c.db.w1("SELECT a FROM event_rsvp WHERE event_id=? AND user_id=?", (ev["id"], uid)) or {"a": None})["a"] if ev else None
        d["event_yes"] = c.db.w1("SELECT COUNT(*) n FROM event_rsvp WHERE event_id=? AND a='yes'", (ev["id"],))["n"] if ev else 0
    if "orders" in want:
        d["orders"] = c.db.w("SELECT * FROM orders WHERE state='open' ORDER BY created DESC LIMIT 5")
        d["game_orders"] = [o for o in gamelists.orders(g, my_keys(c), now()) if o["state"] == "open"]
        d["orders_n"] = c.db.w1("SELECT COUNT(*) n FROM orders WHERE state='open'")["n"] + len(d["game_orders"])
    if "loot" in want:
        d["loot"] = g.loot(member=c.member, limit=5) if c.member else []
    if "pulse" in want:
        t = now()
        ms = g.members
        d["pulse"] = {"members": len(ms), "sixty": sum(1 for m in ms if (m["level"] or 0) >= 60),
                      "week": sum(1 for m in ms if (m["last_seen"] or 0) > t - 7 * 86400),
                      "new": sum(1 for m in ms if (m["first_seen"] or 0) > t - 30 * 86400),
                      "raids": len(g.raids(limit=40, since=t - 7 * 86400))}
    if "bank" in want:
        bank = g.bank
        d["bank_money"] = bank["money"]
        d["bank_read"] = max((tab["read_at"] for tab in bank["tabs"]), default=None)
    today = dt.datetime.now(c.cfg.tz).strftime("%m-%d")
    birthdays = [r["name"] for r in c.db.w("SELECT name FROM users WHERE birthday=?", (today,))] if c.level >= VERIFIED else []
    return c.render("home.html", title="Home", widgets=lay, birthdays=birthdays, **d)


@page("/home/arrange", level=GUEST, methods=("GET", "POST"))
def arrange(c: Ctx):
    """Which widgets, in which order, how wide. Kept with the member's account, so the phone shows the same."""
    if c.request.method == "POST":
        if c.f("reset"):
            c.set_pref("home", None)
            return c.redirect("/home", "Your Home is back to the usual arrangement.")
        can, on = set(offered(c)), set(many(c.form.get("on")))
        rows = [[k, int(k in on), 2 if c.f("span_" + k) == "2" else 1] for k in dict.fromkeys(many(c.form.get("id"))) if k in can]
        c.set_pref("home", rows)
        return c.redirect("/home", "Your Home is saved.")
    return c.render("home_arrange.html", title="Arrange Home", widgets=layout(c), own=isinstance(c.pref("home"), list))
