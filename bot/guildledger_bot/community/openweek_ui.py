"""Discord side of the linking week (openweek.py): /setup week, the reminders, taking and giving back the old role."""

from __future__ import annotations

import logging
import time
from typing import TYPE_CHECKING

import discord as dpy
from discord import app_commands
from guildledger.config import resolve_tz

from . import openweek
from .common import NO_MENTIONS, reply, ts
from .openweek import CLOSED, CLOSING, OPEN, REOPENING

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)

DMS_PER_ROUND = 2      # a round is 30 s: about 150 people in 40 minutes, slow enough for Discord
ROLES_PER_ROUND = 20
SCAN_EVERY = 300


def reminder_text(ends: int) -> str:
    return ("Hi! Your Discord account is not linked to a character in Amazing yet. Without a link, the member channels"
            f" and the website close for you on {ts(ends, 'F')}.\n\n"
            "Press the button for your code, then type `/gl link CODE` in WoW with our addon pack (or `!link CODE` in"
            " guild chat without it). I write to you here again to confirm; that can take a few hours.")


def reminder_view() -> dpy.ui.View:
    from .onboarding_ui import CodeButton
    view = dpy.ui.View(timeout=None)
    view.add_item(CodeButton())
    view.add_item(StopButton())
    return view


class StopButton(dpy.ui.DynamicItem[dpy.ui.Button], template=r"gl:week:stop"):
    def __init__(self):
        super().__init__(dpy.ui.Button(label="Stop reminding me", style=dpy.ButtonStyle.secondary,
                                       custom_id="gl:week:stop"))

    @classmethod
    async def from_custom_id(cls, interaction, item, match):  # noqa: ARG003
        return cls()

    async def callback(self, interaction: dpy.Interaction) -> None:
        bot: LedgerBot = interaction.client  # type: ignore[assignment]
        await interaction.response.defer(ephemeral=interaction.guild is not None, thinking=True)
        await bot._db(bot._week.stop, interaction.user.id)
        await interaction.followup.send("No more reminders. You can still link at any time: press **Get my link code**"
                                        " above, or **Verify** on the server.",
                                        ephemeral=interaction.guild is not None)


# ------------------------------------------------------------------------------- the round

async def week_round(bot: "LedgerBot") -> None:
    """Every round of the post loop (30 s)."""
    state = await bot.setting("week.state")
    if state not in (OPEN, CLOSING, REOPENING) or not bot.cfg.server_id:
        return
    server = bot.get_guild(bot.cfg.server_id)
    if server is None or not server.chunked:   # not everybody is known yet: a half list would look like people left
        return
    role = server.get_role(int(await bot.setting("week.role", 0) or 0))
    if role is None:
        return
    if state == OPEN:
        await _open(bot, role)
    elif state == CLOSING:
        await _closing(bot, role)
    else:
        await _reopening(bot, server, role)


async def _open(bot: "LedgerBot", role: dpy.Role) -> None:
    if time.monotonic() - bot._week_at > SCAN_EVERY:
        bot._week_at = time.monotonic()
        await bot._db(bot._week.update, {m.id for m in role.members if not m.bot})
    ends = int(await bot.setting("week.ends", 0) or 0)
    now = bot._week.now()
    if now >= ends:
        if not await bot.setting_bool("week.told", False):
            from .signup_ui import officers
            await bot._db(bot._settings.set, "week.told", True)
            await officers(bot, "⏰ The linking week is over. Nothing changes until an admin types `/setup week end`.")
        return
    if openweek.quiet(now, resolve_tz(bot.cfg.timezone)):
        return
    for uid in await bot._db(bot._week.due, ends, DMS_PER_ROUND):
        delivered = False
        try:
            user = bot.get_user(uid) or await bot.fetch_user(uid)
            await user.send(reminder_text(ends), view=reminder_view(), allowed_mentions=NO_MENTIONS)
            delivered = True
        except (dpy.Forbidden, dpy.NotFound):
            pass   # private messages off: counted in /setup week status
        except dpy.DiscordException as e:
            log.warning("linking week: reminders pause, Discord says %s", e)
            return   # not written down: the next round tries this person again
        await bot._db(bot._week.sent, uid, ends, delivered)


async def _closing(bot: "LedgerBot", role: dpy.Role) -> None:
    linked = await bot._db(bot._week.linked)
    people = [m for m in role.members if not m.bot and m.id not in linked][:ROLES_PER_ROUND]
    for m in people:
        await bot._db(bot._week.take, m.id)
        try:
            await m.remove_roles(role, reason="GuildLedger: the linking week is over")
        except dpy.DiscordException as e:
            log.error("linking week: %s cannot be taken: %s", role.name, e)
            return   # the next round goes on
    if people:
        return
    left = [m.id for m in role.members if not m.bot]
    for uid in left:            # linked, but the role swap failed or has not run yet
        await bot.sync_roles(uid)
    await bot._db(bot._settings.set, "week.state", CLOSED)
    n = (await bot._db(bot._week.counts)).taken
    from .signup_ui import officers
    await officers(bot, f"✅ The linking week is closed: {n} member(s) without a linked character lost {role.mention}."
                        " They start again with **Verify**. `/setup week undo` gives it back.")


async def _reopening(bot: "LedgerBot", server: dpy.Guild, role: dpy.Role) -> None:
    people = await bot._db(bot._week.taken, ROLES_PER_ROUND)
    linked = await bot._db(bot._week.linked)
    for uid in people:
        m = server.get_member(uid)
        try:
            if m is not None and uid not in linked:
                await m.add_roles(role, reason="GuildLedger: the linking week goes on")
        except dpy.DiscordException as e:
            log.error("linking week: %s cannot be given back: %s", role.name, e)
            return
        await bot._db(bot._week.gave_back, uid, m is not None and uid not in linked)
    if not people:
        await bot._db(bot._settings.set, "week.state", OPEN)


