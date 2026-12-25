"""The admin's pages: switches, texts, the landing picture, sign-in links, the Blizzard check, the audit log."""

from __future__ import annotations

import io
import json
import secrets
from pathlib import Path

from .. import seed
from ..auth import mint_link
from ..blizzard import Blizzard, slug
from ..core import ADMIN, LEVEL_NAMES, SWITCHES, Ctx, now, page

TEXTS = [("tagline", "The line under the guild's name (public)", 1), ("about", "Who we are (public)", 4),
         ("join", "How to join (public, a numbered list works)", 5), ("raid_start", "Usual raid start, server time (e.g. 20:00)", 1)]


@page("/admin", level=ADMIN, methods=("GET", "POST"))
def admin(c: Ctx):
    if c.request.method == "POST":
        act = c.f("act")
        if act == "switches":
            for key in SWITCHES:
                c.db.set("sw_" + key, "1" if c.f("sw_" + key) else "0")
            c.db.audit(c.user, "switches", ", ".join(k for k in SWITCHES if c.f("sw_" + k)))
            return c.redirect("/admin#switches", "The switches are saved.")
        if act == "texts":
            for key, _, _ in TEXTS:
                c.db.set("text_" + key, c.f(key, limit=3000))
            return c.redirect("/admin#texts", "The texts are saved.")
        if act == "picture":
            f = next((x for x in c.files.get("picture", []) if getattr(x, "filename", "")), None)
            if not f:
                return c.redirect("/admin#picture", "Choose a picture first.", "warn")
            try:
                from PIL import Image, ImageOps
                img = ImageOps.exif_transpose(Image.open(io.BytesIO(f.file.read(30 * 1024 * 1024)))).convert("RGB")
            except Exception:
                return c.redirect("/admin#picture", "That file is not a picture the site can read.", "bad")
            img.thumbnail((2560, 2560))
            name = f"landing-{secrets.token_urlsafe(6)}.jpg"
            img.save(Path(c.cfg.files_dir, "site", name), "JPEG", quality=86, optimize=True)
            old = c.settings.get("landing_image")
            if old:
                Path(c.cfg.files_dir, "site", old).unlink(missing_ok=True)
            c.db.set("landing_image", name)
            c.db.audit(c.user, "landing picture", name)
            return c.redirect("/admin#picture", "The visitors' page shows the new picture.")
        if act == "picture_remove":
            old = c.settings.get("landing_image")
            if old:
                Path(c.cfg.files_dir, "site", old).unlink(missing_ok=True)
            c.db.set("landing_image", "")
            return c.redirect("/admin#picture", "The drawn landscape is back.")
        if act == "link":
            uid = c.f("uid")
            if not uid.isdigit() or len(uid) < 15:
                return c.redirect("/admin#links", "A Discord id is the long number (Discord: right-click a member, Copy User ID).", "warn")
            token = mint_link(c.db, int(uid), c.f("name", limit=40), by=c.user["id"])
            c.db.audit(c.user, "sign-in link", uid)
            return c.render("admin_link.html", title="Sign-in link", url=f"{c.cfg.base_url}/auth/link/{token}", name=c.f("name"))
        if act == "seed":
            return c.redirect("/admin", f"{seed.guides(c.db)} starting guide(s) added.")
        return c.redirect("/admin")
    db_size = lambda p: Path(p).stat().st_size if Path(p).exists() else 0  # noqa: E731
    return c.render(
        "admin.html", title="Admin", switches=SWITCHES, texts=[(k, label, rows, c.text(k)) for k, label, rows in TEXTS],
        picture=c.settings.get("landing_image"), levels=list(enumerate(LEVEL_NAMES)),
        info={"archive": db_size(c.cfg.archive_db), "web": db_size(c.cfg.web_db), "guild": c.guild.key or "not found",
              "members": len(c.guild.members), "users": c.db.w1("SELECT COUNT(*) n FROM users")["n"],
              "sessions": c.db.w1("SELECT COUNT(*) n FROM sessions WHERE expires>?", (now(),))["n"],
              "outbox": c.db.w1("SELECT COUNT(*) n FROM outbox WHERE taken=0")["n"],
              "discord": bool(c.cfg.discord_client_id and c.cfg.discord_client_secret), "blizzard": Blizzard(c.db, c.cfg).ready,
              "demo": c.cfg.demo_login},
        audit=c.db.w("SELECT * FROM audit ORDER BY id DESC LIMIT 40"))


@page("/admin/blizzard", level=ADMIN, methods=("GET", "POST"))
def blizzard_check(c: Ctx):
    b = Blizzard(c.db, c.cfg)
    result = None
    if c.request.method == "POST" and b.ready:
        name = c.f("name", limit=60)
        calls = []
        base = f"/profile/wow/character/{slug(name)}"
        for label, path, ns in (("Character", base, "profile"), ("Gear", base + "/equipment", "profile"),
                                ("Picture", base + "/character-media", "profile"),
                                ("Guild roster", f"/data/wow/guild/{c.cfg.guild_slug}/roster", "profile")):
            status, data = b.get(path, ns, fresh=True)
            calls.append({"label": label, "path": path, "status": status, "raw": json.dumps(data, indent=1, ensure_ascii=False)[:6000] if data is not None else ""})
        result = {"name": name, "calls": calls, "parsed": b.character(name)}
        c.db.audit(c.user, "blizzard check", name)
    return c.render("admin_blizzard.html", title="Blizzard check", ready=b.ready, result=result,
                    cached=c.db.w1("SELECT COUNT(*) n, SUM(ok) ok FROM blizzard_cache WHERE key!='token'"))
