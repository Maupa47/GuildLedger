"""The published raid weeks as the raid channels and raid messages need them (admin, 2026-12-28): every raid night with
its number, times, seats, answers and whose Discord account each seat is.

Two sources, as on the website (web/amazing_web/archive.py `Guild.plan`): the plans the collectors upload (`raid_plans`)
and the website's own `web.db` (`plans`, `answers`); the newer plan and the newer answer count. An answer given in
Discord is written into the website's `answers` table, so it takes the website's way into the game (shared/schema.md 10).
Without a `web.db` beside the archive the game's plans still work, and nobody can answer in Discord.

Pure logic, no Discord.
"""

from __future__ import annotations

import datetime as dt
import json
import sqlite3
import time
from collections.abc import Iterator
from contextlib import closing
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from .common import esc
from .raidpost import RAIDS, WEEK_ORIGIN, _list, raids_of, short, when

WEEK = 604800
AHEAD = 8                     # weeks the website's builder reaches
LENGTH = 3 * 3600             # a raid's planned length (DECISIONS 2026-12-09); `xt` = hours it could run longer
SWITCH = "sw_plan_to_game"    # the website's switch that lets answers into the game


def mkey(key: Any) -> str:
    """"Name-Realm" or a name -> the name before the hyphen, in lower case (as on the website)."""
    return str(key or "").split("-", 1)[0].strip().lower()


def loads(text: Any) -> dict:
    try:
        v = json.loads(text) if text else {}
    except (ValueError, TypeError):
        return {}
    return v if isinstance(v, dict) else {}


def root_of(raid: dict) -> str:
    """The raid a second night belongs to (its first night's id), else the raid's own id."""
    return raid["of"] if raid.get("second") and isinstance(raid.get("of"), str) else raid["id"]


def numbers(week: int, plan: dict, usual: tuple[int, int], tz: dt.tzinfo | None) -> dict[str, int]:
    """raid id -> its number: one count for the whole week, by date (admin, 2026-12-28). A second night keeps its
    first night's number."""
    first: dict[str, tuple] = {}
    raids = raids_of(plan)
    for r in raids:
        k = (when(week, r["night"], r.get("st"), usual, tz), -int(r.get("size") or 0), int(r.get("gid") or 0))
        root = root_of(r)
        first[root] = min(first.get(root, k), k)
    order = {root: n for n, root in enumerate(sorted(first, key=first.__getitem__), 1)}
    return {r["id"]: order[root_of(r)] for r in raids}


@dataclass
class Night:
    """One raid on one evening."""
    week: int
    id: str
    root: str
    number: int
    size: int
    start: int
    end: int
    second: bool
    lead: str | None
    seats: dict[str, str]                                   # "Name-Realm" -> "T", "H", "D"
    answers: dict[str, str] = field(default_factory=dict)   # "Name-Realm" -> "yes", "no"

    @property
    def name(self) -> str:
        return RAIDS.get(self.size, "Raid")

    @property
    def title(self) -> str:
        return f"Raid {self.number}, {self.name} ({self.size})" + (", second night" if self.second else "")

    def coming(self) -> list[str]:
        """Who holds a seat: an answer "no" gives it up (OrgNight.lua, Night.Holders)."""
        return [k for k in self.seats if self.answers.get(k) != "no"]