# ------------------------------------------------------------------------------- /setup week

def problems(bot: "LedgerBot", server: dpy.Guild, role: dpy.Role, verified: int, gate: int) -> list[str]:
    """Why the week cannot start."""
    why, me = [], server.me
    if not bot.intents.members:
        why.append("switch on **Server Members Intent** (discord.com/developers/applications → the bot → Bot), then"
                   " restart the bot")
    new = server.get_role(verified) if verified else None
    if new is None:
        why.append("set the role linked members get: `/roles verified`")
    elif new.id == role.id:
        why.append(f"{role.mention} is also what linked members get (`/roles verified`); they need a role of their own")
    if gate == role.id:
        why.append(f"{role.mention} is also what **Verify** gives (`/setup gate`); newcomers need a role of their own")
    if role.managed or role.is_default():
        why.append(f"{role.mention} cannot be taken from members by a bot")
    for r in (role, new):
        if r is not None and r >= me.top_role:
            why.append(f"move my role above {r.mention} (Server Settings → Roles)")
    return why


def register_week(bot: "LedgerBot", setup: app_commands.Group) -> None:
    week = app_commands.Group(name="week", description="The linking week: the old member role until everybody linked",
                              parent=setup)

    async def save(key, value):
        await bot._db(bot._settings.set, key, value)

    @week.command(name="start", description="Open the week: website to look at, and reminders to link")
    @app_commands.describe(role="The old member role, e.g. @Guild Member", ends="Like 2027-01-04 20:00",
                           sure="True: start now and write to everybody without a link. Without it: only a preview")
    async def start(inter: dpy.Interaction, role: dpy.Role, ends: str, sure: bool = False):
        tz = resolve_tz(bot.cfg.timezone)
        at = openweek.parse_end(ends, tz)
        now = int(bot._week.now())
        if at is None or not now + 86400 <= at <= now + 31 * 86400:
            await reply(inter, "Write the end as `2027-01-04 20:00`, one to 31 days from now.")
            return
        if await bot.setting("week.state") in (CLOSING, REOPENING):
            await reply(inter, "I am still changing roles from the last command. Try again in a few minutes.")
            return
        verified, _ = await bot._db(bot._links.role_settings, bot.cfg.verified_role_id, bot.cfg.rank_roles)
        gate = await bot._db(bot._settings.get_int, "gate.role", 0)
        why = problems(bot, inter.guild, role, verified, gate)
        if why:
            await reply(inter, "**Not started.** First:\n" + "\n".join(f"- {w}" for w in why))
            return
        linked = await bot._db(bot._week.linked)
        people = {m.id for m in role.members if not m.bot}
        if not sure:
            await reply(inter, f"**Preview, nothing has happened.** {len(people - linked)} member(s) with {role.mention}"
                               f" have no linked character. Until {ts(at, 'F')} they keep everything and may look at"
                               " the whole website. I would write to each of them now, three days before the end and"
                               " one day before:\n\n>>> " + reminder_text(at) + "\n\nTo start: the same command with"
                               " `sure:True`.")
            return
        if await bot.setting("week.state") != OPEN:   # else: only the end is moved
            await bot._db(bot._week.fresh)
        await save("week.role", role.id)
        await save("week.ends", at)
        await save("week.told", False)
        await bot._db(bot._week.update, people)
        await save("week.state", OPEN)
        await reply(inter, f"The week is open until {ts(at, 'F')}: {len(people - linked)} member(s) may look at the"
                           " website and get the first private message over the next hour (none between 22:00 and"
                           " 9:00). Whoever links loses this role and gets the new one. It ends only with"
                           " `/setup week end`.")

    @week.command(name="status", description="How many linked, how many still have to")
    async def status(inter: dpy.Interaction):
        state = await bot.setting("week.state")
        if not state:
            await reply(inter, "No linking week yet: `/setup week start`.")
            return
        c = await bot._db(bot._week.counts)
        ends = int(await bot.setting("week.ends", 0) or 0)
        await reply(inter, f"**Linking week:** {state}; end {ts(ends, 'F')}\n- linked: {c.linked}\n- not linked yet:"
                           f" {c.waiting} ({c.reminded} got a private message, {c.blocked} do not take any,"
                           f" {c.stopped} stopped them)\n- lost the old role: {c.taken}")

    @week.command(name="end", description="Take the old role from everybody without a link, and close the website for them")
    @app_commands.describe(sure="True: do it now. Without it: only says how many it would be")
    async def end(inter: dpy.Interaction, sure: bool = False):
        if await bot.setting("week.state") != OPEN:
            await reply(inter, "No linking week is open.")
            return
        c = await bot._db(bot._week.counts)
        if not sure:
            await reply(inter, f"**Nothing has happened.** {c.waiting} member(s) without a linked character would lose"
                               " the old role and the website. To do it: `/setup week end sure:True`.")
            return
        await save("week.state", CLOSING)
        await bot._db(bot._week.shut)
        await reply(inter, f"The website is closed for {c.waiting} member(s). I take the role from them over the next"
                           " minutes and write to the officers' channel when it is done. `/setup week undo` gives it"
                           " back.")

    @week.command(name="undo", description="Give the old role back to everybody who lost it with /setup week end")
    async def undo(inter: dpy.Interaction):
        if await bot.setting("week.state") not in (CLOSING, CLOSED):
            await reply(inter, "Nothing to undo.")
            return
        n = len(await bot._db(bot._week.taken))
        await save("week.told", True)
        await save("week.state", REOPENING)
        await reply(inter, f"{n} member(s) get the role and the website back over the next minutes.")
