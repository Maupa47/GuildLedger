"""Published raids in Discord (admin, 2026-12-15): one message per published week, kept up to date, and a short
message about what changed when the officers publish the week again. From the plans the collectors upload
(`raid_plans`, shared/schema.md 8 "Plan format").

Who sits where is left out unless the admin switches it on (`names`, /setup raids rosters:True): in the hub a
published raid's roster shows only to those seated in it (admin, 2026-12-09).

Pure logic, no Discord: `Board.plan` says which messages to write, `Board.done` remembers them. The Discord side is
raidpost_ui.py. The dates are worked out as the hub does (addon/AmazingHub/Features/Raids/OrgPlan.lua `Plan.When`,
Org.lua `Org.WeekFirstDay`): bot/tests/test_raidpost.py runs both on the same cases.
"""

from __future__ import annotations

import datetime as dt
import json
import re
import time
from typing import Any

from .bank import Board as BankBoard
from .bank import Write, _split
from .common import esc

WEEK_ORIGIN = 1135742400      # 2005-12-28 04:00 UTC, the EU reset (Org.WEEK_ORIGIN)
DAY_START = 10                # a raid's day runs from 10:00 to 09:59 (Org.DAY_START)
DEFAULT_START = "20:00"       # the hub's own default (Org.DEFAULTS slotHour, slotMinute)
RAIDS = {10: "Barrow Deeps", 20: "Hyjal Summit", 40: "Onyxia's Lair"}   # Org.RAIDS
ROLES = (("T", "Tanks"), ("H", "Healers"), ("D", "Damage"))
AFTER = 6 * 3600              # a week is written until this long after its last raid started

_DDL = """
CREATE TABLE IF NOT EXISTS raid_posts(
  guild TEXT NOT NULL, week INTEGER NOT NULL, channel_id INTEGER NOT NULL, message_ids TEXT NOT NULL DEFAULT '[]',
  hash TEXT, rev INTEGER, at INTEGER, plan TEXT, updated_at INTEGER, PRIMARY KEY(guild, week, channel_id));
"""


def parse_start(text: str | None) -> tuple[int, int] | None:
    """"20:00", "20.30" or "20" -> (hour, minute); None when it is no time."""
    m = re.fullmatch(r"\s*(\d{1,2})(?:[:.](\d{2}))?\s*", text or "")
    if not m:
        return None
    h, mi = int(m[1]), int(m[2] or 0)
    return (h, mi) if h < 24 and mi < 60 else None


def when(week: int, night: int, st: Any, usual: tuple[int, int], tz: dt.tzinfo | None) -> int:
    """The raid's start (UTC seconds): `st` = its own start hour, else the guild's usual one.
    `tz` = the server's clock (config.toml `timezone`; None = this machine's own)."""
    hour = st if isinstance(st, int) and not isinstance(st, bool) and 0 <= st <= 23 else usual[0]
    reset = dt.datetime.fromtimestamp(WEEK_ORIGIN + week * 604800 + 43200, tz)
    day = reset.date() + dt.timedelta(days=night - 1)
    if hour < DAY_START <= usual[0]:
        day += dt.timedelta(days=1)
    return int(dt.datetime(day.year, day.month, day.day, hour, usual[1], tzinfo=tz).timestamp())


def short(key: Any) -> str:
    return str(key or "?").split("-", 1)[0]


def root_of(raid: dict) -> str:
    """The raid a second night belongs to (its own id for any other raid)."""
    return (raid.get("of") or str(raid["id"]).removesuffix("-2")) if raid.get("second") else raid["id"]


