"""The frame every page stands in: who is asking, what they may see, how a page is answered."""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import secrets
import time
from pathlib import Path
from typing import Any, Callable
from urllib.parse import quote, unquote, urlencode

from jinja2 import Environment, FileSystemLoader, select_autoescape
from markdown_it import MarkdownIt
from markupsafe import Markup, escape
from starlette.concurrency import run_in_threadpool
from starlette.requests import Request
from starlette.responses import HTMLResponse, JSONResponse, RedirectResponse, Response
from starlette.routing import Route

from . import __version__, catalog, looks
from .archive import Guild
from .config import Config
from .db import DB, loads, now

HERE = Path(__file__).parent
PUBLIC, GUEST, MEMBER, VERIFIED, LEAD, OFFICER, ADMIN = range(7)
LEVEL_NAMES = ["Public", "Guest", "Member", "Verified member", "Raid lead", "Officer", "Admin"]
SESSION_DAYS = 30
COOKIE, COOKIE_ANON, COOKIE_FLASH = "amz_s", "amz_c", "amz_f"

# switch -> (on by default, name, what it does / what it waits for)
SWITCHES: dict[str, tuple[bool, str, str]] = {
    "invite_outside": (True, "Discord invite for signed-in visitors", "Somebody who signed in with Discord and is not on our server sees the invite link. Off: they see the application form only."),
    "signup_web": (True, "Raid sign-up on the website", "Members fill in and change their raid sign-up here."),
    "builder": (True, "Roster builder", "Raid leads and officers plan the week here and publish it on the website."),
    "signup_to_game": (False, "Send website sign-ups into the game", "Through the companion of an officer who has a key (Officers > Companion), at their next login or /reload."),
    "plan_to_game": (False, "Send website raid plans into the game", "Published raid weeks and the answers to seats, the same way."),
    "wishlist_web": (True, "Wishlist changes on the website", "Members change the wishlists of their characters here. A wish is information only."),
    "wishlist_all": (True, "Everybody sees all wishlists", "Verified members see who wishes for what. Off: only their own lists; officers see all. The game's Amazing Hub shows them to every member either way."),
    "wishes_to_game": (False, "Send website wishlists into the game", "Through the companion of an officer who has a key, the same way as sign-ups."),
    "member_upload": (False, "Companion for members", "Verified members get their own companion in Discord (companion-setup). It counts for their own characters; guild chat, bank and drops from it stay marked until an officer's upload shows the same."),
    "orders": (True, "Craft orders", "Members ask for a craft, crafters take the order."),
    "bank_requests": (True, "Bank requests", "Members ask for something from the guild bank; officers decide."),
    "gallery_upload": (True, "Gallery uploads", "Verified members upload pictures and add video links."),
    "polls": (True, "Polls", "Officers ask, verified members vote."),
    "applications": (True, "Application form", "Somebody who signed in with Discord and is not on our server can send a short form; officers see the answers."),
    "public_progress": (True, "Boss progress on the visitors' page", "Shows a signed-in visitor which bosses are down, without any names."),
    "blizzard": (False, "Character pictures and gear from Blizzard", "Needs the Blizzard key in web.toml; switch on after the check in Admin > Blizzard."),
    "wowhead": (True, "Item tooltips from Wowhead", "Item links show Wowhead's tooltip; the visitor's browser asks wowhead.com for it."),
    "auctions": (False, "Auction prices", "Waits for a check of Blizzard's auction data on the server."),
    "discord_mirror": (False, "Discord on the website", "Waits for the bot round: who is online, announcements, mirrored channels."),
    "discord_write": (False, "Write to Discord from the website", "Waits for the bot round."),
    "dm_notifications": (False, "Notifications as Discord messages", "Waits for the bot round; until then they stay in the bell."),
    "raid_channels": (False, "Raid channels in Discord", "Waits for the bot round."),
}

md = MarkdownIt("commonmark", {"html": False, "linkify": False, "typographer": False}).enable("table")
_static_version = hashlib.sha1(
    "".join(f"{p.name}{p.stat().st_mtime_ns}" for p in sorted((HERE / "static").rglob("*")) if p.is_file()).encode()
).hexdigest()[:10]


