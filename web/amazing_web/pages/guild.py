"""Crafts and orders, the bank and requests, the calendar and the feed."""

from __future__ import annotations

import datetime as dt

from urllib.parse import quote

from starlette.responses import Response

from .. import catalog, gamelists, jobs
from ..archive import STREAMS
from ..core import GUEST, OFFICER, PUBLIC, VERIFIED, Ctx, local, now, page
from ..raidweek import mkey, week_of
from .common import my_keys, week_view
from .loot import slot_name


# ---------------------------------------------------------------------- crafts

@page("/crafts", level=VERIFIED)
def crafts(c: Ctx):
    g = c.guild
    q, prof, who, spell = c.q("q").lower(), c.q("prof"), mkey(c.q("who")), c.qi("recipe")
    profs: dict[str, dict] = {}
    for p in g.profs:
        e = profs.setdefault(p["name"], {"name": p["name"], "secondary": p["secondary"], "crafters": [], "recipes": set()})
        e["crafters"].append(p)
        e["recipes"].update(p["recipes"])
    for e in profs.values():                        # who knows the most recipes stands first
        e["crafters"].sort(key=lambda p: (-len(p["recipes"]), -(p["skill"] or 0), p["who"].lower()))
    known = catalog.recipes()
    rows = []
    if q or prof or who or spell:
        pool = [p for p in g.profs if (not prof or p["name"] == prof) and (not who or p["member"] == who)]
        by_spell: dict[int, list[dict]] = {}
        for p in pool:
            for s in p["recipes"]:
                by_spell.setdefault(s, []).append(p)
        for s, people in by_spell.items():
            r = known.get(s) or {}
            name = r.get("name") or f"Recipe {s}"
            if (q and q not in name.lower()) or (spell and s != spell):
                continue
            rows.append({"spell": s, "name": name, "item": r.get("item"), "prof": r.get("profession") or people[0]["name"],
                         "learn": r.get("learn") or 0, "people": sorted(people, key=lambda p: p["who"]),
                         "mats": [(int(m[0]), int(m[1])) for m in r.get("materials") or []]})
        rows.sort(key=lambda r: (r["prof"], -r["learn"], r["name"]))
    missing = []
    if prof and not q and not who:
        have = profs.get(prof, {}).get("recipes", set())
        missing = sorted((r for s, r in known.items() if r.get("profession") == prof and s not in have),
                         key=lambda r: -(r.get("learn") or 0))[:30]
    return c.render("crafts.html", title="Crafts", profs=sorted(profs.values(), key=lambda p: (p["secondary"], p["name"])), rows=rows[:300],
                    total=len(rows), q=c.q("q"), prof=prof, who=who, who_name=g.name(who) if who else "", missing=missing,
                    searching=bool(q or prof or who or spell))


@page("/api/recipes", level=VERIFIED)
def api_recipes(c: Ctx):
    out = []
    for r in catalog.find_recipes(c.q("q"), 12):
        n = len(c.guild.crafters(int(r["spell"])))
        out.append({"id": r["spell"], "name": r["name"], "slot": r.get("profession"), "note": f"{n} crafter{'s' if n != 1 else ''}" if n else "nobody yet"})
    return c.json(out)


