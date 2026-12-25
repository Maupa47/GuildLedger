"""Guides, gallery, hall of fame, polls, the yearly review and the Discord page."""

from __future__ import annotations

import datetime as dt
import io
import json
import re
import secrets
from pathlib import Path
from urllib.parse import urlparse

from .. import badges, catalog, gamelists, seed
from ..core import GUEST, LEAD, OFFICER, VERIFIED, Ctx, loads, many, md, now, page
from ..raidweek import mkey
from .common import my_keys

YT = re.compile(r"(?:youtube\.com/(?:watch\?(?:.*&)?v=|embed/|shorts/)|youtu\.be/)([A-Za-z0-9_-]{11})")
SITES = {"wowhead.com": "Wowhead", "icy-veins.com": "Icy Veins", "method.gg": "Method", "youtube.com": "YouTube", "youtu.be": "YouTube",
         "twitch.tv": "Twitch", "warcraftlogs.com": "Warcraft Logs", "worldofwarcraft.blizzard.com": "Blizzard", "curseforge.com": "CurseForge"}
MAX_UPLOAD = 15 * 1024 * 1024


def _site(url: str) -> str:
    host = (urlparse(url).hostname or "").removeprefix("www.")
    return next((name for dom, name in SITES.items() if host == dom or host.endswith("." + dom)), host)


def _links(text: str) -> list[dict]:
    """One link per line: "Title | https://…" or just the address. Only http(s) addresses are kept."""
    out = []
    for line in text.splitlines()[:20]:
        title, _, url = line.rpartition("|") if "|" in line else ("", "", line)
        url = url.strip()
        if urlparse(url).scheme in ("http", "https") and urlparse(url).hostname:
            out.append({"title": title.strip()[:100] or _site(url), "url": url[:400], "site": _site(url)})
    return out


def _videos(text: str) -> list[dict]:
    out = []
    for line in text.splitlines()[:12]:
        title, _, url = line.rpartition("|") if "|" in line else ("", "", line)
        hit = YT.search(url)
        if hit:
            out.append({"id": hit[1], "title": title.strip()[:100]})
    return out


# ---------------------------------------------------------------------- guides

@page("/guides", level=GUEST, methods=("GET", "POST"))
def guides(c: Ctx):
    if c.request.method == "POST":
        if c.level < LEAD:
            return c.deny(LEAD)
        if c.fi("instance"):
            slug = seed.raid_guide(c.db, c.fi("instance"), c.name)
            return c.redirect(f"/guides/{slug}/edit" if slug else "/guides", "The frame is there: now it needs your words.")
        title = c.f("title", limit=80)
        if len(title) < 3:
            return c.redirect("/guides", "Give the guide a title.", "warn")
        slug = base = seed.slugify(title)
        n = 2
        while c.db.w1("SELECT 1 FROM guides WHERE slug=?", (slug,)):
            slug, n = f"{base}-{n}", n + 1
        c.db.x("INSERT INTO guides(slug, title, kind, summary, body, sort, published, updated, updated_by) VALUES(?,?,?,?,?,?,0,?,?)",
               (slug, title, c.f("kind", "general", 20), "", "", 50, now(), c.name))
        return c.redirect(f"/guides/{slug}/edit")
    rows = c.db.w("SELECT * FROM guides WHERE published=1 OR ? ORDER BY sort, title", (int(c.level >= LEAD),))
    have = {g["instance_id"] for g in rows if g["instance_id"]}
    raided = {i["id"]: i for i in c.guild.progress}
    todo = [i for i in catalog.instances().values() if i.get("kind") == "raid" and i["id"] not in have and i.get("bosses")]
    todo.sort(key=lambda i: (i["id"] not in raided, i["name"]))
    return c.render("guides.html", title="Guides", rows=rows, todo=todo[:12] if c.level >= LEAD else [], raided=raided)


@page("/guides/preview", level=LEAD, methods=("POST",))
def guide_preview(c: Ctx):
    return c.json({"html": md.render(str(c.form.get("body") or "")[:60000])})