# ---------------------------------------------------------------------- templates

def _gold(copper: int | None) -> Markup:
    c = int(copper or 0)
    g, s, c2 = c // 10000, c // 100 % 100, c % 100
    parts = []
    if g:
        parts.append(f'<span class="coin g">{g:,}</span>'.replace(",", "\u202f"))
    if s or g:
        parts.append(f'<span class="coin s">{s}</span>')
    if not g:
        parts.append(f'<span class="coin c">{c2}</span>')
    return Markup(" ".join(parts))


def _ago(ts: int | float | None) -> str:
    if not ts:
        return "never"
    d = time.time() - ts
    if d < 0:
        d, pre, post = -d, "in ", ""
    else:
        pre, post = "", " ago"
    for limit, unit, div in ((90, "s", 1), (5400, "min", 60), (129600, "h", 3600), (86400 * 45, "days", 86400),
                             (86400 * 540, "months", 86400 * 30.4)):
        if d < limit:
            n = max(1, round(d / div))
            return "just now" if unit == "s" else f"{pre}{n} {unit}{post}"
    return f"{pre}{round(d / (86400 * 365.25), 1):g} years{post}"


class Templates:
    def __init__(self, cfg: Config):
        self.cfg = cfg
        self.env = Environment(loader=FileSystemLoader(HERE / "templates"), autoescape=select_autoescape(["html"]),
                               trim_blocks=True, lstrip_blocks=True)
        e = self.env
        e.filters.update(gold=_gold, ago=_ago, when=self.when, md=lambda t: Markup(md.render(t or "")),
                         qual=lambda q: catalog.QUALITY.get(q if isinstance(q, int) else 1, "common"),
                         tojson_attr=lambda v: json.dumps(v, separators=(",", ":")),
                         num=lambda n: f"{int(n or 0):,}".replace(",", "\u202f"),
                         pts=lambda n: f"{(n or 0):g}" if isinstance(n, (int, float)) else "0")
        e.globals.update(icon=self.icon, version=__version__, static_v=_static_version, LEVEL_NAMES=LEVEL_NAMES,
                         item_name=catalog.name_of, item_quality=catalog.quality_of, now=now, cfg=cfg)

    def when(self, ts: int | float | None, style: str = "f") -> Markup:
        """A time the browser rewrites into the visitor's own clock; the text is the server's clock."""
        if not ts:
            return Markup("&ndash;")
        t = dt.datetime.fromtimestamp(ts, self.cfg.tz)
        fmt = {"f": "%a %d %b %Y, %H:%M", "d": "%d %b %Y", "t": "%H:%M", "D": "%A %d %B", "s": "%d.%m. %H:%M"}[style]
        return Markup(f'<time datetime="{t.isoformat()}" data-t="{style}">{escape(t.strftime(fmt))}</time>')

    @staticmethod
    def icon(name: str, cls: str = "") -> Markup:
        return Markup(f'<svg class="i {escape(cls)}" aria-hidden="true"><use href="/static/img/icons.svg?v={_static_version}#{escape(name)}"/></svg>')


# ---------------------------------------------------------------------- one request