@page("/crafts/orders", level=VERIFIED, methods=("GET", "POST"), switch="orders")
def orders(c: Ctx):
    g = c.guild
    if c.request.method == "POST":
        act, oid = c.f("act"), c.fi("id")
        o = c.db.w1("SELECT * FROM orders WHERE id=?", (oid,)) if oid else None
        if act == "new":
            spell = c.fi("spell")
            r = catalog.recipes().get(spell) if spell else None
            what = (r or {}).get("name") or c.f("what", limit=80)
            if len(what) < 2:
                return c.redirect("/crafts/orders", "Say what you would like crafted.", "warn")
            if c.db.w1("SELECT COUNT(*) n FROM orders WHERE user_id=? AND state IN ('open','taken')", (c.user["id"],))["n"] >= 10:
                return c.redirect("/crafts/orders", "You have ten open orders already.", "warn")
            new = c.db.x("INSERT INTO orders(user_id, name, spell, item_id, what, qty, note, own_mats, created, updated) VALUES(?,?,?,?,?,?,?,?,?,?)",
                         (c.user["id"], c.name, spell or None, (r or {}).get("item"), what, c.fi("qty", 1, 1, 200), c.f("note", limit=300),
                          int(bool(c.f("own_mats"))), now(), now()))
            if spell:
                for p in g.crafters(spell):
                    uid = g.uid_by_member.get(g.owner(p["member"]))
                    if uid and uid != c.user["id"]:
                        c.db.notify(uid, "order", f"{c.name} would like {what}", "You know this recipe. Take the order if you have time.", f"/crafts/orders#o{new}")
            return c.redirect("/crafts/orders", "Your order is on the board. Crafters who know the recipe are told.")
        if not o:
            return c.redirect("/crafts/orders", "That order is gone.", "warn")
        mine, crafter = o["user_id"] == c.user["id"], o["crafter_id"] == c.user["id"]
        if act == "take" and o["state"] == "open" and not mine:
            c.db.x("UPDATE orders SET state='taken', crafter_id=?, crafter=?, updated=? WHERE id=?", (c.user["id"], c.name, now(), oid))
            c.db.notify(o["user_id"], "order", f"{c.name} takes your order", o["what"], f"/crafts/orders#o{oid}")
        elif act == "release" and o["state"] == "taken" and crafter:
            c.db.x("UPDATE orders SET state='open', crafter_id=NULL, crafter=NULL, updated=? WHERE id=?", (now(), oid))
        elif act == "done" and o["state"] == "taken" and (crafter or mine):
            c.db.x("UPDATE orders SET state='done', updated=? WHERE id=?", (now(), oid))
            c.db.notify(o["user_id"] if crafter else o["crafter_id"], "order", f"Done: {o['what']}", "Pick it up in game." if crafter else "Marked as received.", "/crafts/orders")
        elif act == "cancel" and o["state"] in ("open", "taken") and (mine or c.level >= OFFICER):
            c.db.x("UPDATE orders SET state='cancelled', updated=? WHERE id=?", (now(), oid))
        return c.redirect("/crafts/orders")
    rows = []
    for o in c.db.w("SELECT * FROM orders WHERE state IN ('open','taken') OR updated>? ORDER BY state='done', state='cancelled', created DESC LIMIT 80", (now() - 7 * 86400,)):
        d = dict(o)
        d["can"] = [p["who"] for p in g.crafters(o["spell"])] if o["spell"] else []
        d["i_can"] = bool(o["spell"]) and any(g.owner(p["member"]) == c.member for p in g.crafters(o["spell"]))
        r = catalog.recipes().get(o["spell"] or 0) or {}
        d["mats"] = [(int(m[0]), int(m[1]) * o["qty"]) for m in r.get("materials") or []]
        rows.append(d)
    pre = catalog.recipes().get(c.qi("spell"))
    return c.render("orders.html", title="Craft orders", rows=rows, pre=pre, game=gamelists.orders(g, my_keys(c), now()))


# ---------------------------------------------------------------------- bank

