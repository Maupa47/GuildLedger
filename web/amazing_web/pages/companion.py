"""The companion's connection: an officer's personal key, and the door a companion asks at (shared/schema.md 10)."""

from __future__ import annotations

from starlette.responses import Response

from .. import drop
from ..core import ADMIN, OFFICER, Ctx, access, limited, page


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
            c.db.x("DELETE FROM companion_keys WHERE user_id=?", (uid,))
            c.db.audit(c.user, "companion key taken back", str(uid))
            return c.redirect("/officer/companion", "The key no longer works.")
        return c.redirect("/officer/companion")
    mine = c.db.w1("SELECT * FROM companion_keys WHERE user_id=?", (c.user["id"],))
    keys = c.db.w("SELECT * FROM companion_keys ORDER BY name COLLATE NOCASE") if c.level >= ADMIN else []
    wait = drop.waiting(c.guild, c.on("signup_to_game"), c.on("plan_to_game"))
    return c.render("companion.html", title="Companion", mine=mine, keys=keys,
                    wait={k: len(wait[k]) for k in ("signups", "plans", "answers")})


@page("/api/drop")
def api_drop(c: Ctx):
    """For companions only: a key in the header, never a browser's sign-in."""
    scheme, _, key = c.request.headers.get("authorization", "").partition(" ")
    ip = c.request.client.host if c.request.client else "?"
    uid = drop.key_owner(c.db, key.strip()) if scheme.lower() == "bearer" else None
    if uid is None:
        if limited(f"drop:{ip}", 20, 600):
            return c.json({"error": "too many tries"}, 429)
        return c.json({"error": "unknown key"}, 401)
    if access(c.guild, c.db, c.cfg, uid)[0] < OFFICER:
        return c.json({"error": "officers only"}, 403)
    resp = c.json(drop.waiting(c.guild, c.on("signup_to_game"), c.on("plan_to_game")))
    resp.headers["Cache-Control"] = "no-store"
    return resp
