"""Private messages about somebody's raids, with "I'll be there" and "Can't make it" (admin, 2026-12-28).

One message per person and published week with all their raids; it is edited when an answer changes and sent anew only when
that person's own raids changed. A reminder in the last 24 hours to whoever has not answered; a word to the raid lead when
somebody cannot come. The answers go into the website's `answers` table (raidweeks.py). Switched on with
`/setup raidrooms messages:`; sent slowly, because Discord blocks bots that open many private messages at once.
"""

from __future__ import annotations

import json
import logging
import time
from dataclasses import dataclass, field
from typing import TYPE_CHECKING

import discord as dpy

from .common import NO_MENTIONS, esc
from .raidpost import DEFAULT_START, ROLES, WEEK_ORIGIN, parse_start, short
from .raidweeks import Night, Weeks, mkey, names

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)

PER_ROUND = 2                 # a round is 30 s: a 40 in about ten minutes
EDITS_PER_ROUND = 5
REMIND_AHEAD = 24 * 3600
REMIND_QUIET = 12 * 3600      # no reminder this soon after the message itself
ROLE = {"T": "Tank", "H": "Healer", "D": "Damage"}
SAID = {"yes": "✅ you'll be there", "no": "❌ you can't make it"}

_DDL = """
CREATE TABLE IF NOT EXISTS raid_messages(
  week INTEGER NOT NULL, user_id INTEGER NOT NULL, channel_id INTEGER, message_id INTEGER, seats TEXT NOT NULL,
  hash TEXT, sent_at INTEGER NOT NULL, blocked INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(week, user_id));
CREATE TABLE IF NOT EXISTS raid_messages_off(user_id INTEGER PRIMARY KEY, at INTEGER NOT NULL);
"""


@dataclass
class Mine:
    """One person's seats in one week."""
    user_id: int
    week: int
    seats: list[tuple[Night, str]] = field(default_factory=list)      # (night, the character's key)

    def snap(self) -> dict:
        """What a new message depends on; the answers do not belong to it, `no` only explains a seat that is gone."""
        return {n.id: {"start": n.start, "r": n.seats[k], "t": n.title, "no": n.answers.get(k) == "no"} for n, k in self.seats}

    def text(self, head: str, links: dict[str, int]) -> str:
        lines = [head]
        for n, k in self.seats:
            line = (f"\n**{esc(n.title)}**: <t:{n.start}:F>\nas {ROLE.get(n.seats[k], 'Damage')} with {esc(short(k))}, "
                    f"lead {esc(short(n.lead)) if n.lead else 'not named yet'}")
            said = n.answers.get(k)
            line += f"\n{SAID[said]}" if said in SAID else "\n❔ no answer yet"
            if n.root in links and said != "no":
                line += f"\nYour raid's channel: <#{links[n.root]}>"
            lines.append(line)
        return "\n".join(lines)[:1990]


def mine_of(nights: dict[int, list[Night]], who: dict[str, int]) -> list[Mine]:
    out: dict[tuple[int, int], Mine] = {}
    for week, rows in nights.items():
        for n in rows:
            for k in n.seats:
                uid = who.get(mkey(k))
                if uid:
                    out.setdefault((week, uid), Mine(uid, week)).seats.append((n, k))
    return sorted(out.values(), key=lambda m: (m.seats[0][0].start, m.user_id))


def difference(old: dict, new: dict, now: float) -> tuple[bool, list[str]]:
    """(does the person need a new message, the raids they lost), looking only at raids that have not begun. Losing a
    seat they gave up themselves is no news."""
    a = {i: v for i, v in old.items() if v["start"] > now}
    b = {i: v for i, v in new.items() if v["start"] > now}
    lost = [f"{v['t']}, <t:{v['start']}:f>" for i, v in a.items() if i not in new and not v.get("no")]
    changed = any(i not in old or (old[i]["start"], old[i]["r"]) != (v["start"], v["r"]) for i, v in b.items())
    return changed or bool(lost), lost