@page("/bank", level=VERIFIED, methods=("GET", "POST"))
def bank(c: Ctx):
    if c.request.method == "POST":
        if not c.on("bank_requests"):
            return c.redirect("/bank")
        act, rid = c.f("act"), c.fi("id")
        if act == "new":
            item = c.fi("item")
            if not item or c.guild.bank["stock"].get(item, 0) <= 0:
                return c.redirect("/bank", "Pick something the bank holds.", "warn")
            c.db.x("INSERT INTO bank_requests(user_id, name, item_id, item_name, qty, note, created, updated) VALUES(?,?,?,?,?,?,?,?)",
                   (c.user["id"], c.name, item, catalog.name_of(item), c.fi("qty", 1, 1, 200), c.f("note", limit=300), now(), now()))
            jobs.tell_officers(c.guild, c.db, c.cfg, f"{c.name} asks the bank for {catalog.name_of(item)}", c.f("note", limit=300), "/bank", but=c.user["id"])
            return c.redirect("/bank", "Your request is with the officers.")
        r = c.db.w1("SELECT * FROM bank_requests WHERE id=?", (rid,))
        if r and act in ("approved", "denied", "done") and c.level >= OFFICER:
            c.db.x("UPDATE bank_requests SET state=?, decided_by=?, updated=? WHERE id=?", (act, c.name, now(), rid))
            text = {"approved": "Approved: an officer hands it over in game.", "denied": "Not this time.", "done": "Handed over."}[act]
            c.db.notify(r["user_id"], "bank", f"Bank request: {r['item_name']}", text, "/bank")
        elif r and act == "cancel" and r["user_id"] == c.user["id"] and r["state"] == "open":
            c.db.x("UPDATE bank_requests SET state='cancelled', updated=? WHERE id=?", (now(), rid))
        return c.redirect("/bank")
    b = c.guild.bank
    q = c.q("q").lower()
    reqs = c.db.w("SELECT * FROM bank_requests WHERE (user_id=? OR ?) AND (state IN ('open','approved') OR updated>?) ORDER BY created DESC LIMIT 40",
                  (c.user["id"], int(c.level >= OFFICER), now() - 7 * 86400))
    return c.render("bank.html", title="Guild bank", b=b, q=c.q("q"), reqs=reqs, needs=gamelists.bank_needs(c.guild),
                    game_reqs=gamelists.bank_requests(c.guild, my_keys(c), c.level >= OFFICER, now()),
                    hits=[(t["name"], s) for t in b["tabs"] for s in t["slots"] if q and q in s["name"].lower()])


@page("/bank/log", level=OFFICER)
def bank_log(c: Ctx):
    return c.render("bank_log.html", title="Bank ledger", rows=c.guild.bank_log(200))


# ---------------------------------------------------------------------- calendar

def calendar_items(c: Ctx, start: int, end: int, level: int, keys: set[str] | None = None) -> list[dict]:
    out = []
    for week in range(week_of(start), week_of(end) + 1):
        v = week_view(c, week)
        for r in (v or {}).get("raids", []):
            if start <= r["start"] < end:
                out.append({"t": r["start"], "end": r["start"] + 3 * 3600, "title": r["title"], "kind": "raid", "mine": bool(r["me"]),
                            "url": f"/raids?week={week}#r-{r['id']}", "text": f"{r['seated']}/{r['size']} seated", "id": f"raid-{week}-{r['id']}"})
    for e in c.db.w("SELECT * FROM events WHERE start>=? AND start<? AND min_level<=? ORDER BY start", (start, end, level)):
        out.append({"t": e["start"], "end": e["end"] or e["start"] + 3600, "title": e["title"], "kind": e["kind"], "mine": False,
                    "url": f"/calendar?e={e['id']}", "text": e["text"] or "", "id": f"event-{e['id']}", "eid": e["id"], "by": e["name"]})
    if level >= VERIFIED:                           # the hub's own calendar is the guild's, not the guests'
        mine = my_keys(c)
        for e in gamelists.events(c.guild, start, end):
            out.append({"t": e["t"], "end": e["t"] + 3 * 3600, "title": e["title"], "kind": e["kind"], "text": e["text"], "by": e["by"],
                        "mine": any(a["a"] == "yes" and a["member"] in mine for a in e["answers"]), "game": e,
                        "url": f"/calendar?g={quote(e['id'])}", "id": f"game-{e['id']}"})
    return sorted(out, key=lambda x: x["t"])