@page("/guides/{slug}", level=GUEST)
def guide(c: Ctx):
    g = c.db.w1("SELECT * FROM guides WHERE slug=?", (c.request.path_params["slug"],))
    if not g or (not g["published"] and c.level < LEAD):
        return c.not_found("guide")
    inst = catalog.instances().get(g["instance_id"] or 0)
    drops = c.guild.drops_of(g["instance_id"]) if g["instance_id"] else {}
    prog = next((i for i in c.guild.progress if i["id"] == g["instance_id"]), None) if g["instance_id"] else None
    return c.render("guide.html", title=g["title"], g=g, videos=loads(g["videos"], []), links=loads(g["links"], []), inst=inst,
                    drops=drops, prog=prog, others=c.db.w("SELECT slug, title FROM guides WHERE published=1 AND kind=? AND slug!=? ORDER BY sort, title", (g["kind"], g["slug"])))


@page("/guides/{slug}/edit", level=LEAD, methods=("GET", "POST"))
def guide_edit(c: Ctx):
    g = c.db.w1("SELECT * FROM guides WHERE slug=?", (c.request.path_params["slug"],))
    if not g:
        return c.not_found("guide")
    if c.request.method == "POST":
        if c.f("delete") and c.level >= OFFICER:
            c.db.x("DELETE FROM guides WHERE id=?", (g["id"],))
            c.db.audit(c.user, "guide deleted", g["title"])
            return c.redirect("/guides", "The guide is removed.")
        body = str(c.form.get("body") or "")[:60000]
        if body != g["body"]:
            c.db.x("INSERT INTO guide_history(guide_id, at, by, body) VALUES(?,?,?,?)", (g["id"], now(), g["updated_by"], g["body"]))
            c.db.x("DELETE FROM guide_history WHERE guide_id=? AND id NOT IN (SELECT id FROM guide_history WHERE guide_id=? ORDER BY id DESC LIMIT 20)", (g["id"], g["id"]))
        c.db.x("UPDATE guides SET title=?, summary=?, kind=?, body=?, videos=?, links=?, published=?, updated=?, updated_by=? WHERE id=?",
               (c.f("title", limit=80) or g["title"], c.f("summary", limit=200), c.f("kind", g["kind"], 20), body,
                json.dumps(_videos(c.f("videos", limit=3000))), json.dumps(_links(c.f("links", limit=6000))),
                int(bool(c.f("published"))), now(), c.name, g["id"]))
        return c.redirect(f"/guides/{g['slug']}", "Saved.")
    vids = "\n".join(f"{v['title']} | https://youtu.be/{v['id']}" if v.get("title") else f"https://youtu.be/{v['id']}" for v in loads(g["videos"], []))
    lnks = "\n".join(f"{x['title']} | {x['url']}" for x in loads(g["links"], []))
    return c.render("guide_edit.html", title="Edit: " + g["title"], g=g, vids=vids, lnks=lnks,
                    history=c.db.w("SELECT at, by FROM guide_history WHERE guide_id=? ORDER BY id DESC LIMIT 8", (g["id"],)))


# ---------------------------------------------------------------------- gallery

def _save_picture(c: Ctx, upload) -> tuple[str, int, int, int] | str:
    """Checks and re-saves an uploaded picture (drops what the file carries besides the picture). An error text on failure."""
    from PIL import Image, ImageOps
    raw = upload.file.read(MAX_UPLOAD + 1)
    if len(raw) > MAX_UPLOAD:
        return f"{upload.filename}: larger than 15 MB."
    try:
        img = Image.open(io.BytesIO(raw))
        img.verify()
        img = Image.open(io.BytesIO(raw))
        if img.format not in ("JPEG", "PNG", "WEBP"):
            return f"{upload.filename}: only JPEG, PNG and WebP pictures."
        if img.size[0] * img.size[1] > 50_000_000:
            return f"{upload.filename}: too many pixels (50 megapixels at most)."
        img = ImageOps.exif_transpose(img).convert("RGB")
    except Exception:
        return f"{upload.filename}: this is not a picture the site can read."
    img.thumbnail((2560, 2560))
    name = secrets.token_urlsafe(12) + ".jpg"
    base = Path(c.cfg.files_dir)
    img.save(base / "gallery" / name, "JPEG", quality=86, optimize=True)
    w, h = img.size
    img.thumbnail((560, 560))
    img.save(base / "thumb" / name, "JPEG", quality=80)
    return name, w, h, (base / "gallery" / name).stat().st_size