def numbers(raids: list[dict], usual: tuple[int, int]) -> dict[str, int]:
    """{raid id: the number shown} as the hub counts (OrgPlan.lua, Plan.Numbers; admin, 2026-12-28): one count for the
    whole week by start, the bigger raid first at the same time; a second night shares its first night's number."""
    def key(r):
        st = r.get("st")
        hour = st if isinstance(st, int) and not isinstance(st, bool) and 0 <= st <= 23 else usual[0]
        return (r["night"] * 24 + hour + (24 if hour < DAY_START <= usual[0] else 0),
                -int(r.get("size") or 0), int(r.get("gid") or 0), str(r["id"]))
    first: dict[str, int] = {}
    for r in sorted(raids, key=key):
        first.setdefault(root_of(r), len(first) + 1)
    return {r["id"]: first[root_of(r)] for r in raids}


def title(raid: dict, nos: dict[str, int]) -> str:
    size = raid.get("size")
    return (f"{RAIDS.get(size, size)} ({size}), raid {nos.get(raid['id'], 1)}"
            + (", second night" if raid.get("second") else ""))


def _list(v: Any) -> list:
    return v if isinstance(v, list) else list(v.values()) if isinstance(v, dict) else []


def raids_of(plan: dict) -> list[dict]:
    return [r for r in _list(plan.get("raids")) if isinstance(r, dict) and r.get("id") and isinstance(r.get("night"), int)]


def keys_of(raid: dict) -> set[str]:
    return {s["k"] for s in _list(raid.get("seats")) if isinstance(s, dict) and s.get("k")}


