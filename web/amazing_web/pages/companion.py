"""The companion's connection: the personal keys, the door a companion asks at (shared/schema.md 10) and the one where a
member's companion hands in its uploads (section 11)."""

from __future__ import annotations

from starlette.concurrency import run_in_threadpool
from starlette.requests import Request
from starlette.responses import JSONResponse, Response
from starlette.routing import Route

from .. import drop
from ..core import ADMIN, OFFICER, ROUTES, VERIFIED, Ctx, access, limited, on_server, page
from ..db import now

MAX_UPLOAD = 1024 * 1024        # the companion's files are at most 500 KB
MAX_WAITING = 40                # uploads of one member the bot has not taken yet


@page("/officer/companion", level=OFFICER, methods=("GET", "POST"))
def companion(c: Ctx):
    if c.request.method == "POST":
        act = c.f("act")
        if act == "make":
            key = drop.make_key(c.db, c.user["id"], c.name)
            c.db.audit(c.user, "companion key made")
            return c._finish(Response(drop.key_file(c.cfg.base_url, key), media_type="application/toml", headers={
                "Content-Disposition": 'attachment; filename="website.toml"', "Cache-Control": "no-store"}))
        if act == "revoke":
            uid = c.fi("uid", c.user["id"])
            if uid != c.user["id"] and c.level < ADMIN:
                return c.deny(ADMIN)
            drop.take_back(c.db, uid)
            c.db.audit(c.user, "companion key taken back", str(uid))
            return c.redirect("/officer/companion", "The key no longer works.")
        return c.redirect("/officer/companion")
    every = drop.keys(c.db)
    mine = next((k for k in every if k["user_id"] == c.user["id"]), None)
    keys = every if c.level >= ADMIN else []
    wait = drop.waiting(c.guild, c.on("signup_to_game"), c.on("plan_to_game"), c.on("wishes_to_game"))
    return c.render("companion.html", title="Companion", mine=mine, keys=keys,
                    wait={k: len(wait[k]) for k in ("signups", "plans", "answers", "wishes")})


def _who(c: Ctx) -> tuple[int, int, Response | None]:
    """(Discord id, level, None) of the key in the header, or the refusal. A companion has no browser's sign-in."""
    scheme, _, key = c.request.headers.get("authorization", "").partition(" ")
    ip = c.request.client.host if c.request.client else "?"
    uid = drop.key_owner(c.db, key.strip()) if scheme.lower() == "bearer" else None
    if uid is None:
        if limited(f"drop:{ip}", 20, 600):
            return 0, 0, c.json({"error": "too many tries"}, 429)
        return 0, 0, c.json({"error": "unknown key"}, 401)
    level = access(c.guild, c.db, c.cfg, uid)[0]
    if level < OFFICER and not (level >= VERIFIED and c.on("member_upload") and on_server(c.guild, c.cfg, uid, True)):
        return uid, level, c.json({"error": "officers and verified members only"}, 403)
    return uid, level, None


@page("/api/drop")
def api_drop(c: Ctx):
    """What waits on the website for the game: everything for an officer's companion, their own for a member's."""
    uid, level, refused = _who(c)
    if refused:
        return refused
    if level < OFFICER:
        resp = c.json(drop.waiting_for_member(c.guild, uid, c.on("signup_to_game"), c.on("wishes_to_game")))
    else:
        resp = c.json({**drop.waiting(c.guild, c.on("signup_to_game"), c.on("plan_to_game"), c.on("wishes_to_game")),
                       "characters": sorted(drop.characters(c.guild, uid).values())})
    resp.headers["Cache-Control"] = "no-store"
    return resp


async def api_upload(request: Request) -> Response:
    """A member's companion hands in a file. It is only put down here: the bot looks into it and believes a member about
    their own characters only (bot/guildledger_bot/collection/members.py)."""
    c = Ctx(request.app, request)
    uid, _, refused = await run_in_threadpool(_who, c)
    if refused:
        return refused
    if not c.on("member_upload"):
        return JSONResponse({"error": "switched off"}, 403)
    if limited(f"upload:{uid}", 120, 3600):
        return JSONResponse({"error": "too many uploads"}, 429)
    data = bytearray()
    async for part in request.stream():
        data += part
        if len(data) > MAX_UPLOAD:
            return JSONResponse({"error": "too large"}, 413)
    if data[:2] != b"\x1f\x8b":
        return JSONResponse({"error": "not a companion's file"}, 400)

    def put_down() -> bool:
        if c.db.w1("SELECT COUNT(*) n FROM member_uploads WHERE user_id=?", (uid,))["n"] >= MAX_WAITING:
            return False
        c.db.x("INSERT INTO member_uploads(user_id, at, data) VALUES(?,?,?)", (uid, now(), bytes(data)))
        return True
    if not await run_in_threadpool(put_down):
        return JSONResponse({"error": "the bot is busy"}, 429)
    return JSONResponse({"ok": True})


ROUTES.append(Route("/api/upload", api_upload, methods=["POST"]))