@page("/gallery", level=VERIFIED, methods=("GET", "POST"))
def gallery(c: Ctx):
    used = c.db.w1("SELECT COALESCE(SUM(size), 0) n FROM media WHERE removed=0")["n"]
    cap = c.cfg.gallery_cap_mb * 1024 * 1024
    if c.request.method == "POST":
        act = c.f("act")
        if act == "like":
            mid = c.fi("id")
            if c.db.w1("SELECT 1 FROM media_likes WHERE media_id=? AND user_id=?", (mid, c.user["id"])):
                c.db.x("DELETE FROM media_likes WHERE media_id=? AND user_id=?", (mid, c.user["id"]))
            elif c.db.w1("SELECT 1 FROM media WHERE id=? AND removed=0", (mid,)):
                c.db.x("INSERT INTO media_likes VALUES(?,?)", (mid, c.user["id"]))
            n = c.db.w1("SELECT COUNT(*) n FROM media_likes WHERE media_id=?", (mid,))["n"]
            return c.json({"likes": n}) if c.request.headers.get("x-csrf") else c.redirect(f"/gallery#m{mid}")
        if act == "remove":
            row = c.db.w1("SELECT * FROM media WHERE id=?", (c.fi("id"),))
            if row and (row["user_id"] == c.user["id"] or c.level >= OFFICER):
                c.db.x("UPDATE media SET removed=1, removed_by=?, size=0 WHERE id=?", (c.name, row["id"]))
                for sub in ("gallery", "thumb"):
                    if row["file"]:
                        Path(c.cfg.files_dir, sub, row["file"]).unlink(missing_ok=True)
                c.db.audit(c.user, "picture removed", f"{row['id']} by {row['name']}")
            return c.redirect("/gallery", "Removed.")
        if not c.on("gallery_upload"):
            return c.redirect("/gallery", "Uploads are switched off at the moment.", "warn")
        title, album = c.f("title", limit=100), c.f("album", limit=40)
        if act == "video":
            hit = YT.search(c.f("url", limit=300))
            if not hit:
                return c.redirect("/gallery", "Paste a YouTube address. Other video hosts can be linked in guides.", "warn")
            c.db.x("INSERT INTO media(user_id, name, kind, url, title, created, album) VALUES(?,?,?,?,?,?,?)",
                   (c.user["id"], c.name, "video", hit[1], title, now(), album))
            return c.redirect("/gallery", "The video is in the gallery.")
        files = [f for f in c.files.get("pictures", []) if getattr(f, "filename", "")][:10]
        if not files:
            return c.redirect("/gallery", "Choose at least one picture.", "warn")
        done, errors = 0, []
        for f in files:
            if used >= cap:
                errors.append("The gallery is full: an officer has to make room first.")
                break
            res = _save_picture(c, f)
            if isinstance(res, str):
                errors.append(res)
                continue
            name, w, h, size = res
            used += size
            c.db.x("INSERT INTO media(user_id, name, kind, file, thumb, title, w, h, size, created, album) VALUES(?,?,?,?,?,?,?,?,?,?,?)",
                   (c.user["id"], c.name, "image", name, name, title, w, h, size, now(), album))
            done += 1
        msg = f"{done} picture{'s' if done != 1 else ''} added." + (" " + " ".join(errors) if errors else "")
        return c.redirect("/gallery", msg, "warn" if errors else "ok")
    album = c.q("album")
    rows = c.db.w("SELECT m.*, (SELECT COUNT(*) FROM media_likes l WHERE l.media_id=m.id) likes,"
                  " EXISTS(SELECT 1 FROM media_likes l WHERE l.media_id=m.id AND l.user_id=?) liked FROM media m"
                  " WHERE removed=0 AND (?='' OR album=?) ORDER BY created DESC LIMIT 200", (c.user["id"], album, album))
    albums = [r["album"] for r in c.db.w("SELECT album, COUNT(*) n FROM media WHERE removed=0 AND album!='' AND album IS NOT NULL GROUP BY album ORDER BY MAX(created) DESC")]
    return c.render("gallery.html", title="Gallery", rows=rows, albums=albums, album=album, used=used, cap=cap)


# ---------------------------------------------------------------------- hall of fame, polls

@page("/hall", level=VERIFIED)
def hall(c: Ctx):
    g = c.guild
    firsts = []
    for inst in g.progress:
        for b in inst["bosses"]:
            if b["first"]:
                firsts.append({"t": b["first"], "boss": b["name"], "raid": inst["name"], "kills": b["kills"]})
    awards = c.db.w("SELECT * FROM awards ORDER BY at DESC LIMIT 12")
    return c.render("hall.html", title="Hall of fame", records=badges.records(g, c.db), firsts=sorted(firsts, key=lambda f: -f["t"])[:18],
                    awards=awards, year=dt.datetime.now(c.cfg.tz).year)