class Book:
    """Who got which message."""

    def __init__(self, archive, now=time.time):
        self.db, self.now = archive.db, now
        self.db.executescript(_DDL)

    def rows(self) -> dict[tuple[int, int], dict]:
        return {(r["week"], r["user_id"]): dict(r) for r in self.db.execute("SELECT * FROM raid_messages")}

    def sent(self, m: Mine, channel_id: int | None, message_id: int | None, digest: str, blocked: bool) -> None:
        with self.db:
            self.db.execute("INSERT OR REPLACE INTO raid_messages VALUES(?,?,?,?,?,?,?,?)",
                            (m.week, m.user_id, channel_id, message_id, json.dumps(m.snap()), digest, int(self.now()), int(blocked)))

    def note(self, m: Mine, digest: str | None = None) -> None:
        """The same message still stands: what it says now."""
        with self.db:
            self.db.execute("UPDATE raid_messages SET seats=?, hash=COALESCE(?, hash) WHERE week=? AND user_id=?",
                            (json.dumps(m.snap()), digest, m.week, m.user_id))

    def off(self) -> set[int]:
        return {r[0] for r in self.db.execute("SELECT user_id FROM raid_messages_off")}

    def switch(self, user_id: int, on: bool) -> None:
        with self.db:
            if on:
                self.db.execute("DELETE FROM raid_messages_off WHERE user_id=?", (user_id,))
            else:
                self.db.execute("INSERT OR IGNORE INTO raid_messages_off VALUES(?,?)", (user_id, int(self.now())))


# ------------------------------------------------------------------------------- the buttons

class RaidButton(dpy.ui.DynamicItem[dpy.ui.Button],
                 template=r"gl:raid:(?P<act>yes|no|stop|start):(?P<week>[0-9]+):(?P<raid>[A-Za-z0-9_.-]{0,60})"):
    def __init__(self, act: str, week: int = 0, raid: str = "", label: str | None = None, row: int | None = None):
        text = label or {"yes": "I'll be there", "no": "Can't make it", "stop": "Stop these messages", "start": "Write to me again"}[act]
        style = {"yes": dpy.ButtonStyle.success, "no": dpy.ButtonStyle.danger}.get(act, dpy.ButtonStyle.secondary)
        super().__init__(dpy.ui.Button(label=text[:80], style=style, custom_id=f"gl:raid:{act}:{week}:{raid}", row=row))
        self.act, self.week, self.raid = act, week, raid

    @classmethod
    async def from_custom_id(cls, interaction, item, match):  # noqa: ARG003
        return cls(match["act"], int(match["week"]), match["raid"])

    async def callback(self, interaction: dpy.Interaction) -> None:
        bot: LedgerBot = interaction.client  # type: ignore[assignment]
        await interaction.response.defer(ephemeral=interaction.guild is not None, thinking=True)
        text, view = await press(bot, interaction.user.id, self.act, self.week, self.raid)
        kw = {"view": view} if view is not None else {}
        await interaction.followup.send(text, ephemeral=interaction.guild is not None, allowed_mentions=NO_MENTIONS, **kw)


def one_button(act: str, week: int = 0, raid: str = "") -> dpy.ui.View:
    view = dpy.ui.View(timeout=None)
    view.add_item(RaidButton(act, week, raid))
    return view


