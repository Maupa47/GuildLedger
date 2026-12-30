"""A text channel, a voice room and a role for each published raid (admin, 2026-12-28): what they are called, what stands in
them, who gets in and when they go. Pure logic and the bot's own tables; the Discord side is raidrooms_ui.py, the plans
come from raidweeks.py, the private messages are raidmessages.py.

A second night with the same group shares the text channel and the voice room of its first night, and the names say both
days (admin, 2026-12-30). The bot remembers every channel and role it made
(`raid_rooms`) and never deletes one it did not make; it also remembers whom it gave the role (`raid_access`), so a role
an officer gave by hand stays.
"""

from __future__ import annotations

import datetime as dt
import json
import re
import time
from dataclasses import dataclass
from typing import Any

from .bank import _split
from .common import esc
from .raidpost import ROLES, short
from .raidweeks import Night, mkey, names

VOICE_BEFORE = 3600           # the voice room opens this long before a raid
VOICE_AFTER = 2 * 3600        # and goes this long after its end
KEEP = 2 * 86400              # the text channel and the role go this long after the last night's end
MARK = {"yes": "✅", "no": "❌"}

_DDL = """
CREATE TABLE IF NOT EXISTS raid_rooms(
  root TEXT PRIMARY KEY, week INTEGER NOT NULL, state TEXT NOT NULL DEFAULT 'open', name TEXT, role_id INTEGER,
  text_id INTEGER, voice_id INTEGER, message_ids TEXT NOT NULL DEFAULT '[]', hash TEXT, snap TEXT NOT NULL DEFAULT '{}',
  gone INTEGER, until INTEGER NOT NULL, created INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS raid_access(root TEXT NOT NULL, user_id INTEGER NOT NULL, PRIMARY KEY(root, user_id));
CREATE TABLE IF NOT EXISTS raid_told(key TEXT PRIMARY KEY, value TEXT NOT NULL, at INTEGER NOT NULL);
"""


@dataclass
class Room:
    """What a raid's room should be, from the published plan."""
    root: str
    nights: list[Night]
    tz: dt.tzinfo | None

    @property
    def first(self) -> Night:
        return self.nights[0]

    def _days(self, form) -> list[str]:
        return list(dict.fromkeys(form(dt.datetime.fromtimestamp(n.start, self.tz)) for n in self.nights))

    @property
    def label(self) -> str:
        return f"Raid {self.first.number} {self.first.name}"

    @property
    def role_name(self) -> str:
        return f"{self.label}, " + " + ".join(self._days(lambda d: f"{d:%a} {d.day} {d:%b}"))

    @property
    def text_name(self) -> str:
        """`⚔️〡raid3〡sat〡hyjal`, with both days for a second night. Without "-" (admin, 2026-12-30): Discord makes one of
        every space in a text channel's name and drops invisible characters (tried 2026-12-30), but keeps the 〡."""
        place = re.sub(r"[^a-z]", "", self.first.name.replace("'", "").lower().split()[0])
        return "〡".join(["⚔️", f"raid{self.first.number}", *self._days(lambda d: f"{d:%a}".lower()), place])

    @property
    def voice_name(self) -> str:
        return f"🔊〡{self.label}" + (", " + " + ".join(self._days(lambda d: f"{d:%a}")) if len(self.nights) > 1 else "")

    @property
    def until(self) -> int:
        return max(n.end for n in self.nights) + KEEP

    def coming(self) -> set[str]:
        return {k for n in self.nights for k in n.coming()}

    def voice_night(self, now: float) -> Night | None:
        return next((n for n in self.nights if n.start - VOICE_BEFORE <= now < n.end + VOICE_AFTER), None)

    def snap(self) -> dict:
        return {n.id: {"start": n.start, "end": n.end, "seats": n.seats, "no": sorted(k for k in n.seats if n.answers.get(k) == "no")}
                for n in self.nights}

    def text(self) -> list[str]:
        """The post at the top of the channel."""
        lines = []
        for n in self.nights:
            lines.append(f"\n**{esc(n.title)}**: <t:{n.start}:F>")
            lines.append(f"Lead: {esc(short(n.lead)) if n.lead else 'none'}")
            for role, name in ROLES:
                who = [f"{MARK.get(n.answers.get(k), '❔')} {esc(short(k))}" for k in sorted(n.coming()) if n.seats[k] == role]
                if who:
                    lines.append(f"{name} ({len(who)}): " + ", ".join(who))
            no = [k for k in n.seats if n.answers.get(k) == "no"]
            if no:
                lines.append(f"{MARK['no']} Can't make it: {names(no)}")
            free = n.size - len(n.coming())
            if free > 0:
                lines.append(f"{free} seat{'s' if free > 1 else ''} open")
        lines.append("\n✅ will be there, ❔ no answer yet. Answer with the buttons here, in game (Raids > This week) or on the website."
                     f" The voice room opens an hour before the raid"
                     f"{' and stays for both nights' if len(self.nights) > 1 else ''}. This channel is deleted <t:{self.until}:R>.")
        return _split("**Your raid**", lines)