@page("/calendar", level=GUEST, methods=("GET", "POST"))
def calendar(c: Ctx):
    tz = c.cfg.tz
    if c.request.method == "POST":
        act = c.f("act")
        if act == "rsvp":
            e = c.db.w1("SELECT id FROM events WHERE id=? AND min_level<=?", (c.fi("id"), c.level))
            if e and c.f("a") in ("yes", "maybe", "no"):
                c.db.x("INSERT INTO event_rsvp(event_id, user_id, name, a, at) VALUES(?,?,?,?,?) ON CONFLICT(event_id, user_id) DO UPDATE SET a=excluded.a, at=excluded.at",
                       (e["id"], c.user["id"], c.name, c.f("a"), now()))
            return c.redirect(local(c.f("back"), f"/calendar?e={c.fi('id')}"))
        if c.level < OFFICER:
            return c.deny(OFFICER)
        if act == "new":
            try:
                start = dt.datetime.fromisoformat(c.f("start")).replace(tzinfo=tz)
            except ValueError:
                return c.redirect("/calendar", "Please pick a day and a time.", "warn")
            hours = c.fi("hours", 2, 0, 24)
            c.db.x("INSERT INTO events(title, kind, start, end, text, by, name, created, min_level) VALUES(?,?,?,?,?,?,?,?,?)",
                   (c.f("title", limit=80) or "Event", c.f("kind", "event", 20), int(start.timestamp()), int(start.timestamp()) + hours * 3600 if hours else None,
                    c.f("text", limit=1500), c.user["id"], c.name, now(), GUEST if c.f("guests") else VERIFIED))
            return c.redirect("/calendar", "The event is in the calendar.")
        if act == "delete":
            c.db.x("DELETE FROM events WHERE id=?", (c.fi("id"),))
            c.db.x("DELETE FROM event_rsvp WHERE event_id=?", (c.fi("id"),))
            return c.redirect("/calendar", "Removed.")
        return c.redirect("/calendar")
    today = dt.datetime.now(tz).date()
    try:
        y, mth = (int(x) for x in c.q("m", today.strftime("%Y-%m")).split("-"))
        first = dt.date(y, mth, 1)
    except ValueError:
        first = today.replace(day=1)
    grid_start = first - dt.timedelta(days=first.weekday())
    nxt = (first.replace(day=28) + dt.timedelta(days=7)).replace(day=1)
    weeks = ((nxt - grid_start).days + 6) // 7
    t0 = int(dt.datetime.combine(grid_start, dt.time(), tz).timestamp())
    items = calendar_items(c, t0, t0 + weeks * 7 * 86400, c.level)
    days = []
    for i in range(weeks * 7):
        d = grid_start + dt.timedelta(days=i)
        lo = int(dt.datetime.combine(d, dt.time(), tz).timestamp())
        days.append({"d": d, "out": d.month != first.month, "today": d == today, "items": [x for x in items if lo <= x["t"] < lo + 86400]})
    ev = c.db.w1("SELECT * FROM events WHERE id=? AND min_level<=?", (c.qi("e"), c.level)) if c.qi("e") else None
    rsvp = c.db.w("SELECT * FROM event_rsvp WHERE event_id=? ORDER BY at", (ev["id"],)) if ev else []
    gev = next((e for e in gamelists.events(c.guild, 0, 1 << 40) if e["id"] == c.q("g")), None) if c.q("g") and c.level >= VERIFIED else None
    upcoming = [x for x in calendar_items(c, now() - 3 * 3600, now() + 21 * 86400, c.level)]
    return c.render("calendar.html", title="Calendar", days=days, first=first, prev=(first - dt.timedelta(days=1)).strftime("%Y-%m"),
                    next=nxt.strftime("%Y-%m"), ev=ev, gev=gev, rsvp=rsvp, upcoming=upcoming[:12],
                    mine=next((r["a"] for r in rsvp if r["user_id"] == c.user["id"]), None))


def _ics_escape(s: str) -> str:
    return s.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,").replace("\n", "\\n")


