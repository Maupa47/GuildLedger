"""The public pages, the member's home, search and the bell."""

from __future__ import annotations

import hashlib

from .. import catalog, jobs
from ..core import ADMIN, GUEST, OFFICER, PUBLIC, VERIFIED, Ctx, limited, loads, now, page

PAGES = [("/home", "Home", GUEST), ("/raids", "Raids this week", GUEST), ("/raids/signup", "My raid sign-up", GUEST),
         ("/raids/history", "Raid history", VERIFIED), ("/roster", "Roster", VERIFIED), ("/loot", "Points", GUEST),
         ("/loot/history", "Loot history", VERIFIED), ("/loot/wishlist", "My wishlist", VERIFIED), ("/items", "Item database", GUEST),
         ("/crafts", "Crafts", VERIFIED), ("/crafts/orders", "Craft orders", VERIFIED), ("/bank", "Guild bank", VERIFIED),
         ("/calendar", "Calendar", GUEST), ("/guides", "Guides", GUEST), ("/gallery", "Gallery", VERIFIED),
         ("/hall", "Hall of fame", VERIFIED), ("/polls", "Polls", VERIFIED), ("/feed", "Guild feed", VERIFIED),
         ("/chat", "Guild chat", VERIFIED), ("/discord", "Discord", VERIFIED), ("/me", "Look and settings", GUEST), ("/officer", "Officers", OFFICER)]


def landing_picture(c: Ctx) -> str | None:
    name = c.settings.get("landing_image")
    return f"/files/site/{name}" if name else None


@page("/")
def landing(c: Ctx):
    """Three doors. Nobody signed in: the welcome page with the sign-in button, nothing of the guild. Signed in and on
    our Discord server: the website (or, without a character yet, what to do in Discord). Signed in and not on the
    server: this page, with the invite and the application form."""
    if not c.user:
        return c.render("signin.html", next="/home", discord=bool(c.cfg.discord_client_id), demo=c.cfg.demo_login)
    preview = bool(c.q("public")) and c.real_level >= ADMIN          # the admin looks at what a visitor from outside gets
    if c.level >= GUEST and not preview:
        return c.redirect("/home")
    if not c.outside and not preview:
        return c.render("almost.html", title="One step left")
    progress = c.guild.progress if c.on("public_progress") else []
    stats = {"members": len(c.guild.members), "sixty": sum(1 for m in c.guild.members if (m["level"] or 0) >= 60),
             "raids": len(c.guild.raids(limit=500)), "kills": sum(b["kills"] for i in progress for b in i["bosses"])}
    return c.render("landing.html", title="Welcome", progress=progress, stats=stats, picture=landing_picture(c),
                    invite=c.cfg.discord_invite if c.on("invite_outside") else "",
                    tagline=c.text("tagline", "A guild on World of Warcraft: Forever. Alliance, EU."),
                    about=c.text("about", "We raid together, craft for each other and keep it friendly. Everybody who plays with us "
                                          "gets the same tools: one addon pack in game, one Discord, one website."),
                    how=c.text("join", "1. Say hello in our Discord.\n2. Tell us about your character with the short form.\n"
                                       "3. An officer invites you in game. Install the Amazing Forever Guild Pack and you are set."))


@page("/join", methods=("GET", "POST"), switch="applications")
def join(c: Ctx):
    """The application form: only for a signed-in Discord account, so the officers know who wrote, and one open
    application per account."""
    if not c.user:
        return c.deny(GUEST)
    uid = c.user["id"]
    waiting = c.db.w1("SELECT created FROM applications WHERE user_id=? AND state='new' ORDER BY created DESC", (uid,))
    if c.request.method == "POST":
        ip = c.request.client.host if c.request.client else "?"
        if c.f("website"):                    # a field people never see: only machines fill it
            return c.redirect("/join", "Thank you! An officer will get back to you.")
        if waiting:
            return c.redirect("/join", "We have your application already. An officer will get back to you.", "warn")
        if limited("join:" + ip, 3, 3600) or limited(f"join:{uid}", 2, 86400):
            return c.redirect("/join", "That was a lot of forms. Please try again tomorrow.", "warn")
        name = c.f("name", limit=40)
        if len(name) < 2:
            return c.redirect("/join", "Please tell us your character's name.", "warn")
        c.db.x("INSERT INTO applications(created, name, cls, role, about, discord, exp, ip_hash, user_id) VALUES(?,?,?,?,?,?,?,?,?)",
               (now(), name, c.f("cls", limit=30), c.f("role", limit=30), c.f("about", limit=1500), c.user["name"][:60],
                c.f("exp", limit=800), hashlib.sha256(ip.encode()).hexdigest()[:16], uid))
        jobs.tell_officers(c.guild, c.db, c.cfg, f"New application: {name}", "Read it and answer in Discord.", "/officer#apps")
        return c.redirect("/join", "Thank you! An officer will get back to you, usually in Discord.")
    return c.render("join.html", title="Join us", waiting=waiting)


@page("/privacy")
def privacy(c: Ctx):
    return c.render("privacy.html", title="Privacy")


@page("/api/search", level=GUEST)
def search(c: Ctx):
    q = c.q("q").lower()
    out = []
    if not q:
        return c.json([{"title": t, "url": u, "kind": "page"} for u, t, lv in PAGES if c.level >= lv][:9])
    out += [{"title": t, "url": u, "kind": "page"} for u, t, lv in PAGES if c.level >= lv and q in t.lower()][:4]
    if c.level >= VERIFIED:
        hits = [m for m in c.guild.members if q in m["member"]]
        hits.sort(key=lambda m: (not m["member"].startswith(q), m["member"]))
        out += [{"title": m["name"], "url": f"/c/{m['name']}", "kind": m["class_name"] or "member", "cls": f"cc c-{m['cls']}"} for m in hits[:6]]
    for g in c.db.w("SELECT slug, title FROM guides WHERE published=1 AND title LIKE ? LIMIT 4", (f"%{q}%",)):
        out.append({"title": g["title"], "url": f"/guides/{g['slug']}", "kind": "guide"})
    for i in catalog.find_items(q, 7):
        out.append({"title": catalog.name_of(i), "url": f"/item/{i}", "kind": "item",
                    "cls": "item q-" + catalog.QUALITY.get(catalog.quality_of(i), "common")})
    if c.level >= VERIFIED:
        for r in catalog.find_recipes(q, 4):
            out.append({"title": r["name"], "url": f"/crafts?recipe={r['spell']}", "kind": "recipe"})
    return c.json(out[:20])


@page("/api/pulse", level=PUBLIC)
def pulse(c: Ctx):
    if not c.user:
        return c.json({"unread": 0})
    n = c.db.w1("SELECT COUNT(*) n FROM notifications WHERE user_id=? AND read=0", (c.user["id"],))["n"]
    return c.json({"unread": n})


@page("/notifications", level=GUEST, methods=("GET", "POST"))
def notifications(c: Ctx):
    if c.request.method == "POST":
        c.db.x("UPDATE notifications SET read=1 WHERE user_id=?", (c.user["id"],))
        return c.redirect("/notifications")
    rows = c.db.w("SELECT * FROM notifications WHERE user_id=? ORDER BY at DESC LIMIT 60", (c.user["id"],))
    resp = c.render("notifications.html", title="Notifications", rows=rows, prefs=loads(c.user["notify"], {}))
    c.db.x("UPDATE notifications SET read=1 WHERE user_id=? AND at<?", (c.user["id"], now() - 5))
    return resp