def answer_view(nights: list[Night], now: float, stop: bool = False) -> dpy.ui.View | None:
    """Two buttons for each night that has not begun: a row each, two nights to a row when there are many."""
    ahead = [n for n in nights if n.start > now][:8]
    view, per_row = dpy.ui.View(timeout=None), 1 if len(ahead) <= 4 else 2
    for i, n in enumerate(ahead):
        which = "" if len(ahead) == 1 else f"Raid {n.number}{' (2nd night)' if n.second else ''}: "
        for act, label in (("yes", "I'll be there"), ("no", "Can't make it")):
            view.add_item(RaidButton(act, n.week, n.id, which + label, i // per_row))
    if stop and ahead:
        view.add_item(RaidButton("stop", row=4))
    return view if view.children else None


async def usual_start(bot: "LedgerBot") -> tuple[int, int]:
    return parse_start(await bot.setting("raids.start", DEFAULT_START)) or (20, 0)


async def press(bot: "LedgerBot", uid: int, act: str, week: int, raid: str) -> tuple[str, dpy.ui.View | None]:
    """What a button does, and what to say."""
    if act in ("stop", "start"):
        await bot._db(bot._raid_book.switch, uid, act == "start")
        if act == "start":
            return "I write to you about your raids again.", None
        return "No more messages from me about raids. Your raid's channel still works.", one_button("start")
    usual = await usual_start(bot)
    what, n = await bot._db(bot._weeks.answer, uid, week, raid, act, usual)
    if what == "off":
        return "I cannot keep answers at the moment. Please answer in game: Amazing Hub > Raids > This week.", None
    if what == "late":
        return f"{esc(n.title)} has already begun. Please tell your raid lead in game.", None
    if what != "ok":
        return "You have no seat in that raid any more, so there is nothing to answer.", None
    await refresh(bot, uid, week, usual)
    if act == "yes":
        return f"✅ {esc(n.title)}: you'll be there. See you <t:{n.start}:R>!", None
    return (f"❌ {esc(n.title)}: you can't make it. Your seat is open for somebody else. Changed your mind? Press the button,"
            " as long as nobody has your seat."), one_button("yes", week, raid)


# ------------------------------------------------------------------------------- the round

def digest(text: str, view: dpy.ui.View | None) -> str:
    from .bank import Board
    return Board.digest([text, *(getattr(c, "custom_id", None) or c.item.custom_id for c in (view.children if view else ()))])


async def links_of(bot: "LedgerBot") -> dict[str, int]:
    return {r["root"]: r["text_id"] for r in await bot._db(bot._rooms.rows) if r["text_id"] and not r["gone"]}


HEAD = "**Your raids, week of <t:{0}:D>**"


async def render(bot: "LedgerBot", m: Mine) -> tuple[str, dpy.ui.View | None]:
    head = HEAD.format(WEEK_ORIGIN + m.week * 604800 + 43200)
    ask = await bot._db(bot._weeks.can_answer)
    return (m.text(head, await links_of(bot)),
            answer_view([n for n, _ in m.seats], bot._weeks.now(), stop=True) if ask else None)


async def refresh(bot: "LedgerBot", uid: int, week: int, usual: tuple[int, int]) -> None:
    """The person's own message shows the new answer at once."""
    nights = await bot._db(bot._weeks.nights, usual)
    m = next((m for m in mine_of({week: nights.get(week, [])}, await bot._db(bot._weeks.accounts)) if m.user_id == uid), None)
    row = (await bot._db(bot._raid_book.rows)).get((week, uid))
    if m is not None and row is not None:
        await _edit(bot, m, row)


async def _edit(bot: "LedgerBot", m: Mine, row: dict) -> bool:
    text, view = await render(bot, m)
    h = digest(text, view)
    if h == row["hash"] or not row["message_id"]:
        return False
    try:
        user = bot.get_user(m.user_id) or await bot.fetch_user(m.user_id)
        channel = user.dm_channel or await user.create_dm()
        await channel.get_partial_message(row["message_id"]).edit(content=text, view=view, allowed_mentions=NO_MENTIONS)
    except dpy.DiscordException as e:
        log.info("raid message of %s not updated: %s", m.user_id, e)
    await bot._db(bot._raid_book.note, m, h)
    return True


async def _send(bot: "LedgerBot", uid: int, text: str, view: dpy.ui.View | None):
    """The message; False when the person takes none. Any other refusal of Discord goes up: the round stops."""
    kw = {"view": view} if view is not None else {}
    try:
        user = bot.get_user(uid) or await bot.fetch_user(uid)
        return await user.send(text[:1990], allowed_mentions=NO_MENTIONS, **kw)
    except (dpy.Forbidden, dpy.NotFound):
        return False


async def messages_round(bot: "LedgerBot") -> int:
    """Every round of the post loop (30 s). Returns the messages sent."""
    mode = await bot.setting("raidrooms.messages", "off")
    if mode not in ("me", "on"):
        return 0
    weeks: Weeks = bot._weeks
    now, usual = weeks.now(), await usual_start(bot)
    nights = await bot._db(weeks.nights, usual)
    who = await bot._db(weeks.accounts)
    silent = await bot._db(bot._raid_book.off) | await bot._db(weeks.no_messages)
    only = int(await bot.setting("raidrooms.messages_to", 0) or 0) if mode == "me" else None
    people = [m for m in mine_of(nights, who) if only is None or m.user_id == only]
    rows = await bot._db(bot._raid_book.rows)
    left, edits = PER_ROUND, EDITS_PER_ROUND
    try:
        left -= await _tell_leads(bot, nights, who, silent, only, left)
        for m in people:
            if left <= 0:
                break
            if m.user_id not in silent:
                left -= await _remind(bot, m, rows.get((m.week, m.user_id)), now)
        for m in people:
            row, ahead = rows.get((m.week, m.user_id)), any(n.start > now for n, _ in m.seats)
            old = json.loads(row["seats"]) if row else {}
            new, lost = difference(old, m.snap(), now)
            if m.user_id in silent or (row is None and not ahead):
                continue
            if row is not None and not new:
                if edits > 0 and await _edit(bot, m, row):
                    edits -= 1
                elif json.loads(row["seats"]) != m.snap():
                    await bot._db(bot._raid_book.note, m)
                continue
            if left <= 0:
                continue
            text, view = await render(bot, m)
            sent = "📅 " + ("Your raids changed.\n" if row else "")
            sent += "".join(f"No longer yours: {esc(x)}\n" for x in lost) + text
            msg = await _send(bot, m.user_id, sent, view)
            await bot._db(bot._raid_book.sent, m, None, msg.id if msg else None, digest(text, view), not msg)
            if not msg:
                await _ask_in_channel(bot, m)
            left -= 1
        here = {(m.week, m.user_id) for m in people}
        for (week, uid), row in rows.items():      # seats gone altogether
            if left <= 0:
                break
            if (week, uid) in here or week not in nights or (only is not None and uid != only):
                continue
            _, lost = difference(json.loads(row["seats"]), {}, now)
            if json.loads(row["seats"]):
                await bot._db(bot._raid_book.note, Mine(uid, week))
            if lost and uid not in silent:
                await _send(bot, uid, "📅 Your raids changed. You have no seat this week any more: " + "; ".join(esc(x) for x in lost), None)
                left -= 1
    except dpy.DiscordException as e:
        log.warning("raid messages pause, Discord says %s", e)     # not written down: the next round tries again
    return PER_ROUND - left


async def _remind(bot: "LedgerBot", m: Mine, row: dict | None, now: float) -> int:
    if row is None or now - row["sent_at"] < REMIND_QUIET or not await bot._db(bot._weeks.can_answer):
        return 0
    open_ = []
    for n, k in m.seats:
        if n.answers.get(k) is None and now < n.start <= now + REMIND_AHEAD:
            if await bot._db(bot._rooms.told, f"remind:{n.id}:{n.start}:{m.user_id}") is None:
                open_.append(n)
    if not open_:
        return 0
    text = "⏰ Can you come? Your raid lead has no answer from you yet.\n" + "\n".join(
        f"**{esc(n.title)}** starts <t:{n.start}:R>, <t:{n.start}:F>" for n in open_)
    await _send(bot, m.user_id, text, answer_view(open_, now))
    for n in open_:
        await bot._db(bot._rooms.tell, f"remind:{n.id}:{n.start}:{m.user_id}")
    return 1


async def _tell_leads(bot: "LedgerBot", nights: dict[int, list[Night]], who: dict[str, int], silent: set[int],
                      only: int | None, left: int) -> int:
    """Somebody can't make it: a word to the raid lead. The answers there when the messages were switched on are no news."""
    done = 0
    for n in (n for rows in nights.values() for n in rows):
        if n.start <= bot._weeks.now():
            continue
        no = {k for k in n.seats if n.answers.get(k) == "no"}
        key = f"no:{n.id}"
        had = await bot._db(bot._rooms.told, key)
        before = no if had is None else set(json.loads(had))
        lead = who.get(mkey(n.lead)) if n.lead else None
        new = {k for k in no - before if who.get(mkey(k)) != lead}
        if new and lead and lead not in silent and (only is None or lead == only):
            if done >= left:
                continue
            free = n.size - len(n.coming())
            await _send(bot, lead, f"❌ {names(new)} can't make it: {esc(n.title)}, <t:{n.start}:F>. {free} seat{'s' if free != 1 else ''}"
                                   " open. Put somebody in: Amazing Hub > Raids, or the website's builder.", None)
            done += 1
        if had is None or no != before:
            await bot._db(bot._rooms.tell, key, json.dumps(sorted(no)))
    return done


async def _ask_in_channel(bot: "LedgerBot", m: Mine) -> None:
    """Private messages are off: asked once, in the raid's channel."""
    links = await links_of(bot)
    for n, k in m.seats:
        ch = bot.get_channel(links[n.root]) if n.root in links and n.answers.get(k) is None and n.start > bot._weeks.now() else None
        key = f"ask:{n.root}:{m.user_id}"
        if ch is None or await bot._db(bot._rooms.told, key) is not None:
            continue
        await bot._db(bot._rooms.tell, key)
        try:
            await ch.send(f"<@{m.user_id}> I cannot write to you privately. Can you come? Please use the buttons at the top of this"
                          " channel.", allowed_mentions=dpy.AllowedMentions(users=[dpy.Object(id=m.user_id)]))
        except dpy.DiscordException as e:
            log.info("raid channel of %s: could not ask %s: %s", n.root, m.user_id, e)