def rooms_of(nights: dict[int, list[Night]], tz: dt.tzinfo | None) -> dict[str, Room]:
    out: dict[str, Room] = {}
    for rows in nights.values():
        for n in rows:
            out.setdefault(n.root, Room(n.root, [], tz)).nights.append(n)
    return out


def changes(old: dict, room: Room, now: float) -> list[str]:
    """What is new for the people in the channel, for nights that have not begun."""
    out = []
    for n in room.nights:
        had = old.get(n.id)
        if n.start <= now:
            continue
        where = " (second night)" if n.second else ""
        if not isinstance(had, dict):
            if old:
                out.append(f"📅 One more night: <t:{n.start}:F>")
            continue
        if had["start"] != n.start:
            out.append(f"📅 New time{where}: <t:{n.start}:F> (was <t:{had['start']}:f>)")
        no, was_no, was = {k for k in n.seats if n.answers.get(k) == "no"}, set(had["no"]), set(had["seats"])
        come, gone = set(n.seats) - was, was - set(n.seats) - was_no
        if come - no:
            out.append(f"➕ New in the raid{where}: {names(come - no)}")
        if gone:
            out.append(f"➖ No longer in the raid{where}: {names(gone)}")
        if no - was_no:
            free = n.size - len(n.coming())
            out.append(f"❌ Can't make it{where}: {names(no - was_no)}. {free} seat{'s' if free != 1 else ''} open.")
        back = (was_no - no) & set(n.seats)
        if back:
            out.append(f"✅ Can come after all{where}: {names(back)}")
    for i in set(old) - {n.id for n in room.nights}:
        if old[i]["start"] > now:
            out.append(f"📅 Cancelled: <t:{old[i]['start']}:F>")
    return out


class Rooms:
    """The bot's memory of what it made."""

    def __init__(self, archive, now=time.time):
        self.db, self.now = archive.db, now
        self.db.executescript(_DDL)

    def rows(self) -> list[dict]:
        return [dict(r) for r in self.db.execute("SELECT * FROM raid_rooms WHERE state='open' ORDER BY week, root")]

    def row(self, root: str) -> dict | None:
        r = self.db.execute("SELECT * FROM raid_rooms WHERE root=?", (root,)).fetchone()
        return dict(r) if r else None

    def open(self, room: Room) -> dict:
        with self.db:
            self.db.execute("INSERT INTO raid_rooms(root, week, snap, until, created) VALUES(?,?,?,?,?)",
                            (room.root, room.first.week, json.dumps(room.snap()), room.until, int(self.now())))
        return self.row(room.root)

    def put(self, root: str, **values: Any) -> None:
        with self.db:
            self.db.execute(f"UPDATE raid_rooms SET {', '.join(k + '=?' for k in values)} WHERE root=?", (*values.values(), root))

    def close(self, root: str) -> None:
        with self.db:
            self.db.execute("UPDATE raid_rooms SET state='closed' WHERE root=?", (root,))
            self.db.execute("DELETE FROM raid_access WHERE root=?", (root,))
            self.db.execute("DELETE FROM raid_told WHERE at<?", (int(self.now()) - 120 * 86400,))

    def access(self, root: str) -> set[int]:
        return {r[0] for r in self.db.execute("SELECT user_id FROM raid_access WHERE root=?", (root,))}

    def gave(self, root: str, user_id: int) -> None:
        with self.db:
            self.db.execute("INSERT OR IGNORE INTO raid_access VALUES(?,?)", (root, user_id))

    def took(self, root: str, user_id: int) -> None:
        with self.db:
            self.db.execute("DELETE FROM raid_access WHERE root=? AND user_id=?", (root, user_id))

    def forget(self, prefix: str) -> None:
        with self.db:
            self.db.execute("DELETE FROM raid_told WHERE substr(key, 1, ?)=?", (len(prefix), prefix))

    def told(self, key: str) -> str | None:
        r = self.db.execute("SELECT value FROM raid_told WHERE key=?", (key,)).fetchone()
        return r[0] if r else None

    def tell(self, key: str, value: str = "1") -> None:
        with self.db:
            self.db.execute("INSERT OR REPLACE INTO raid_told VALUES(?,?,?)", (key, value, int(self.now())))


def unlinked(rooms: list[Room], who: dict[str, int]) -> set[str]:
    return {k for r in rooms for k in r.coming() if mkey(k) not in who}


def preview_text(week_rooms: list[Room], who: dict[str, int]) -> str:
    """For the officers, before anything is made."""
    lines = []
    for r in week_rooms:
        inside = {who[mkey(k)] for k in r.coming() if mkey(k) in who}
        lines.append(f"- `{r.text_name}` and the voice room `{r.voice_name}`, "
                     + " and ".join(f"<t:{n.start}:f>" for n in r.nights) + f": {len(inside)} of {len(r.coming())} raiders can be let in")
    out = "🔎 **Raid channels, only a preview: nothing was made.** With the switch on I would open:\n" + "\n".join(lines)
    missing = unlinked(week_rooms, who)
    if missing:
        out += f"\nNot linked with Discord, so I cannot let them in ({len(missing)}): {names(missing)}"
    return out
