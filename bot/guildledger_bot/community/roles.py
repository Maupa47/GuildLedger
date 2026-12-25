"""Discord roles and nickname of members (docs/dev/archive/signup-instructions.md F3): /roles and sync_roles."""

from __future__ import annotations

import logging
from typing import TYPE_CHECKING

import discord as dpy
from discord import app_commands

from .common import esc, reply
from .signup import class_name
from .titles import CLASS_LABELS, class_role, harmless

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)


def outranks(member, server) -> bool:
    """Discord lets a bot rename only people whose highest role is below its own."""
    me = getattr(server, "me", None)
    return me is not None and member.top_role >= me.top_role


async def sync_roles(bot: "LedgerBot", user_id: int) -> str | None:
    """The one place that decides a person's roles, from the database (signup-instructions F3): Guest, Member,
    Verified, guild rank, class; and the nickname. Nobody without a record is touched (rule 7). Returns what went
    wrong, None when all is well. While the new sign-up is off (/setup signup state) only people with an in-game link
    are touched, and only their rank role, the verified role and the nickname, as before it."""
    cfg = bot.cfg
    if not cfg.server_id or not bot._links:
        return None
    server = bot.get_guild(cfg.server_id)
    if server is None:
        return None
    st = await bot._db(bot._signup.standing, user_id, cfg.grace_days)
    on = await bot.setting_bool("signup.on", False)
    if st.kind == "none" or not (on or st.kind in ("verified", "keep", "gone")):
        return None
    try:
        member = server.get_member(user_id) or await server.fetch_member(user_id)
    except dpy.NotFound:
        if on:
            await bot._db(bot._signup.left_server, user_id)   # left while nobody looked; released after 7 days
        return None
    except dpy.DiscordException as e:
        return str(e)
    await bot._db(bot._signup.back_on_server, user_id)
    if st.kind == "keep":
        return None   # left the guild recently: keep roles during the grace period

    verified_id, rank_roles = await bot._db(bot._links.role_settings, cfg.verified_role_id, cfg.rank_roles)
    set_nick = await bot.setting_bool("nickname", cfg.set_nickname)
    member_id = int(await bot.setting("gate.role", 0) or 0) if on else 0
    guest_id = int(await bot.setting("signup.guest_role", 0) or 0) if on else 0
    class_roles = on and await bot.setting_bool("signup.class_roles", False)
    inside = st.kind in ("verified", "member")
    managed = {*rank_roles.values(), verified_id, member_id, guest_id} - {0}
    if st.kind == "verified":
        want = {member_id, verified_id, rank_roles.get(st.rank, 0)} - {0}
    elif st.kind == "member":
        want = {member_id} - {0}
    else:
        want = {guest_id} - {0}
        if st.kind == "gone" and not guest_id:
            managed.discard(member_id)   # no guest role set up: the member role stays, as before
    old_id = int(await bot.setting("week.role", 0) or 0)   # the linking week: linking swaps it for the verified role
    if st.kind == "verified" and old_id and old_id not in want and server.get_role(verified_id) is not None:
        managed.add(old_id)
    missing = [i for i in want if server.get_role(i) is None]
    try:
        if class_roles:
            managed |= {r.id for r in member.roles if r.name in CLASS_LABELS and harmless(r)}
            if inside and st.cls:
                role = await class_role(bot, server, class_name(st.cls))
                if role is not None:
                    want.add(role.id)
                    managed.add(role.id)
        have = {r.id for r in member.roles} & managed
        drop = have - want
        if st.soft:
            drop &= {guest_id}   # their linked character left only just now
        add = [server.get_role(i) for i in want - have if server.get_role(i)]
        remove = [server.get_role(i) for i in drop if server.get_role(i)]
        if add:
            await member.add_roles(*add, reason="GuildLedger: sign-up and guild rank")
        if remove:
            await member.remove_roles(*remove, reason="GuildLedger: sign-up or guild rank changed")
        if st.kind == "gone" and guest_id and remove and await bot._db(bot._signup.tell_gone, user_id):
            from .signup_ui import tell
            await tell(bot, user_id, "Your characters have all left the guild, so on the guild's Discord you are a"
                       " guest now. When you are back, press **Verify** there again.")
        if set_nick and inside:
            nick = await bot._db(bot._links.main_name, user_id)
            if nick and member.nick != nick[:32]:
                if member.id == server.owner_id:
                    if user_id not in bot._owner_nick_logged:
                        bot._owner_nick_logged.add(user_id)
                        log.info("nickname of the server owner cannot be set by a bot (wanted %r)", nick[:32])
                elif outranks(member, server):
                    log.info("nickname of %s cannot be set: their highest role is not below the bot's", user_id)
                else:
                    await member.edit(nick=nick[:32], reason="GuildLedger: main character")
    except dpy.Forbidden:
        log.error("roles/nickname for %s refused: give the bot Manage Roles and Manage Nicknames and move its"
                  " role above the roles it assigns", user_id)
        return "Discord refused; the bot's role must sit above the roles it gives (Server Settings → Roles)"
    except dpy.DiscordException as e:
        log.error("roles/nickname for %s failed: %s", user_id, e)
        return str(e)
    if missing:
        log.error("roles for %s: role(s) %s no longer exist (/setup show, /roles show)", user_id, missing)
        return "a role set with /setup or /roles no longer exists"
    return None