class Weeks:
    def __init__(self, archive, tz: dt.tzinfo | None, web_path: Path | None = None, now=time.time):
        self.db, self.tz, self.now = archive.db, tz, now
        self.web_path = Path(web_path) if web_path else None

    # ------------------------------------------------------------------ the website's database

    def _web(self, write: bool = False) -> sqlite3.Connection | None:
        """The website's data; None without a website. A `web.db` that is there but cannot be read raises: a round is
        better skipped than run on half of the plans."""
        if self.web_path is None or not self.web_path.is_file():
            return None
        con = sqlite3.connect(f"{self.web_path.resolve().as_uri()}?mode={'rw' if write else 'ro'}", uri=True, timeout=5)
        con.row_factory = sqlite3.Row
        return con

    def can_answer(self) -> bool:
        return self.web_path is not None and self.web_path.is_file()

    def answers_reach_game(self) -> bool:
        web = self._web()
        if web is None:
            return False
        with closing(web):
            r = web.execute("SELECT value FROM settings WHERE key=?", (SWITCH,)).fetchone()
        return bool(r and r[0] == "1")

    def no_messages(self) -> set[int]:
        """Who switched Discord messages off in the website's settings (`users.notify`, "dm": false)."""
        web = self._web()
        if web is None:
            return set()
        with closing(web):
            return {r["id"] for r in web.execute("SELECT id, notify FROM users") if loads(r["notify"]).get("dm") is False}

    # ------------------------------------------------------------------ the plans

    def guild(self) -> str | None:
        r = (self.db.execute("SELECT guild FROM raid_plans GROUP BY guild ORDER BY MAX(at) DESC LIMIT 1").fetchone()
             or self.db.execute("SELECT guild FROM members WHERE in_guild=1 GROUP BY guild ORDER BY COUNT(*) DESC LIMIT 1").fetchone())
        return r[0] if r else None

    def this_week(self) -> int:
        return int((self.now() - WEEK_ORIGIN) // WEEK)

    def plans(self) -> Iterator[tuple[int, dict, dict]]:
        """(week, plan, {raid id: {"Name-Realm": {"a", "t"}}}) of last week and every later one that is published."""
        guild = self.guild()
        if guild is None:
            return
        first = self.this_week() - 1
        weeks, web = range(first, first + AHEAD + 2), self._web()
        game = {r["week"]: r for r in self.db.execute(
            "SELECT * FROM raid_plans WHERE guild=? AND week BETWEEN ? AND ?", (guild, weeks[0], weeks[-1]))}
        site: dict[int, Any] = {}
        said: dict[tuple[int, str, str], Any] = {}
        if web is not None:
            with closing(web):
                span = (weeks[0], weeks[-1])
                site = {r["week"]: r for r in web.execute(
                    "SELECT * FROM plans WHERE state='published' AND week BETWEEN ? AND ?", span)}
                said = {(r["week"], r["raid"], r["member"]): r for r in web.execute(
                    "SELECT * FROM answers WHERE week BETWEEN ? AND ?", span)}
        for week in weeks:
            g, w = game.get(week), site.get(week)
            if g is None and w is None:
                continue
            plan = loads(w["plan"] if w is not None and (g is None or w["at"] >= (g["at"] or 0)) else g["plan"])
            held = loads(g["answers"]) if g is not None else {}
            answers: dict[str, dict] = {}
            for r in raids_of(plan):
                mine = held.get(r["id"]) if isinstance(held.get(r["id"]), dict) else {}
                out = answers[r["id"]] = {k: v for k, v in mine.items() if isinstance(v, dict)}
                for s in _list(r.get("seats")):
                    a = said.get((week, r["id"], mkey(s.get("k")))) if isinstance(s, dict) else None
                    if a is not None and (out.get(s["k"], {}).get("t") or 0) <= a["at"]:
                        out[s["k"]] = {"a": a["a"], "t": a["at"]}
            yield week, plan, answers

    def nights(self, usual: tuple[int, int]) -> dict[int, list[Night]]:
        """week -> its raid nights by date. A published week without raids has an empty list."""
        out: dict[int, list[Night]] = {}
        for week, plan, answers in self.plans():
            number = numbers(week, plan, usual, self.tz)
            rows = out[week] = []
            for r in raids_of(plan):
                start = when(week, r["night"], r.get("st"), usual, self.tz)
                extra = r.get("xt") if r.get("xt") in (1, 2, 3) else 0
                rows.append(Night(
                    week, r["id"], root_of(r), number[r["id"]], int(r.get("size") or 0), start, start + LENGTH + extra * 3600,
                    bool(r.get("second")), r.get("lead") or None,
                    {s["k"]: str(s.get("r") or "D") for s in _list(r.get("seats")) if isinstance(s, dict) and s.get("k")},
                    {k: v["a"] for k, v in answers[r["id"]].items() if v.get("a") in ("yes", "no")}))
            rows.sort(key=lambda n: (n.start, n.number))
        return out

    # ------------------------------------------------------------------ whose seat is it

    def accounts(self) -> dict[str, int]:
        """character (mkey) -> Discord account, also for a player's alts when one of their characters is linked."""
        guild = self.guild()
        uid = {mkey(r[0]): r[1] for r in self.db.execute("SELECT name, discord_user_id FROM links WHERE guild=?", (guild,))}
        groups: dict[str, set[str]] = {}
        for alt, main in self.db.execute(
                "SELECT alt, main FROM alt_links WHERE guild=? AND removed=0 AND main IS NOT NULL", (guild,)):
            groups.setdefault(mkey(main), {mkey(main)}).add(mkey(alt))
        for main, chars in groups.items():
            owners = {uid[c] for c in chars if c in uid}
            owner = uid.get(main) or (owners.pop() if len(owners) == 1 else None)
            if owner:
                for c in chars:
                    uid.setdefault(c, owner)
        return uid

    # ------------------------------------------------------------------ answering

    def answer(self, user_id: int, week: int, raid: str, a: str, usual: tuple[int, int]) -> tuple[str, Night | None]:
        """"I'll be there" / "Can't make it" from Discord. Returns (what happened, the night): "ok"; "seat" = no seat there
        (any more); "late" = it has begun; "off" = no website to keep the answer."""
        night = next((n for n in self.nights(usual).get(week, []) if n.id == raid), None)
        if night is None:
            return "seat", None
        who = self.accounts()
        mine = [k for k in night.seats if who.get(mkey(k)) == user_id]
        if not mine:
            return "seat", night
        if night.start <= self.now():
            return "late", night
        held = next((ans.get(raid, {}) for w, _, ans in self.plans() if w == week), {})
        web = self._web(write=True)
        if web is None:
            return "off", night
        with closing(web), web:
            for k in mine:
                if night.answers.get(k) == a:
                    continue
                t = int(self.now())
                before = held.get(k, {}).get("t") or 0
                if t <= before < t + 300:      # the game's clock runs a little ahead: this click is still the newer one
                    t = before + 1
                web.execute("INSERT INTO answers(week, raid, member, a, at) VALUES(?,?,?,?,?) ON CONFLICT(week, raid, member)"
                            " DO UPDATE SET a=excluded.a, at=excluded.at", (week, raid, mkey(k), a, t))
                night.answers[k] = a
        return "ok", night


def names(keys) -> str:
    """The short names, for a message."""
    return ", ".join(esc(short(k)) for k in sorted(keys))
