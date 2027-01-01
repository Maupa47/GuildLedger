"""`/raidping` in a raid's text channel: a message that pings everybody in that raid (admin, 2027-01-01), and the note with
the useful commands that stands in every raid channel. The raid's role is pinged, so it reaches whoever can see the
channel through the raid: seated raiders with a linked Discord account, and guests who got the role by hand. The same people
get the message in private too (admin, later that day), except who stopped the bot's raid messages."""

from __future__ import annotations

import asyncio
import logging
from typing import TYPE_CHECKING

import discord as dpy
from discord import app_commands

from .common import esc, is_officer, reply
from .raidmessages import _send, one_button, usual_start
from .raidrooms import rooms_of, unlinked
from .raidweeks import mkey, names

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)
LONGEST = 1500
PAUSE = 1.0                   # seconds between two private messages: Discord blocks bots that open many at once


def note(ids: dict[str, int]) -> str:
    """`ids`: the commands' Discord ids; with one, Discord shows the command as something to click."""
    def cmd(name: str) -> str:
        return f"</{name}:{ids[name]}>" if name in ids else f"`/{name}`"
    return "\n".join((
        "**Commands for this channel**",
        "Raid lead and officers:",
        f"- {cmd('raidping')} pings everybody in this raid with your message, here and in private, for example: `Invites at 19:45, bring flasks`",
        "Everybody (only you see the answer):",
        f"- {cmd('dkp')} the loot points, {cmd('loot')} what was handed out lately",
        f"- {cmd('item')} where an item drops, {cmd('craft')} who can craft something, {cmd('bank')} what the guild bank holds",
        "Can you come? Use the buttons in the post above. In game: `/amazing`, then Raids > This week."))


async def ping(bot: "LedgerBot", channel, user, officer: bool, text: str) -> str:
    """Sends the ping; returns what to tell the one who asked."""
    row = next((r for r in await bot._db(bot._rooms.rows) if channel is not None and r["text_id"] == channel.id), None)
    if row is None:
        return "Use this in a raid's text channel (under RAIDS). It pings everybody in that raid."
    nights = await bot._db(bot._weeks.nights, await usual_start(bot))
    who = await bot._db(bot._weeks.accounts)
    room = rooms_of(nights, bot._weeks.tz).get(row["root"])
    leads = {who.get(mkey(n.lead)) for n in room.nights if n.lead} if room else set()
    boss = int(await bot.setting("raidrooms.officers", 0) or 0)
    if not (officer or user.id in leads or any(r.id == boss for r in getattr(user, "roles", ()))):
        return "Only this raid's lead and the officers can ping the whole raid."
    role = channel.guild.get_role(row["role_id"]) if row["role_id"] else None
    if role is None:
        return "This raid's role is gone, so I cannot ping anybody. Try again in a minute."
    try:
        await channel.send(f"📣 {role.mention} **{esc(user.display_name)}:** {text}",
                           allowed_mentions=dpy.AllowedMentions(everyone=False, users=False, roles=[role]))
    except dpy.DiscordException as e:
        log.warning("raid ping in %s: %s", row["root"], e)
        return f"Discord refused the message: {e}"
    out = "Sent, everybody in this raid who has the channel was pinged."
    people = {m.id for m in role.members} | ({who[mkey(k)] for k in room.coming() if mkey(k) in who} if room else set())
    title = f" ({esc(room.label)})" if room else ""
    out += await _private(bot, people, f"📣 **{esc(user.display_name)}** in <#{channel.id}>{title}:\n{text}")
    missing = unlinked([room], who) if room else set()
    if missing:
        out += f"\nNot reached, because they have no linked Discord account ({len(missing)}): {names(missing)}"
    return out


async def _private(bot: "LedgerBot", people: set[int], text: str) -> str:
    """The same message to each of them, slowly; what to add to the answer. Follows `/setup raidrooms messages:`."""
    mode = await bot.setting("raidrooms.messages", "off")
    if mode not in ("me", "on"):
        return "\nNo private messages: they are switched off (`/setup raidrooms messages:`)."
    if mode == "me":
        people = people & {int(await bot.setting("raidrooms.messages_to", 0) or 0)}
    silent = people & (await bot._db(bot._raid_book.off) | await bot._db(bot._weeks.no_messages))
    got, closed, todo = 0, 0, sorted(people - silent)
    for i, uid in enumerate(todo):
        if i:
            await asyncio.sleep(PAUSE)
        try:
            if await _send(bot, uid, text, one_button("stop")):
                got += 1
            else:
                closed += 1
        except dpy.DiscordException as e:
            log.warning("raid ping: private messages stopped after %s of %s: %s", i, len(todo), e)
            return f"\nPrivate message: {got} got it, then Discord stopped me; {len(todo) - i} did not get it."
    out = f"\nPrivate message: {got} got it"
    if closed:
        out += f", {closed} take none from this server"
    if silent:
        out += f", {len(silent)} stopped my raid messages"
    return out + "."


def register_raidping(bot: "LedgerBot") -> None:
    @bot.tree.command(name="raidping", description="Raid lead and officers: ping everybody in this raid, in the channel and in private")
    @app_commands.guild_only()
    @app_commands.describe(message="What everybody in this raid should know")
    async def raidping(inter: dpy.Interaction, message: app_commands.Range[str, 1, LONGEST]):
        await reply(inter, await ping(bot, inter.channel, inter.user, is_officer(inter), message))