@page("/polls", level=VERIFIED, methods=("GET", "POST"), switch="polls")
def polls(c: Ctx):
    if c.request.method == "POST":
        act, pid = c.f("act"), c.fi("id")
        p = c.db.w1("SELECT * FROM polls WHERE id=?", (pid,)) if pid else None
        if act == "vote" and p and not p["closed"] and (not p["closes"] or p["closes"] > now()):
            n = len(loads(p["options"], []))
            picks = sorted({int(x) for x in many(c.form.get("choice")) if x.isdigit() and int(x) < n})
            if not p["multi"]:
                picks = picks[:1]
            c.db.x("DELETE FROM poll_votes WHERE poll_id=? AND user_id=?", (pid, c.user["id"]))
            for ch in picks:
                c.db.x("INSERT INTO poll_votes VALUES(?,?,?,?)", (pid, c.user["id"], ch, now()))
            return c.redirect(f"/polls#p{pid}", "Your vote counts." if picks else "Your vote is taken back.")
        if c.level < OFFICER:
            return c.deny(OFFICER)
        if act == "new":
            opts = [o.strip()[:80] for o in c.f("options", limit=2000).splitlines() if o.strip()][:10]
            if len(c.f("title")) < 3 or len(opts) < 2:
                return c.redirect("/polls", "A poll needs a question and at least two answers (one per line).", "warn")
            days = c.fi("days", 7, 0, 60)
            c.db.x("INSERT INTO polls(title, text, options, multi, closes, by, name, created) VALUES(?,?,?,?,?,?,?,?)",
                   (c.f("title", limit=120), c.f("text", limit=800), json.dumps(opts), int(bool(c.f("multi"))),
                    now() + days * 86400 if days else None, c.user["id"], c.name, now()))
            return c.redirect("/polls", "The poll is open.")
        if act == "close" and p:
            c.db.x("UPDATE polls SET closed=1 WHERE id=?", (pid,))
        elif act == "delete" and p:
            c.db.x("DELETE FROM polls WHERE id=?", (pid,))
            c.db.x("DELETE FROM poll_votes WHERE poll_id=?", (pid,))
        return c.redirect("/polls")
    out = []
    for p in c.db.w("SELECT * FROM polls ORDER BY closed, created DESC LIMIT 30"):
        votes = c.db.w("SELECT choice, COUNT(*) n FROM poll_votes WHERE poll_id=? GROUP BY choice", (p["id"],))
        count = {v["choice"]: v["n"] for v in votes}
        voters = c.db.w1("SELECT COUNT(DISTINCT user_id) n FROM poll_votes WHERE poll_id=?", (p["id"],))["n"]
        mine = {v["choice"] for v in c.db.w("SELECT choice FROM poll_votes WHERE poll_id=? AND user_id=?", (p["id"], c.user["id"]))}
        opts = loads(p["options"], [])
        over = bool(p["closed"] or (p["closes"] and p["closes"] <= now()))
        out.append({**dict(p), "opts": [{"i": i, "text": o, "n": count.get(i, 0), "mine": i in mine} for i, o in enumerate(opts)],
                    "voters": voters, "voted": bool(mine), "over": over, "top": max(count.values(), default=0)})
    return c.render("polls.html", title="Polls", polls=out, game=gamelists.polls(c.guild, my_keys(c)))


# ---------------------------------------------------------------------- the yearly review

@page("/review", level=VERIFIED)
def review_now(c: Ctx):
    return c.redirect(f"/review/{dt.datetime.now(c.cfg.tz).year}")