class Board:
    def __init__(self, archive, tz: dt.tzinfo | None, now=time.time):
        self.db, self.tz, self.now = archive.db, tz, now
        self.db.executescript(_DDL)

    # ------------------------------------------------------------------ what a week's message says

    def week_text(self, row: Any, usual: tuple[int, int], names: bool = False) -> list[str]:
        plan, answers = json.loads(row["plan"]), json.loads(row["answers"] or "{}")
        raids = sorted(raids_of(plan), key=lambda r: (when(row["week"], r["night"], r.get("st"), usual, self.tz),
                                                      -int(r.get("size") or 0), int(r.get("gid") or 0)))
        first = dt.datetime.fromtimestamp(WEEK_ORIGIN + row["week"] * 604800 + 43200, self.tz)
        head = f"**Raids, week of {first:%d.%m.%Y}**"
        if row["at"]:
            head += f"\nPublished <t:{int(row['at'])}:R>" + (f" by {esc(short(row['by']))}" if row["by"] else "")
        lines: list[str] = []
        nos = numbers(raids, usual)
        for r in raids:
            said = answers.get(r["id"]) if isinstance(answers, dict) else None
            said = said if isinstance(said, dict) else {}
            # an answer "no" gives the seat up (OrgNight.lua, Night.Holders)
            seats = [s for s in _list(r.get("seats")) if isinstance(s, dict) and s.get("k")
                     and not (isinstance(said.get(s["k"]), dict) and said[s["k"]].get("a") == "no")]
            t = when(row["week"], r["night"], r.get("st"), usual, self.tz)
            lines.append(f"\n**{esc(title(r, nos))}**: <t:{t}:F>")
            lines.append(f"Lead: {esc(short(r['lead'])) if r.get('lead') else 'none'}")
            for role, name in ROLES if names else ():
                who = sorted(short(s["k"]) for s in seats if s.get("r") == role)
                if who:
                    lines.append(f"{name} ({len(who)}): " + ", ".join(esc(w) for w in who))
            free = int(r.get("size") or 0) - len(seats)
            lines.append(f"{len(seats)} seated" + (f", {free} seat{'s' if free > 1 else ''} open" if free > 0 else ""))
        lines.append("\nYour seat and \"I'll be there / Can't make it\": in game, Amazing Hub > Raids > This week."
                     if raids else "No raids this week.")
        return _split(head, lines)

    def changes(self, week: int, old: dict, new: dict, usual: tuple[int, int],
                names: bool = False) -> list[str]:
        """What a republished week changed, for raids that have not started."""
        def start(r):
            return when(week, r["night"], r.get("st"), usual, self.tz)

        def coming(plan):
            return {r["id"]: r for r in raids_of(plan) if start(r) > self.now()}
        # a raid counts when either version of it lies ahead and none has begun
        begun = {r["id"] for p in (old, new) for r in raids_of(p) if start(r) <= self.now()}
        a = {i: r for i, r in coming(old).items() if i not in begun}
        b = {i: r for i, r in coming(new).items() if i not in begun}
        na, nb = numbers(raids_of(old), usual), numbers(raids_of(new), usual)
        out = [f"New raid: {esc(title(b[i], nb))}, <t:{start(b[i])}:f>" for i in b if i not in a]
        out += [f"Cancelled: {esc(title(a[i], na))}, <t:{start(a[i])}:f>" for i in a if i not in b]
        out += [f"{esc(title(b[i], nb))}: now <t:{start(b[i])}:f> (was <t:{start(a[i])}:f>)"
                for i in b if i in a and start(a[i]) != start(b[i])]
        if not names:
            return out

        def seats(raids):
            by: dict[str, set[str]] = {}
            for i, r in raids.items():
                for k in keys_of(r):
                    by.setdefault(k, set()).add(i)
            return by
        was, now = seats(a), seats(b)

        def named(ids, raids, nos):
            return " and ".join(f"{esc(title(raids[i], nos))} (<t:{start(raids[i])}:D>)" for i in sorted(ids))
        for k in sorted(set(was) | set(now)):
            gone, come = was.get(k, set()) - now.get(k, set()), now.get(k, set()) - was.get(k, set())
            if gone and come:
                out.append(f"{esc(short(k))}: {named(come, b, nb)} instead of {named(gone, a, na)}")
            elif come - (set(b) - set(a)):
                out.append(f"{esc(short(k))}: added to {named(come, b, nb)}")
            elif gone - (set(a) - set(b)):
                out.append(f"{esc(short(k))}: no longer in {named(gone, a, na)}")
        return out

    # ------------------------------------------------------------------ what to write

    def _rows(self, usual: tuple[int, int]) -> list[Any]:
        g = self.db.execute("SELECT guild FROM raid_plans GROUP BY guild ORDER BY MAX(at) DESC LIMIT 1").fetchone()
        if g is None:
            return []
        out = []
        for row in self.db.execute("SELECT * FROM raid_plans WHERE guild=? ORDER BY week", (g[0],)):
            last = when(row["week"], 7, None, usual, self.tz)
            if last + AFTER > self.now():
                out.append(row)
        return out

    def plan(self, channel_id: int, usual: tuple[int, int], names: bool = False) -> list[tuple[Any, Write, list[str]]]:
        """[(plan row, the write for its message, the messages about changes)] for this week and the ones after."""
        out = []
        for row in self._rows(usual):
            had = self.db.execute("SELECT * FROM raid_posts WHERE guild=? AND week=? AND channel_id=?",
                                  (row["guild"], row["week"], channel_id)).fetchone()
            plan = json.loads(row["plan"])
            if had is None and not raids_of(plan):
                continue   # nothing was ever posted about it
            msgs = self.week_text(row, usual, names)
            h = BankBoard.digest(msgs)
            if had is None:
                out.append((row, Write("create", str(row["week"]), msgs, [], h), []))
                continue
            if had["hash"] == h:
                continue
            news: list[str] = []
            if (had["rev"], had["at"]) != (row["rev"], row["at"]):
                lines = self.changes(row["week"], json.loads(had["plan"] or "{}"), plan, usual, names)
                if lines:
                    news = _split("**The raid week changed**", lines)
            out.append((row, Write("edit", str(row["week"]), msgs, json.loads(had["message_ids"]), h), news))
        return out

    def done(self, channel_id: int, row: Any, w: Write, ids: list[int]) -> None:
        with self.db:
            self.db.execute("INSERT OR REPLACE INTO raid_posts VALUES(?,?,?,?,?,?,?,?,?)",
                            (row["guild"], row["week"], channel_id, json.dumps(ids), w.hash, row["rev"], row["at"],
                             row["plan"], int(self.now())))
