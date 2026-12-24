"""The member's own settings: look, privacy, notifications, calendar address, signed-in browsers."""

from __future__ import annotations

import json
import re
import secrets

from .. import looks
from ..core import GUEST, Ctx, loads, now, page

NOTIFY = [("roster", "The raid week is published and I have a seat"), ("seat", "My seat changed or was taken off"),
          ("answer", "A raid is near and I have not answered"), ("order", "A craft order for a recipe I know, or news on my order"),
          ("bank", "An answer to my bank request"), ("approval", "Something waits for officers (officers only)")]


@page("/me", level=GUEST, methods=("GET", "POST"))
def me(c: Ctx):
    u = c.user
    if c.request.method == "POST":
        act = c.f("act")
        if act == "look":
            look = c.f("look") if c.f("look") in ("classic", "modern") else "classic"
            base, accent = (looks.valid(c.f("base")) if c.f("own_base") else None), (looks.valid(c.f("accent")) if c.f("own_accent") else None)
            c.db.x("UPDATE users SET look=?, base=?, accent=?, calm=? WHERE id=?", (look, base, accent, int(bool(c.f("calm"))), u["id"]))
            return c.redirect("/me", "Your look is saved.")
        if act == "privacy":
            bd = f"{c.fi('bm', 0, 0, 12):02d}-{c.fi('bd', 0, 0, 31):02d}"
            bd = bd if re.fullmatch(r"(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])", bd) else None
            c.db.x("UPDATE users SET hide_feed=?, birthday=? WHERE id=?", (int(bool(c.f("hide_feed"))), bd, u["id"]))
            return c.redirect("/me#privacy", "Saved.")
        if act == "notify":
            prefs = {k: bool(c.f("n_" + k)) for k, _ in NOTIFY}
            prefs["dm"] = bool(c.f("n_dm"))
            c.db.x("UPDATE users SET notify=? WHERE id=?", (json.dumps(prefs), u["id"]))
            return c.redirect("/me#notify", "Saved.")
        if act == "calkey":
            c.db.x("UPDATE users SET cal_key=? WHERE id=?", (secrets.token_urlsafe(16), u["id"]))
            return c.redirect("/me#calendar", "You have a new calendar address. The old one stopped working: subscribe again.")
        if act == "signout_others":
            c.db.x("DELETE FROM sessions WHERE user_id=? AND hash!=?", (u["id"], c.session["hash"]))
            return c.redirect("/me#browsers", "All other browsers are signed out.")
        return c.redirect("/me")
    prefs = loads(u["notify"], {}) or {}
    sessions = c.db.w("SELECT hash, created, seen, ua FROM sessions WHERE user_id=? AND expires>? ORDER BY seen DESC", (u["id"], now()))
    return c.render("me.html", title="Look and settings", prefs=prefs, kinds=NOTIFY, sessions=sessions, modern=looks.MODERN,
                    here=c.session["hash"], bm=int((u["birthday"] or "0-0").split("-")[0]), bd=int((u["birthday"] or "0-0").split("-")[1]))


@page("/me/tint", level=GUEST)
def tint(c: Ctx):
    """The Modern look's colours for a base and an accent, for the live preview."""
    return c.json({"style": looks.style("modern", c.q("base") or None, c.q("accent") or None)})
