"""The linking week (admin, 2026-12-25): members with the old member role keep everything and may look at the whole
website while they link a character; a command ends it. Pure database logic, no Discord (openweek_ui.py has that).

One row per person who holds, or held, the old role without a linked character. The website reads `holds`
(shared/schema.md 6b), so the week ends there the moment the bot says so. Settings (settings.py): `week.role` the old
role, `week.ends` unix time shown to people, `week.state`:
  open       everybody with the role keeps it; whoever links swaps it for the verified role (roles.sync_roles)
  closing    `/setup week end`: the website is closed, the role is being taken, a few people per round
  closed     done; `taken` remembers from whom
  reopening  `/setup week undo`: those people get it back, then `open`
Nothing here ends the week by itself: when the time is over the officers are told, that is all.
"""

from __future__ import annotations

import time
from dataclasses import dataclass
from datetime import datetime

from ..store import Archive

OPEN, CLOSING, CLOSED, REOPENING = "open", "closing", "closed", "reopening"
REMIND_BEFORE = (73 * 3600, 25 * 3600)   # after the first message at the start: three days and one day before the end
QUIET = (22, 9)                          # no private messages from 22:00 to 08:59, the bot's time zone

_DDL = """
CREATE TABLE IF NOT EXISTS open_week(
  user_id INTEGER PRIMARY KEY, holds INTEGER NOT NULL DEFAULT 1, sent INTEGER NOT NULL DEFAULT 0,
  blocked INTEGER NOT NULL DEFAULT 0, stopped INTEGER NOT NULL DEFAULT 0, taken INTEGER NOT NULL DEFAULT 0);
"""


@dataclass
class Counts:
    waiting: int      # hold the old role, no linked character
    linked: int       # people with a linked character in the guild
    reminded: int     # of the waiting: got at least one private message
    blocked: int      # of the waiting: do not take private messages
    stopped: int      # of the waiting: pressed "Stop reminding me"
    taken: int        # lost the old role with /setup week end


def parse_end(text: str, tz) -> int | None:
    """"2027-01-04 20:00" in the bot's time zone -> unix time; None when it is not written like that."""
    try:
        return int(datetime.strptime(" ".join(text.split()), "%Y-%m-%d %H:%M").replace(tzinfo=tz).timestamp())
    except ValueError:
        return None


def stage(ends: int, now: float) -> int:
    """How many reminders a person should have had by now (1 to 3); 0 once the time is over."""
    if now >= ends:
        return 0
    return 1 + sum(1 for before in REMIND_BEFORE if now >= ends - before)


def quiet(now: float, tz) -> bool:
    hour = datetime.fromtimestamp(now, tz).hour
    return hour >= QUIET[0] or hour < QUIET[1]


class OpenWeek:
    def __init__(self, archive: Archive, now=time.time):
        self.now = now
        self.db = archive.db
        self.db.executescript(_DDL)

    def linked(self) -> set[int]:
        """Everyone with a linked character that is in the guild."""
        return {r[0] for r in self.db.execute(
            "SELECT DISTINCT l.discord_user_id FROM links l JOIN members m ON m.guild=l.guild AND m.guid=l.guid"
            " WHERE m.in_guild=1")}

    def update(self, holders: set[int]) -> None:
        """The people who have the old role now. Rows stay when somebody links, so nobody is written to twice."""
        waiting = holders - self.linked()
        with self.db:
            self.db.execute("UPDATE open_week SET holds=0")
            self.db.executemany("INSERT INTO open_week(user_id) VALUES(?) ON CONFLICT(user_id) DO UPDATE SET holds=1",
                                [(u,) for u in sorted(waiting)])

    def fresh(self) -> None:
        """A new week: forget the reminders and who lost the role in an earlier one."""
        with self.db:
            self.db.execute("DELETE FROM open_week")

    def shut(self) -> None:
        """The website closes for everybody at once; the roles follow."""
        with self.db:
            self.db.execute("UPDATE open_week SET holds=0")

    # ------------------------------------------------------------------ reminders

    def due(self, ends: int, limit: int) -> list[int]:
        want = stage(ends, self.now())
        return [r[0] for r in self.db.execute(
            "SELECT user_id FROM open_week WHERE holds=1 AND stopped=0 AND sent<? ORDER BY sent, user_id LIMIT ?",
            (want, limit))]

    def sent(self, user_id: int, ends: int, delivered: bool) -> None:
        with self.db:
            self.db.execute("UPDATE open_week SET sent=?, blocked=? WHERE user_id=?",
                            (stage(ends, self.now()), 0 if delivered else 1, user_id))

    def stop(self, user_id: int) -> None:
        with self.db:
            self.db.execute("INSERT INTO open_week(user_id, holds, stopped) VALUES(?,0,1)"
                            " ON CONFLICT(user_id) DO UPDATE SET stopped=1", (user_id,))

    # ------------------------------------------------------------------ the end and its undo

    def take(self, user_id: int) -> None:
        """Written down before the role goes, so an undo never misses anybody."""
        with self.db:
            self.db.execute("INSERT INTO open_week(user_id, holds, taken) VALUES(?,0,1)"
                            " ON CONFLICT(user_id) DO UPDATE SET holds=0, taken=1", (user_id,))

    def taken(self, limit: int = -1) -> list[int]:
        return [r[0] for r in self.db.execute("SELECT user_id FROM open_week WHERE taken=1 ORDER BY user_id LIMIT ?",
                                              (limit,))]

    def gave_back(self, user_id: int, holds: bool) -> None:
        with self.db:
            self.db.execute("UPDATE open_week SET taken=0, holds=? WHERE user_id=?", (int(holds), user_id))

    def counts(self) -> Counts:
        def n(where: str) -> int:
            return self.db.execute(f"SELECT COUNT(*) FROM open_week WHERE {where}").fetchone()[0]
        return Counts(n("holds=1"), len(self.linked()), n("holds=1 AND sent>0 AND blocked=0"),
                      n("holds=1 AND blocked=1"), n("holds=1 AND stopped=1"), n("taken=1"))
