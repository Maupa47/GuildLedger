"""Discord side of the raid channels (raidrooms.py): makes, updates and removes them, and /setup raidrooms.

It deletes only channels and roles whose ids it wrote down when it made them. A raid channel somebody deletes by hand is
not made again.
"""

from __future__ import annotations

import asyncio
import json
import logging
import time
from typing import TYPE_CHECKING, Literal

import discord as dpy
from discord import app_commands

from . import raidping, raidrooms
from .bank import Board
from .common import NO_MENTIONS, reply
from .raidmessages import answer_view, messages_round, usual_start
from .raidrooms import Room, changes, preview_text, rooms_of, unlinked
from .raidweeks import mkey, names

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)

PEOPLE_PER_ROUND = 15         # roles given or taken; a round is 30 s
ROOMS_PER_ROUND = 3
CATEGORY_FULL = 47            # Discord allows 50 channels in a group
ABSENT = 3600                 # somebody who is not on the server: looked for again after this long
REASON = "GuildLedger: raid channels"
TEXT = ("view_channel", "send_messages", "read_message_history", "add_reactions", "attach_files", "embed_links", "use_application_commands")
VOICE = ("view_channel", "connect", "speak", "stream", "use_voice_activation")
OWN = ("view_channel", "send_messages", "read_message_history", "connect", "manage_channels", "manage_messages", "pin_messages")
NEEDED = ("view_channel", "send_messages", "read_message_history", "connect", "speak", "manage_channels", "manage_roles")


def overwrites(server: dpy.Guild, category: dpy.CategoryChannel, role: dpy.Role, officers: dpy.Role, wanted: tuple[str, ...]) -> dict:
    """Nobody but the raid's role, the officers and the bot. A bot can only pass on rights it has itself."""
    have = category.permissions_for(server.me)

    def allow(keys):
        return dpy.PermissionOverwrite(**{k: True for k in keys if getattr(have, k, False)})
    return {server.default_role: dpy.PermissionOverwrite(view_channel=False), role: allow(wanted), officers: allow(wanted),
            server.me: allow(OWN)}


def problems(server: dpy.Guild, category: dpy.CategoryChannel | None, officers: dpy.Role | None) -> list[str]:
    why = []
    if category is None:
        why.append("name the channel group: `category:`")
    if officers is None:
        why.append("name the officers' role: `officers:`")
    if category is not None:
        have = category.permissions_for(server.me)
        missing = [k.replace("_", " ").title() for k in NEEDED if not getattr(have, k, False)]
        if missing:
            why.append(f"give me in **{category.name}** (Edit Category → Permissions → my role): {', '.join(missing)}")
        if len(category.channels) >= CATEGORY_FULL:
            why.append(f"**{category.name}** is full: Discord allows 50 channels in a group")
    return why


async def _tell_officers(bot: "LedgerBot", key: str, text: str) -> None:
    """Once per key."""
    if await bot._db(bot._rooms.told, key) is None:
        from .signup_ui import officers
        await bot._db(bot._rooms.tell, key)
        await officers(bot, text)


async def _find(server: dpy.Guild, cid: int | None):
    """The channel, or None when it is really gone (a cache that does not know it yet is no proof)."""
    if not cid:
        return None
    ch = server.get_channel(cid)
    if ch is None:
        try:
            ch = await server.fetch_channel(cid)
        except dpy.NotFound:
            return None
    return ch


# ------------------------------------------------------------------------------- the round

async def rooms_round(bot: "LedgerBot") -> int:
    """Every round of the post loop (30 s): the raid channels, then the private messages."""
    server = bot.get_guild(bot.cfg.server_id) if bot.cfg.server_id else None
    if server is None or getattr(server, "unavailable", False):
        return 0
    mode, done = await bot.setting("raidrooms.mode", "off"), 0
    if mode in ("preview", "one", "on"):
        nights = await bot._db(bot._weeks.nights, await usual_start(bot))
        who = await bot._db(bot._weeks.accounts)
        rooms = rooms_of(nights, bot._weeks.tz)
        if mode == "preview":
            await _preview(bot, rooms, who)
        else:
            if mode == "one":
                only = await bot.setting("raidrooms.only")
                rooms = {k: r for k, r in rooms.items() if k == only}
            done += await _work(bot, server, rooms, set(nights), who, all_raids=mode == "on")
    done += await _tidy(bot, server)
    return done + await messages_round(bot)


