"""Work the website does by itself every few minutes: reminders for unanswered seats, and tidying up."""

from __future__ import annotations

from .archive import Guild
from .config import Config
from .db import DB, now
from .raidweek import mkey, numbers, parse_start, raids_of, seats_of, title, week_of, when

EVERY = 600                 # seconds between two rounds
REMIND_AHEAD = 24 * 3600    # a seat without an answer is reminded once, a day before the raid


def officer_uids(guild: Guild, cfg: Config) -> set[int]:
    """The Discord ids of the admins and of everybody with a linked officer character."""
    out = set(cfg.admins)
    for link in guild.links:
        m = guild.index.get(mkey(link["name"])) or {}
        if m.get("in_guild") and m.get("rank_index") is not None and m["rank_index"] <= cfg.officer_max_rank:
            out.add(link["discord_user_id"])
    return out


def tell_officers(guild: Guild, db: DB, cfg: Config, title_: str, text: str, url: str, but: int | None = None) -> int:
    n = 0
    for uid in officer_uids(guild, cfg):
        if uid != but:
            db.notify(uid, "approval", title_, text, url)
            n += 1
    return n


def remind(db: DB, cfg: Config, at: int | None = None) -> int:
    """One bell line for every seat of a raid in the next 24 hours that has no answer yet. Returns how many were told."""
    t = at or now()
    guild = Guild(db, cfg)
    usual = parse_start(db.settings().get("text_raid_start") or cfg.raid_start)
    told = 0
    for week in (week_of(t), week_of(t) + 1):
        p = guild.plan(week)
        raids = raids_of((p or {}).get("plan"))
        nos = numbers(raids, usual)
        for r in raids:
            start = when(week, r["night"], r.get("st"), usual, cfg.tz)
            if not t < start <= t + REMIND_AHEAD:
                continue
            said = p["answers"].get(r["id"], {})
            url = f"/raids?week={week}#r-{r['id']}"
            for s in seats_of(r):
                a = said.get(s["k"])
                uid = guild.uid_by_member.get(mkey(s["k"])) or guild.uid_by_member.get(guild.owner(mkey(s["k"])))
                if (isinstance(a, dict) and a.get("a")) or not uid:
                    continue
                if db.w1("SELECT 1 FROM notifications WHERE user_id=? AND kind='answer' AND url=?", (uid, url)):
                    continue
                db.notify(uid, "answer", f"{title(r, nos)}: can you come?", "The raid starts within a day and your raid lead has no answer from you.", url)
                told += 1
    return told


def tidy(db: DB, at: int | None = None) -> None:
    t = at or now()
    db.x("DELETE FROM sessions WHERE expires<?", (t,))
    db.x("DELETE FROM login_links WHERE expires<?", (t - 86400,))
    db.x("DELETE FROM oauth_states WHERE created<?", (t - 900,))
    db.x("DELETE FROM notifications WHERE at<?", (t - 90 * 86400,))


def tick(db: DB, cfg: Config) -> None:
    remind(db, cfg)
    tidy(db)
