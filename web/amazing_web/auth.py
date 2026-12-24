"""Signing in: Discord (OAuth2, scope identify), one-time links, and test sign-ins for the demo."""

from __future__ import annotations

import hashlib
import secrets
from urllib.parse import urlencode

import httpx

from .core import ADMIN, COOKIE, PUBLIC, SESSION_DAYS, Ctx, limited, local, page
from .db import DB, now

DISCORD_AUTH = "https://discord.com/oauth2/authorize"
DISCORD_TOKEN = "https://discord.com/api/oauth2/token"
DISCORD_ME = "https://discord.com/api/users/@me"
LINK_MINUTES = 15
COOKIE_OAUTH = "amz_o"


def _safe_next(url: str | None) -> str:
    return local(url)


def upsert_user(db: DB, uid: int, name: str, avatar: str | None = None) -> None:
    db.x("INSERT INTO users(id, name, avatar, created, seen, cal_key) VALUES(?,?,?,?,?,?)"
         " ON CONFLICT(id) DO UPDATE SET name=excluded.name, avatar=COALESCE(excluded.avatar, avatar), seen=excluded.seen",
         (uid, name, avatar, now(), now(), secrets.token_urlsafe(16)))


def start_session(c: Ctx, uid: int) -> None:
    token = secrets.token_urlsafe(32)
    c.db.x("INSERT INTO sessions(hash, user_id, created, seen, expires, ua, csrf) VALUES(?,?,?,?,?,?,?)",
           (hashlib.sha256(token.encode()).hexdigest(), uid, now(), now(), now() + SESSION_DAYS * 86400,
            c.request.headers.get("user-agent", "")[:200], secrets.token_urlsafe(18)))
    c.db.x("DELETE FROM sessions WHERE expires<?", (now(),))
    c._cookies.append((COOKIE, token, SESSION_DAYS * 86400))


def mint_link(db: DB, uid: int, name: str = "", by: int | None = None, minutes: int = LINK_MINUTES) -> str:
    """A one-time sign-in token for a Discord user (the bot round calls this; the admin page and the CLI do now)."""
    token = secrets.token_urlsafe(24)
    db.x("INSERT INTO login_links(hash, user_id, name, created, expires, by) VALUES(?,?,?,?,?,?)",
         (hashlib.sha256(token.encode()).hexdigest(), uid, name, now(), now() + minutes * 60, by))
    db.x("DELETE FROM login_links WHERE expires<?", (now() - 86400,))
    return token


@page("/signin")
def signin(c: Ctx):
    if c.user:
        return c.redirect(_safe_next(c.q("next")))
    return c.render("signin.html", next=_safe_next(c.q("next")), discord=bool(c.cfg.discord_client_id),
                    demo=c.cfg.demo_login)


@page("/auth/discord")
def discord_start(c: Ctx):
    if not c.cfg.discord_client_id:
        return c.redirect("/signin", "Signing in with Discord is not set up yet.", "warn")
    state = secrets.token_urlsafe(18)
    c.db.x("DELETE FROM oauth_states WHERE created<?", (now() - 900,))
    c.db.x("INSERT INTO oauth_states(state, created, next) VALUES(?,?,?)", (state, now(), _safe_next(c.q("next"))))
    c._cookies.append((COOKIE_OAUTH, state, 900))       # the answer must come back to the browser that asked
    return c.redirect(DISCORD_AUTH + "?" + urlencode({
        "client_id": c.cfg.discord_client_id, "response_type": "code", "scope": "identify", "state": state,
        "redirect_uri": c.cfg.base_url + "/auth/discord/callback", "prompt": "none"}))


@page("/auth/discord/callback")
def discord_back(c: Ctx):
    st = c.db.w1("SELECT * FROM oauth_states WHERE state=? AND created>?", (c.q("state"), now() - 900))
    code = c.request.query_params.get("code")
    same_browser = secrets.compare_digest(c.request.cookies.get(COOKIE_OAUTH, ""), c.q("state")) if c.q("state") else False
    if not st or not code or not same_browser:
        return c.redirect("/signin", "Discord did not sign you in. Please try again.", "warn")
    c.db.x("DELETE FROM oauth_states WHERE state=?", (st["state"],))
    try:
        with httpx.Client(timeout=10) as http:
            tok = http.post(DISCORD_TOKEN, data={
                "grant_type": "authorization_code", "code": code,
                "redirect_uri": c.cfg.base_url + "/auth/discord/callback"},
                auth=(c.cfg.discord_client_id, c.cfg.discord_client_secret))
            tok.raise_for_status()
            me = http.get(DISCORD_ME, headers={"Authorization": "Bearer " + tok.json()["access_token"]})
            me.raise_for_status()
            who = me.json()
    except (httpx.HTTPError, KeyError, ValueError):
        return c.redirect("/signin", "Discord could not be reached. Please try again in a moment.", "bad")
    uid = int(who["id"])
    upsert_user(c.db, uid, who.get("global_name") or who.get("username") or "Member", who.get("avatar"))
    start_session(c, uid)
    return c.redirect(st["next"] or "/home")


@page("/auth/link/{token}", methods=("GET", "POST"), csrf=False)
def one_time(c: Ctx):
    """GET shows a button (link previews must not use the link up); POST signs in."""
    if limited("link:" + (c.request.client.host if c.request.client else "?"), 20, 600):
        return c.render("error.html", 429, title="Too many tries", text="Please wait ten minutes.")
    h = hashlib.sha256(c.request.path_params["token"].encode()).hexdigest()
    row = c.db.w1("SELECT * FROM login_links WHERE hash=? AND used IS NULL AND expires>?", (h, now()))
    if not row:
        return c.render("error.html", 410, title="This link is used up",
                        text="A sign-in link works once and for 15 minutes. Ask for a new one, or sign in with Discord.")
    if c.request.method == "GET":
        return c.render("link.html", name=row["name"])
    c.db.x("UPDATE login_links SET used=? WHERE hash=?", (now(), h))
    upsert_user(c.db, row["user_id"], row["name"] or "Member")
    start_session(c, row["user_id"])
    return c.redirect("/home", "You are signed in. This browser stays signed in for 30 days.")


@page("/auth/logout", methods=("POST",))
def logout(c: Ctx):
    if c.session:
        c.db.x("DELETE FROM sessions WHERE hash=?", (c.session["hash"],))
    resp = c.redirect("/")
    resp.delete_cookie(COOKIE, path="/")
    return resp


@page("/auth/demo/{who}")
def demo_signin(c: Ctx):
    """Test sign-ins on synthetic data (web.toml demo_login = true). Never on the real site."""
    from . import demo
    who = c.request.path_params["who"]
    if not c.cfg.demo_login or who not in demo.USERS:
        return c.not_found()
    uid, name = demo.USERS[who]
    upsert_user(c.db, uid, name)
    start_session(c, uid)
    return c.redirect(_safe_next(c.q("next")))


@page("/auth/view-as", level=PUBLIC, methods=("POST",))
def view_as(c: Ctx):
    """The admin looks at the site as another level would see it."""
    if c.real_level != ADMIN or not c.session:
        return c.not_found()
    lv = c.fi("level", ADMIN, 0, ADMIN)
    c.db.x("UPDATE sessions SET view_as=? WHERE hash=?", (None if lv == ADMIN else lv, c.session["hash"]))
    return c.redirect(local(c.f("back")))