async def _preview(bot: "LedgerBot", rooms: dict[str, Room], who: dict[str, int]) -> None:
    from .signup_ui import officers
    now, by_week = bot._weeks.now(), {}
    for r in rooms.values():
        if any(n.start > now for n in r.nights):
            by_week.setdefault(r.first.week, []).append(r)
    for week, rows in by_week.items():
        h = Board.digest([json.dumps([[r.text_name, r.snap()] for r in rows], sort_keys=True)])
        if await bot._db(bot._rooms.told, f"preview:{week}") != h:
            await bot._db(bot._rooms.tell, f"preview:{week}", h)
            await officers(bot, preview_text(rows, who))


async def _work(bot: "LedgerBot", server: dpy.Guild, rooms: dict[str, Room], weeks: set[int], who: dict[str, int], all_raids: bool) -> int:
    category = server.get_channel(int(await bot.setting("raidrooms.category", 0) or 0))
    officers = server.get_role(int(await bot.setting("raidrooms.officers", 0) or 0))
    now, done, made, people = bot._weeks.now(), 0, 0, [PEOPLE_PER_ROUND]
    why = problems(server, category, officers)
    if why:
        day = int(now // 86400)
        await _tell_officers(bot, f"problem:{day}", "⚠️ **I cannot make or update the raid channels.** Please:\n" + "\n".join(f"- {w}" for w in why))
        return 0
    known = {r["root"]: r for r in await bot._db(bot._rooms.rows)}
    for root, room in rooms.items():
        row = known.get(root)
        if row is None:
            if made >= ROOMS_PER_ROUND or not any(n.start > now for n in room.nights) or await bot._db(bot._rooms.row, root):
                continue       # full, over, or closed for good
            row, made = await bot._db(bot._rooms.open, room), made + 1
        try:
            done += await _update(bot, server, category, officers, room, row, who, people)
        except (dpy.DiscordException, asyncio.TimeoutError) as e:
            log.error("raid channel of %s: %s", root, e)
            await _tell_officers(bot, f"refused:{root}:{int(now // 86400)}",
                                 f"⚠️ Discord refused something for **{room.label}**: {e}. I try again every minute.")
    if all_raids:
        for root, row in known.items():
            if root not in rooms and row["week"] in weeks and not row["gone"] and row["until"] > now + raidrooms.KEEP:
                await _cancelled(bot, server, row, now)
    await _not_linked(bot, rooms, who, now)
    return done


async def _update(bot, server, category, officers, room: Room, row: dict, who: dict[str, int], people: list[int]) -> int:
    rooms, root, now, done = bot._rooms, room.root, bot._weeks.now(), 0
    if row["gone"]:
        await bot._db(lambda: rooms.put(root, gone=None))
    if row["until"] != room.until:
        await bot._db(lambda: rooms.put(root, until=room.until))
    # the role, then the text channel; each is written down before the next step
    role = server.get_role(row["role_id"]) if row["role_id"] else None
    if role is None:
        role = await server.create_role(name=room.role_name, permissions=dpy.Permissions.none(), mentionable=True, reason=REASON)
        await bot._db(lambda: rooms.put(root, role_id=role.id))
        for uid in await bot._db(rooms.access, root):       # a role deleted by hand: everybody gets the new one
            await bot._db(rooms.took, root, uid)
    if not row["text_id"]:
        ch = await server.create_text_channel(room.text_name, category=category, reason=REASON,
                                              overwrites=overwrites(server, category, role, officers, TEXT))
        await bot._db(lambda: rooms.put(root, text_id=ch.id, name=room.text_name))
        done += 1
    else:
        ch = await _find(server, row["text_id"])
        if ch is None:
            log.info("raid channel of %s was deleted by hand: closed", root)
            await _remove(bot, server, row)
            return 1
        if row["name"] != room.text_name:       # another day or number; Discord allows two new names in ten minutes
            await bot._db(lambda: rooms.put(root, name=room.text_name))
            await asyncio.wait_for(ch.edit(name=room.text_name, reason=REASON), 20)
            await role.edit(name=room.role_name, reason=REASON)
            voice = await _find(server, row["voice_id"])
            if voice is not None:
                await asyncio.wait_for(voice.edit(name=room.voice_name, reason=REASON), 20)
    # what changed, then the post at the top
    old, new = json.loads(row["snap"]), room.snap()
    if old != new:
        await bot._db(lambda: rooms.put(root, snap=json.dumps(new)))
        news = changes(old, room, now)
        if news and row["text_id"]:
            await ch.send("\n".join(news)[:1990], allowed_mentions=NO_MENTIONS)
            done += 1
    done += await _post(bot, ch, room, row, now)
    done += await _people(bot, server, room, role, who, people)
    done += await _voice(bot, server, category, officers, role, room, row, ch, now)
    return done


async def _post(bot, ch, room: Room, row: dict, now: float) -> int:
    texts = [*room.text(), raidping.note(getattr(bot, "_command_ids", {}))]
    view = answer_view(room.nights, now) if await bot._db(bot._weeks.can_answer) else None
    h = Board.digest([*texts, str(len(view.children) if view else 0)])
    if h == row["hash"]:
        return 0
    ids = json.loads(row["message_ids"])
    for i, text in enumerate(texts):
        kw = {"view": view} if i == 0 else {}
        if i < len(ids):
            try:
                await ch.get_partial_message(ids[i]).edit(content=text, allowed_mentions=NO_MENTIONS, **kw)
                continue
            except dpy.NotFound:
                pass
        msg = await ch.send(text, allowed_mentions=NO_MENTIONS, **({} if view is None else kw))
        ids[i:i + 1] = [msg.id]
        if i == 0:
            try:
                await msg.pin(reason=REASON)
            except dpy.DiscordException as e:
                log.info("raid channel of %s: cannot pin (Pin Messages): %s", room.root, e)
    for extra in ids[len(texts):]:
        try:
            await ch.get_partial_message(extra).delete()
        except dpy.DiscordException:
            pass
    await bot._db(lambda: bot._rooms.put(room.root, message_ids=json.dumps(ids[:len(texts)]), hash=h))
    return 1


async def _people(bot, server, room: Room, role, who: dict[str, int], left: list[int]) -> int:
    """The role for whoever holds a seat. Taken only from those the bot gave it to."""
    want = {who[mkey(k)] for k in room.coming() if mkey(k) in who}
    have, done = await bot._db(bot._rooms.access, room.root), 0
    for uid in sorted(want ^ have):
        if left[0] <= 0:
            break
        give = uid in want
        if give and time.monotonic() - bot._rooms_absent.get(uid, float("-inf")) < ABSENT:
            continue
        left[0] -= 1
        try:
            member = server.get_member(uid) or await server.fetch_member(uid)
            await (member.add_roles if give else member.remove_roles)(role, reason=REASON)
        except dpy.NotFound:                       # not on the server
            if give:
                bot._rooms_absent[uid] = time.monotonic()
                continue
        await bot._db(bot._rooms.gave if give else bot._rooms.took, room.root, uid)
        done += 1
    return done


async def _voice(bot, server, category, officers, role, room: Room, row: dict, ch, now: float) -> int:
    """Opened and said once per night; a second night uses the room of the first one."""
    n = room.voice_night(now)
    if n is None or now >= n.end:
        return 0
    key = f"voice:{n.id}:{n.start}"
    if await bot._db(bot._rooms.told, key) is not None:
        return 0
    voice = await _find(server, row["voice_id"])
    if voice is None:
        voice = await server.create_voice_channel(room.voice_name, category=category, reason=REASON,
                                                  overwrites=overwrites(server, category, role, officers, VOICE))
        await bot._db(lambda: bot._rooms.put(room.root, voice_id=voice.id))
    elif not n.second:                          # another time while the room is open: "New time" says it
        await bot._db(bot._rooms.tell, key)
        return 0
    await bot._db(bot._rooms.tell, key)
    starts = "starts" if n.start > now else "started"
    await ch.send(f"{role.mention} **{n.title}** {starts} <t:{n.start}:R>. The voice room is open: <#{voice.id}>",
                  allowed_mentions=dpy.AllowedMentions(roles=[role]))
    return 1


async def _cancelled(bot, server, row: dict, now: float) -> None:
    """The officers took the raid out of the week: said once, and the channel goes two days later."""
    await bot._db(lambda: bot._rooms.put(row["root"], gone=int(now), until=int(now) + raidrooms.KEEP))
    ch = await _find(server, row["text_id"])
    if ch is not None:
        try:
            await ch.send(f"📅 **This raid is cancelled.** This channel is deleted <t:{int(now) + raidrooms.KEEP}:R>.", allowed_mentions=NO_MENTIONS)
        except dpy.DiscordException as e:
            log.info("raid channel of %s: %s", row["root"], e)


async def _not_linked(bot, rooms: dict[str, Room], who: dict[str, int], now: float) -> None:
    """The officers hear once per week and name who cannot be let in."""
    weeks: dict[int, list[Room]] = {}
    for r in rooms.values():
        if any(n.start > now for n in r.nights):
            weeks.setdefault(r.first.week, []).append(r)
    for week, rows in weeks.items():
        missing, key = unlinked(rows, who), f"unlinked:{week}"
        had = await bot._db(bot._rooms.told, key)
        new = missing - set(json.loads(had) if had else ())
        if new:
            from .signup_ui import officers
            await bot._db(bot._rooms.tell, key, json.dumps(sorted(missing | set(json.loads(had) if had else ()))))
            await officers(bot, f"🔗 These raiders have a seat but no linked Discord account, so I cannot let them into their raid"
                                f" channel ({len(new)}): {names(new)}. Linking opens it by itself; for a guest, give the raid's role by hand.")


async def _tidy(bot: "LedgerBot", server: dpy.Guild) -> int:
    """Voice rooms two hours after the last night, everything two days after. Also while the switch is off."""
    now, done = bot._weeks.now(), 0
    for row in await bot._db(bot._rooms.rows):
        try:
            if now >= row["until"]:
                await _remove(bot, server, row)
                done += 1
            elif row["voice_id"]:
                nights = json.loads(row["snap"]).values()
                # one room from the first night to the last; with people in it, it is never taken away
                if row["gone"] or not nights or not (min(n["start"] for n in nights) - raidrooms.VOICE_BEFORE <= now
                                                     < max(n["end"] for n in nights) + raidrooms.VOICE_AFTER):
                    voice = await _find(server, row["voice_id"])
                    if voice is None or not voice.members:
                        if voice is not None:
                            await voice.delete(reason=REASON)
                        await bot._db(lambda r=row: bot._rooms.put(r["root"], voice_id=None))
                        done += 1
        except dpy.DiscordException as e:
            log.error("raid channel of %s cannot be removed: %s", row["root"], e)
            await _tell_officers(bot, f"remove:{row['root']}:{int(now // 86400)}", f"⚠️ I cannot remove an old raid channel (<#{row['text_id']}>): {e}")
    return done


async def _remove(bot: "LedgerBot", server: dpy.Guild, row: dict) -> None:
    """Exactly the ids this bot wrote down when it made them."""
    for cid in (row["voice_id"], row["text_id"]):
        ch = await _find(server, cid)
        if ch is not None:
            await ch.delete(reason=REASON)
    role = server.get_role(row["role_id"]) if row["role_id"] else None
    if role is not None:
        try:
            await role.delete(reason=REASON)
        except dpy.NotFound:
            pass
    await bot._db(bot._rooms.close, row["root"])


# ------------------------------------------------------------------------------- /setup raidrooms

MODES = {"off": "off", "preview": "preview", "one raid": "one", "on": "on"}


def register_raidrooms(bot: "LedgerBot", setup: app_commands.Group) -> None:
    async def save(key, value):
        await bot._db(bot._settings.set, "raidrooms." + key, value)

    @setup.command(name="raidrooms", description="A text channel, a voice room and a role per published raid, and raid messages")
    @app_commands.describe(category="The channel group the raid channels go into",
                           officers="The role that sees every raid channel",
                           state="preview: only tell the officers what I would make; one raid: a test; on: every published raid",
                           raid="For `one raid`: its number in the next published week with raids ahead",
                           messages="Private messages with the answer buttons: off, only to you (a test), or on for everybody")
    async def raidrooms_cmd(inter: dpy.Interaction, category: dpy.CategoryChannel | None = None, officers: dpy.Role | None = None,
                            state: Literal["off", "preview", "one raid", "on"] | None = None, raid: app_commands.Range[int, 1, 30] | None = None,
                            messages: Literal["off", "me", "on"] | None = None):
        server, out = inter.guild, []
        if category is not None:
            await save("category", category.id)
        if officers is not None:
            if officers.is_default():
                await reply(inter, "That is everybody. Name the officers' role.")
                return
            await save("officers", officers.id)
        cat = server.get_channel(int(await bot.setting("raidrooms.category", 0) or 0))
        role = server.get_role(int(await bot.setting("raidrooms.officers", 0) or 0))
        why = problems(server, cat, role)
        if state is not None:
            if state in ("one raid", "on") and why:
                out.append("**The switch stays where it is.** First:\n" + "\n".join(f"- {w}" for w in why))
            elif state == "one raid":
                room = await _pick(bot, raid)
                if room is None:
                    out.append("I know no raid ahead with that number. Name it with `raid:`, as in the preview.")
                else:
                    await save("only", room.root)
                    await save("mode", "one")
                    out.append(f"Test with **{room.label}**, <t:{room.first.start}:F>: its channel appears within a minute.")
            else:
                await save("mode", MODES[state])
                if state == "preview":
                    await bot._db(bot._rooms.forget, "preview:")
        if messages is not None:
            await save("messages_to", inter.user.id if messages == "me" else None)
            await save("messages", messages)
        mode = await bot.setting("raidrooms.mode", "off")
        out.append({"off": "Raid channels: **off**. Channels that exist are no longer updated, but still removed after their raid.",
                    "preview": "Raid channels: **preview**. The officers' channel gets a list of what I would make; nothing is made.",
                    "one": "Raid channels: **one raid**, as a test.",
                    "on": "Raid channels: **on** for every published raid."}[mode])
        out.append(f"Group: {cat.name if cat else 'not set'}; officers: {role.mention if role else 'not set'}.")
        out.append({"off": "Private messages: **off**.", "me": f"Private messages: **only to <@{await bot.setting('raidrooms.messages_to')}>**.",
                    "on": "Private messages: **on** for every seated raider with a linked character."}[await bot.setting("raidrooms.messages", "off")])
        if not await bot._db(bot._weeks.can_answer):
            out.append("**No answer buttons:** I do not find the website's data (`web.db`) beside my archive.")
        elif not await bot._db(bot._weeks.answers_reach_game):
            out.append("**Careful:** answers do not reach the game until the website's switch *Send website raid plans into the game* is on"
                       " (website > Admin).")
        if state not in ("one raid", "on") and why:
            out.append("Before it can be switched on:\n" + "\n".join(f"- {w}" for w in why))
        await reply(inter, "\n".join(out))


async def _pick(bot: "LedgerBot", number: int | None) -> Room | None:
    if number is None:
        return None
    now = bot._weeks.now()
    rooms = rooms_of(await bot._db(bot._weeks.nights, await usual_start(bot)), bot._weeks.tz)
    return next((r for r in sorted(rooms.values(), key=lambda r: r.first.start) if r.first.number == number and r.first.start > now), None)