class Ctx:
    def __init__(self, app, request: Request):
        self.app, self.request = app, request
        self.cfg: Config = app.state.cfg
        self.db: DB = app.state.db
        self.guild = Guild(self.db, self.cfg)
        self.settings = self.db.settings()
        self.user: dict | None = None
        self.session: dict | None = None
        self.level = self.real_level = PUBLIC
        self.chars: list[dict] = []
        self.main: dict | None = None
        self.form: dict[str, Any] = {}
        self.files: dict[str, Any] = {}
        self._flash: tuple[str, str] | None = None
        self._cookies: list[tuple] = []
        self.anon = request.cookies.get(COOKIE_ANON) or ""
        self.guest_name = ""
        self.looking = False       # the linking week: sees what a verified member sees, changes nothing
        self.outside = False       # signed in, but not on our Discord server: no part of the website opens

    # ---- who

    def load_user(self) -> None:
        token = self.request.cookies.get(COOKIE)
        if not token:
            return
        h = hashlib.sha256(token.encode()).hexdigest()
        s = self.db.w1("SELECT * FROM sessions WHERE hash=? AND expires>?", (h, now()))
        if not s:
            return
        u = self.db.w1("SELECT * FROM users WHERE id=?", (s["user_id"],))
        if not u:
            return
        self.session, self.user = dict(s), dict(u)
        if now() - s["seen"] > 3600:        # renew while used
            self.db.x("UPDATE sessions SET seen=?, expires=? WHERE hash=?", (now(), now() + SESSION_DAYS * 86400, h))
            self.db.x("UPDATE users SET seen=? WHERE id=?", (now(), u["id"]))
            self._cookies.append((COOKIE, token, SESSION_DAYS * 86400))
        self.real_level, self.chars, self.main = access(self.guild, self.db, self.cfg, u["id"])
        if not self.main:           # a raid guest's character, as the officer who accepted them wrote it
            g = self.db.w1("SELECT note FROM roles WHERE user_id=? AND role='guest'", (u["id"],))
            self.guest_name = (g["note"] or "").strip() if g else ""
        looks = self.real_level < VERIFIED and self.guild.looks_only(u["id"])
        if not on_server(self.guild, self.cfg, u["id"], self.real_level >= GUEST or looks):
            self.real_level, self.outside, self.chars, self.main, self.guest_name = PUBLIC, True, [], None, ""
        elif looks:
            self.real_level, self.looking = VERIFIED, True
        va = s["view_as"]
        self.level = va if (va is not None and self.real_level == ADMIN and 0 <= va <= ADMIN) else self.real_level

    @property
    def member(self) -> str:
        """The player's key (their main character, lower case), "" without a character."""
        if self.main:
            return self.guild.owner(self.main["member"])
        return self.guest_name.split("-", 1)[0].lower()

    @property
    def name(self) -> str:
        return self.main["name"] if self.main else self.guest_name or (self.user or {}).get("name", "")

    @property
    def csrf(self) -> str:
        if self.session:
            return self.session["csrf"]
        if not self.anon:
            self.anon = secrets.token_urlsafe(18)
            self._cookies.append((COOKIE_ANON, self.anon, 86400))
        return self.anon

    def on(self, switch: str) -> bool:
        v = self.settings.get("sw_" + switch)
        return SWITCHES[switch][0] if v is None else v == "1"

    def text(self, key: str, default: str = "") -> str:
        return self.settings.get("text_" + key) or default

    def pref(self, key: str, default: Any = None) -> Any:
        """What this member arranged for themselves (roster columns, the Home page): kept with their account."""
        prefs = loads((self.user or {}).get("prefs"), {})
        return prefs.get(key, default) if isinstance(prefs, dict) else default

    def set_pref(self, key: str, value: Any) -> None:
        prefs = loads(self.user.get("prefs"), {})
        prefs = prefs if isinstance(prefs, dict) else {}
        if value is None:
            prefs.pop(key, None)
        else:
            prefs[key] = value
        self.user["prefs"] = json.dumps(prefs, separators=(",", ":"))
        self.db.x("UPDATE users SET prefs=? WHERE id=?", (self.user["prefs"], self.user["id"]))

    # ---- answers

    def flash(self, message: str, kind: str = "ok") -> None:
        self._flash = (kind, message)

    def _finish(self, resp: Response) -> Response:
        for name, value, age in self._cookies:
            resp.set_cookie(name, value, max_age=age, httponly=True, secure=self.cfg.secure, samesite="lax", path="/")
        if self._flash:
            resp.set_cookie(COOKIE_FLASH, quote("|".join(self._flash)), max_age=30, httponly=True,
                            secure=self.cfg.secure, samesite="lax", path="/")
        return resp

    def redirect(self, url: str, flash: str | None = None, kind: str = "ok") -> Response:
        if flash:
            self.flash(flash, kind)
        return self._finish(RedirectResponse(url, status_code=303))

    def download(self, text: str, name: str, kind: str = "text/csv; charset=utf-8") -> Response:
        return self._finish(Response(text, media_type=kind, headers={
            "Content-Disposition": f'attachment; filename="{name}"', "Cache-Control": "no-store"}))

    def json(self, data: Any, status: int = 200) -> Response:
        return self._finish(JSONResponse(data, status_code=status))

    def render(self, template: str, status: int = 200, **kw: Any) -> Response:
        flash = None
        raw = self.request.cookies.get(COOKIE_FLASH)
        if raw and not self._flash:
            kind, _, message = unquote(raw).partition("|")
            flash = {"kind": kind if kind in ("ok", "warn", "bad") else "ok", "text": message}
        u = self.user or {}
        look = u.get("look") or self.request.cookies.get("amz_look") or "classic"
        look = look if look in ("classic", "modern") else "classic"
        unread = self.db.w1("SELECT COUNT(*) n FROM notifications WHERE user_id=? AND read=0", (u["id"],))["n"] if u else 0
        html = self.app.state.templates.env.get_template(template).render(
            c=self, user=self.user, level=self.level, real_level=self.real_level, main=self.main, chars=self.chars,
            look=look, look_style=looks.style(look, u.get("base"), u.get("accent")), calm=bool(u.get("calm")),
            flash=flash, unread=unread, path=self.request.url.path, csrf=self.csrf, on=self.on, guild=self.guild,
            PUBLIC=PUBLIC, GUEST=GUEST, MEMBER=MEMBER, VERIFIED=VERIFIED, LEAD=LEAD, OFFICER=OFFICER, ADMIN=ADMIN, **kw)
        resp = HTMLResponse(html, status_code=status)
        if raw and not self._flash:
            resp.delete_cookie(COOKIE_FLASH, path="/")
        return self._finish(resp)

    def deny(self, need: int) -> Response:
        if not self.user:
            return self.redirect("/signin?" + urlencode({"next": self.request.url.path}))
        return self.render("denied.html", status=403, need=need)

    def not_found(self, what: str = "page") -> Response:
        return self.render("error.html", status=404, title="Not found", text=f"This {what} does not exist (any more).")

    # ---- small helpers for forms

    def f(self, key: str, default: str = "", limit: int = 4000) -> str:
        v = self.form.get(key, default)
        return (v if isinstance(v, str) else default).strip()[:limit]

    def fi(self, key: str, default: int = 0, lo: int | None = None, hi: int | None = None) -> int:
        try:
            v = int(str(self.form.get(key, default)).strip())
        except (TypeError, ValueError):
            v = default
        if lo is not None:
            v = max(lo, v)
        if hi is not None:
            v = min(hi, v)
        return v

    def q(self, key: str, default: str = "") -> str:
        return (self.request.query_params.get(key) or default).strip()[:200]

    def qi(self, key: str, default: int = 0) -> int:
        try:
            return int(self.request.query_params.get(key, default))
        except (TypeError, ValueError):
            return default