async def release_left(bot: "LedgerBot") -> None:
    """People who left the server more than 7 days ago give back their characters (rule 6)."""
    from .signup_ui import officers
    server = bot.get_guild(bot.cfg.server_id) if bot.cfg.server_id else None
    if server is None:
        return
    for uid in await bot._db(bot._signup.due_for_release):
        try:
            if server.get_member(uid) or await server.fetch_member(uid):
                await bot._db(bot._signup.back_on_server, uid)
                continue
        except dpy.NotFound:
            pass
        except dpy.DiscordException:
            continue   # not sure: next time
        names = await bot._db(bot._signup.release, uid)
        if names:
            await officers(bot, f"ℹ️ <@{uid}> left the server a week ago; released: {', '.join(esc(n) for n in names)}.")


def register_roles(bot: "LedgerBot") -> None:
    roles = app_commands.Group(name="roles", description="Officers: which Discord roles linked members get",
                               default_permissions=dpy.Permissions(manage_roles=True), guild_only=True)

    async def rank_names(inter: dpy.Interaction, current: str):
        ranks = await bot._db(bot._links.guild_ranks)
        return [app_commands.Choice(name=r[0][:100], value=r[0][:100]) for r in ranks
                if current.lower() in r[0].lower()][:25]

    @roles.command(name="show", description="Guild ranks, member counts and the Discord role each one gets")
    async def show(inter: dpy.Interaction):
        verified, ranks = await bot._db(bot._links.role_settings, bot.cfg.verified_role_id, bot.cfg.rank_roles)
        guild_ranks = await bot._db(bot._links.guild_ranks)
        lines = ["**Role for every linked guild member:** " + (f"<@&{verified}>" if verified else "none (/roles verified)")]
        lines.append("**Guild rank -> Discord role:**")
        for name, _, count in guild_ranks:
            lines.append(f"- {esc(name)} ({count} members): " + (f"<@&{ranks[name]}>" if name in ranks else "no role"))
        for name, rid in ranks.items():
            if name not in {g[0] for g in guild_ranks}:
                lines.append(f"- {esc(name)} (no member has this rank now): <@&{rid}>")
        if not guild_ranks:
            lines.append("- (no member list yet: it arrives with a collector's upload)")
        nick = await bot.setting_bool("nickname", bot.cfg.set_nickname)
        lines.append("Nicknames: " + ("set to the main character" if nick else "left alone") + " (/setup nickname)")
        await reply(inter, "\n".join(lines))

    @roles.command(name="verified", description="The role every member with a linked character in the guild gets")
    @app_commands.describe(role="e.g. @guild-member; leave empty to stop giving a role")
    async def verified(inter: dpy.Interaction, role: dpy.Role | None = None):
        await bot._db(bot._links.set_verified_role, role.id if role else None)
        await reply(inter, f"Linked guild members get {role.mention}." if role else "No role for linked members.")

    @roles.command(name="rank", description="The Discord role for one guild rank")
    @app_commands.describe(rank="Guild rank as in game", role="Discord role; leave empty to remove")
    @app_commands.autocomplete(rank=rank_names)
    async def rank(inter: dpy.Interaction, rank: str, role: dpy.Role | None = None):
        await bot._db(bot._links.set_rank_role, rank, role.id if role else None, bot.cfg.rank_roles)
        await reply(inter, f"Guild rank **{esc(rank)}** gets {role.mention}." if role
                    else f"Guild rank **{esc(rank)}** gets no role now.")

    @roles.command(name="sync", description="Apply the role settings to everyone who signed up, now")
    async def sync(inter: dpy.Interaction):
        if not inter.response.is_done():
            await inter.response.defer(ephemeral=True, thinking=True)
        users = await bot._db(bot._signup.users_with_record)
        for uid in users:
            await bot.sync_roles(uid)
        await inter.followup.send(f"Checked the roles of {len(users)} member(s).", ephemeral=True)

    bot.tree.add_command(roles)