@page("/calendar/{key}.ics", level=PUBLIC)
def calendar_feed(c: Ctx):
    """A personal calendar address (no sign-in: calendar apps cannot sign in). Shows the owner's seats and the events."""
    u = c.db.w1("SELECT * FROM users WHERE cal_key=?", (c.request.path_params["key"],))
    if not u:
        return Response("Not found", 404)
    from ..core import access
    c.user = dict(u)
    c.level, c.chars, c.main = access(c.guild, c.db, c.cfg, u["id"])
    if c.level < GUEST:
        return Response("Not found", 404)
    stamp = lambda t: dt.datetime.fromtimestamp(t, dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")  # noqa: E731
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Amazing//Guild website//EN", "CALSCALE:GREGORIAN",
             f"X-WR-CALNAME:{c.cfg.guild_name} raids", "REFRESH-INTERVAL;VALUE=DURATION:PT2H", "X-PUBLISHED-TTL:PT2H"]
    for x in calendar_items(c, now() - 14 * 86400, now() + 60 * 86400, c.level):
        if x["kind"] == "raid" and not x["mine"]:
            continue
        lines += ["BEGIN:VEVENT", f"UID:{x['id']}@{c.cfg.guild_slug}", f"DTSTAMP:{stamp(now())}", f"DTSTART:{stamp(x['t'])}",
                  f"DTEND:{stamp(x['end'])}", f"SUMMARY:{_ics_escape(x['title'])}", f"DESCRIPTION:{_ics_escape(x['text'])}",
                  f"URL:{c.cfg.base_url}{x['url']}"]
        if x["kind"] == "raid":
            lines += ["BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:Raid in one hour", "TRIGGER:-PT1H", "END:VALARM"]
        lines.append("END:VEVENT")
    lines.append("END:VCALENDAR")
    return Response("\r\n".join(lines) + "\r\n", media_type="text/calendar; charset=utf-8",
                    headers={"Content-Disposition": 'inline; filename="amazing.ics"', "Cache-Control": "private, max-age=900"})


# ---------------------------------------------------------------------- feed

@page("/feed", level=VERIFIED)
def feed(c: Ctx):
    days = min(365, max(7, c.qi("days", 30)))
    kind = c.q("kind")
    rows = c.guild.feed(limit=300, since=now() - days * 86400)
    if kind == "roster":
        rows = [r for r in rows if r["kind"] in ("join", "leave", "kick", "promote", "demote")]
    elif kind == "loot":
        rows = [r for r in rows if r["kind"] == "loot"]
    elif kind == "raids":
        rows = [r for r in rows if r["kind"] in ("first", "kill")]
    groups: dict[str, list] = {}
    for r in rows:
        groups.setdefault(dt.datetime.fromtimestamp(r["t"], c.cfg.tz).strftime("%A %d %B"), []).append(r)
    return c.render("feed.html", title="Guild feed", groups=groups, days=days, kind=kind)


# ---------------------------------------------------------------------- the guild's chat

MEMBER_STREAMS = ("g",)      # what every member reads: the guild's channel. Officer chat stays with the officers.


def _streams_for(c: Ctx, stream: str) -> tuple[str, ...]:
    """The chat channels this visitor may read, narrowed to the one asked for when they may read it."""
    officer = c.level >= OFFICER
    if stream and stream in c.guild.chat_streams() and (officer or stream in MEMBER_STREAMS):
        return (stream,)
    return () if officer else MEMBER_STREAMS


SUGGEST_LEVEL = {"items": GUEST, "crafts": VERIFIED, "bank": VERIFIED, "chat": VERIFIED}