def access(guild: Guild, db: DB, cfg: Config, uid: int) -> tuple[int, list[dict], dict | None]:
    """(level, the user's linked characters, their main) from the bot's tables and the website's roles."""
    chars = guild.user_chars(uid)
    inside = [c for c in chars if c.get("in_guild")]
    roles = {r["role"] for r in db.w("SELECT role FROM roles WHERE user_id=?", (uid,))}
    main = None
    if chars:
        keys = {c["member"]: c for c in chars}
        top = next((guild.owner(k) for k in keys), None)
        main = keys.get(top) or guild.index.get(top or "") or (inside or chars)[0]
    level = PUBLIC
    if guild.is_guest(uid) or "guest" in roles:
        level = GUEST
    if guild.claim(uid):
        level = max(level, MEMBER)
    if inside:
        level = VERIFIED
        if "lead" in roles:
            level = LEAD
        if any(c.get("rank_index") is not None and c["rank_index"] <= cfg.officer_max_rank for c in inside):
            level = OFFICER
    if uid in cfg.admins:
        level = ADMIN
    return level, chars, main


def on_server(guild: Guild, cfg: Config, uid: int, known: bool) -> bool:
    """The door (admin, 2026-12-25): only people on our Discord server get into the website. The bot's list of the
    server's members decides. While the bot has not written it yet: whoever the bot knows (`known`: a raid guest, a
    named or linked character, the linking week) and has not seen leave. An admin of the website always gets in."""
    if uid in cfg.admins:
        return True
    listed = guild.on_server(uid)
    if listed is not None:
        return listed
    return known and not guild.left_server(uid)