@page("/review/{year:int}", level=VERIFIED)
def review(c: Ctx):
    g, year, tz = c.guild, c.request.path_params["year"], c.cfg.tz
    if not 2020 <= year <= dt.datetime.now(tz).year:
        return c.not_found("year")
    t0, t1 = int(dt.datetime(year, 1, 1, tzinfo=tz).timestamp()), int(dt.datetime(year + 1, 1, 1, tzinfo=tz).timestamp())
    raids = [r for r in g.raids(limit=2000, since=t0) if r["start_ts"] < t1 and r["guild_raid"]]
    mine = my_keys(c)
    seen: set = set()
    firsts = []
    for r in sorted(g.raids(limit=2000), key=lambda r: r["start_ts"]):
        for b in r["bosses"]:
            k = (r["instance_id"], b.get("name"))
            if b.get("ok") and k not in seen:
                seen.add(k)
                if t0 <= r["start_ts"] < t1:
                    firsts.append({"boss": b["name"], "raid": r["name"], "t": b.get("t") or r["start_ts"],
                                   "me": any(mkey(p) in mine for p in r["players"])})
    my_raids = [r for r in raids if any(mkey(p) in mine for p in r["players"])]
    by_raid: dict[str, int] = {}
    for r in my_raids:
        by_raid[r["name"]] = by_raid.get(r["name"], 0) + 1
    loot_all = [x for x in g.loot(limit=5000, since=t0, min_quality=4) if x["ts_utc"] < t1]
    my_loot = [x for x in loot_all if x["member"] in mine]
    att: dict[str, int] = {}
    for r in raids:
        for who in {g.owner(mkey(p)) for p in r["players"]}:
            att[who] = att.get(who, 0) + 1
    rank = sorted(att.values(), reverse=True)
    pts = [p for p in g.points_log(c.member, 5000) if t0 <= p["ts_utc"] < t1] if c.member else []
    guild_stats = {
        "nights": len(raids), "kills": sum(r["kills"] for r in raids), "hours": round(sum((r["end_ts"] or r["start_ts"]) - r["start_ts"] for r in raids) / 3600),
        "epics": len(loot_all), "joined": sum(1 for m in g.members if m["first_seen"] and t0 <= m["first_seen"] < t1),
        "pictures": c.db.w1("SELECT COUNT(*) n FROM media WHERE removed=0 AND created>=? AND created<?", (t0, t1))["n"],
        "top": [(g.name(k), (g.index.get(k) or {}).get("cls", ""), v) for k, v in sorted(att.items(), key=lambda kv: -kv[1])[:5] if k in g.index]}
    me = {"nights": len(my_raids), "kills": sum(r["kills"] for r in my_raids), "share": round(100 * len(my_raids) / len(raids)) if raids else 0,
          "place": rank.index(len(my_raids)) + 1 if my_raids else None, "of": len(rank),
          "favourite": max(by_raid.items(), key=lambda kv: kv[1]) if by_raid else None, "loot": my_loot[:8], "loot_n": len(my_loot),
          "earned": sum(p["delta"] for p in pts if p["delta"] > 0), "spent": -sum(p["delta"] for p in pts if p["delta"] < 0),
          "firsts": [f for f in firsts if f["me"]],
          "orders": c.db.w1("SELECT COUNT(*) n FROM orders WHERE crafter_id=? AND state='done' AND updated>=? AND updated<?", (c.user["id"], t0, t1))["n"]}
    return c.render("review.html", title=f"{year} in review", year=year, guild_stats=guild_stats, me=me, firsts=firsts,
                    years=[y for y in range(year - 1, year + 2) if 2020 <= y <= dt.datetime.now(tz).year])


# ---------------------------------------------------------------------- Discord

@page("/discord", level=VERIFIED, methods=("GET", "POST"))
def discord(c: Ctx):
    if c.request.method == "POST":
        ch = c.db.w1("SELECT * FROM discord_channels WHERE id=? AND writable=1 AND min_level<=?", (c.fi("channel"), c.level))
        text = c.f("text", limit=1500)
        if not (c.on("discord_mirror") and c.on("discord_write") and ch and text):
            return c.redirect("/discord", "Writing from the website is not switched on.", "warn")
        c.db.x("INSERT INTO outbox(at, kind, key, payload) VALUES(?,?,?,?)",
               (now(), "discord_post", str(ch["id"]), json.dumps({"user_id": c.user["id"], "name": c.name, "text": text})))
        return c.redirect(f"/discord?channel={ch['id']}", "Sent: it appears as soon as the bot has posted it.")
    live = c.on("discord_mirror")
    channels = c.db.w("SELECT * FROM discord_channels WHERE min_level<=? ORDER BY sort, name", (c.level,)) if live else []
    cur = next((ch for ch in channels if ch["id"] == c.qi("channel")), channels[0] if channels else None)
    msgs = c.db.w("SELECT * FROM discord_messages WHERE channel_id=? ORDER BY at DESC LIMIT 60", (cur["id"],))[::-1] if cur else []
    presence = c.db.w("SELECT * FROM discord_presence WHERE at>? ORDER BY status!='online', name COLLATE NOCASE LIMIT 200", (now() - 900,)) if live else []
    return c.render("discord.html", title="Discord", live=live, channels=channels, cur=cur, msgs=msgs, presence=presence,
                    linked=len({link["discord_user_id"] for link in c.guild.links}))