@page("/api/suggest", level=GUEST)
def suggest(c: Ctx):
    """What a page's search field would find, while the visitor types: [{title, url, note, cls}]. `in` names the
    page; each keeps its page's level, and the chat keeps its channels."""
    where, q = c.q("in"), c.q("q").strip()
    need = SUGGEST_LEVEL.get(where)
    if need is None or c.level < need or len(q) < 2:
        return c.json([])
    g, low, out = c.guild, q.lower(), []
    if where == "items":
        for i in catalog.find_items(q, 8):
            it = catalog.items().get(i) or {}
            note = " · ".join(x for x in (slot_name(it.get("slot")), f"item level {it['ilvl']}" if it.get("ilvl") else "") if x)
            out.append({"title": catalog.name_of(i), "url": f"/item/{i}", "note": note or "item",
                        "cls": "item q-" + catalog.QUALITY.get(catalog.quality_of(i), "common")})
    elif where == "crafts":
        names = sorted({p["name"] for p in g.profs if low in p["name"].lower()})
        out += [{"title": n, "url": "/crafts?prof=" + quote(n), "note": "profession"} for n in names[:3]]
        known: dict[int, int] = {}
        for p in g.profs:
            for s in p["recipes"]:
                known[s] = known.get(s, 0) + 1
        found = catalog.find_recipes(q, 60)             # what somebody in the guild can make comes first
        found.sort(key=lambda r: (int(r["spell"]) not in known, not (r.get("name") or "").lower().startswith(low), r.get("name") or ""))
        for r in found[:8]:
            n = known.get(int(r["spell"]), 0)
            out.append({"title": r["name"], "url": f"/crafts?recipe={r['spell']}" if n else "/crafts?q=" + quote(r["name"]),
                        "note": f"{r.get('profession') or 'recipe'} · " + (f"{n} crafter{'s' if n != 1 else ''}" if n else "nobody yet")})
    elif where == "bank":
        seen: dict[str, dict] = {}
        for t in g.bank["tabs"]:
            for s in t["slots"]:
                if low in s["name"].lower():
                    e = seen.setdefault(s["name"], {"n": 0, "q": s["quality"]})
                    e["n"] += s["count"]
        for name in sorted(seen, key=lambda n: (not n.lower().startswith(low), n))[:8]:
            out.append({"title": name, "url": "/bank?q=" + quote(name), "note": f"{seen[name]['n']} in the bank",
                        "cls": "item q-" + catalog.QUALITY.get(seen[name]["q"], "common")})
    elif where == "chat":
        stream = c.q("stream")
        for r in g.chat(_streams_for(c, stream), q, 0, 6):
            at = dt.datetime.fromtimestamp(r["ts_utc"], c.cfg.tz)
            text = r["text"] if len(r["text"]) <= 70 else r["text"][:69] + "…"
            out.append({"title": f"{r['who']}: {text}", "note": f"{at:%d.%m. %H:%M}", "ts": r["ts_utc"],
                        "url": f"/chat?q={quote(q)}&before={r['ts_utc'] + 1}" + (f"&stream={quote(stream)}" if stream else "")})
    return c.json(out)


@page("/chat", level=VERIFIED)
def chat(c: Ctx):
    g = c.guild
    officer = c.level >= OFFICER
    known = [s for s in g.chat_streams() if officer or s in MEMBER_STREAMS]
    stream, text, before = c.q("stream"), c.q("q"), c.qi("before")
    stream = stream if stream in known else ""
    day = c.q("day")
    if day and not before:
        try:
            before = int(dt.datetime.fromisoformat(day).replace(tzinfo=c.cfg.tz).timestamp()) + 86400
        except ValueError:
            pass
    streams = (stream,) if stream else (() if officer else MEMBER_STREAMS)
    rows = g.chat(streams, text, before, 200)
    groups: dict[str, list] = {}
    for r in rows:                                  # newest first: the day on top is today, its first line the latest
        groups.setdefault(dt.datetime.fromtimestamp(r["ts_utc"], c.cfg.tz).strftime("%A %d %B %Y"), []).append(r)
    return c.render("chat.html", title="Guild chat", groups=groups, streams=[(s, STREAMS.get(s, s)) for s in known] if officer else [],
                    stream=stream, q=text, day=day, older=rows[-1]["ts_utc"] if len(rows) == 200 else 0, officer=officer)