# ---------------------------------------------------------------------- routes

ROUTES: list[Route] = []
_hits: dict[str, list[float]] = {}


def limited(key: str, times: int, seconds: int) -> bool:
    """True when `key` did this more than `times` in `seconds` (in memory; enough for one small server)."""
    t = time.time()
    hits = [h for h in _hits.get(key, []) if h > t - seconds]
    hits.append(t)
    _hits[key] = hits
    if len(_hits) > 5000:
        _hits.clear()
    return len(hits) > times


# What somebody who only looks may still send: signing out and how the site looks for them.
LOOK_MAY = ("/me", "/home/arrange", "/roster/columns", "/notifications")
LOOK_TEXT = "You can look at everything this week. To take part, link your character first (in our Discord: verify-here)."


def page(path: str, level: int = PUBLIC, methods: tuple[str, ...] = ("GET",), switch: str | None = None,
         csrf: bool = True) -> Callable:
    """Registers `fn(c: Ctx) -> Response`. POSTs need the CSRF token; a switched-off feature answers 404."""
    def deco(fn: Callable) -> Callable:
        async def endpoint(request: Request) -> Response:
            c = Ctx(request.app, request)
            await run_in_threadpool(c.load_user)
            if c.level < level:
                return await run_in_threadpool(c.deny, level)
            if switch and not c.on(switch):
                return await run_in_threadpool(c.render, "error.html", 404, title="Switched off",
                                               text="This part of the website is switched off at the moment.")
            if request.method == "POST" and c.looking and not (path in LOOK_MAY or path.startswith("/auth/")):
                if request.headers.get("content-type", "").startswith("application/json"):
                    return c.json({"error": LOOK_TEXT}, 403)
                return await run_in_threadpool(c.redirect, path if "{" not in path and "GET" in methods else "/home", LOOK_TEXT, "warn")
            if request.method == "POST":
                ctype = request.headers.get("content-type", "")
                if ctype.startswith("application/json"):
                    try:
                        body = await request.json()
                    except ValueError:
                        body = {}
                    c.form = body if isinstance(body, dict) else {}
                    token = request.headers.get("x-csrf", "")
                else:
                    form = await request.form(max_files=12, max_fields=400)
                    for k, v in form.multi_items():
                        if hasattr(v, "filename"):
                            c.files.setdefault(k, []).append(v)
                        elif k in c.form:
                            had = c.form[k]
                            c.form[k] = (had if isinstance(had, list) else [had]) + [v]
                        else:
                            c.form[k] = v
                    token = str(c.form.get("csrf") or request.headers.get("x-csrf", ""))
                real = c.session["csrf"] if c.session else c.anon
                if csrf and (not real or not secrets.compare_digest(token, real)):
                    return await run_in_threadpool(c.render, "error.html", 400, title="Please try again",
                                                   text="The form was open for too long. Go back, reload the page and send it again.")
            return await run_in_threadpool(fn, c)
        ROUTES.append(Route(path, endpoint, methods=list(methods), name=fn.__name__))
        return fn
    return deco


def local(url: str | None, default: str = "/home") -> str:
    """`url` when it is a path on this site, else `default`: nobody is sent to another site by a form field."""
    return url if url and url.startswith("/") and not url.startswith("//") and "\\" not in url else default


def many(v: Any) -> list[str]:
    return [str(x) for x in v] if isinstance(v, list) else [str(v)] if v not in (None, "") else []


__all__ = ["ADMIN", "GUEST", "LEAD", "MEMBER", "OFFICER", "PUBLIC", "VERIFIED", "Ctx", "page", "limited", "local", "many",
           "loads", "now", "SWITCHES", "LEVEL_NAMES", "Templates", "ROUTES"]
