"""The Discord side: read uploads from #gl-ingest, react, post on a timer. Outbound connections only.

Database work runs on two worker threads, each with its own connection to the archive (WAL, busy timeout):
- "archive" (`_db`): everything a member or officer waits for (commands, buttons, menus) and the short rounds;
- "background" (`_bg`): what may take long or wait on HTTP: processing uploads, the log posting rounds, the
  #gl-ops report. A slow webhook there can no longer hold up a command (signup-instructions 5.1).
The event loop itself never blocks.
"""

from __future__ import annotations

import asyncio
import logging
import sqlite3
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any, Callable

import time

import discord as dpy
from discord import app_commands
from .config import resolve_tz

from .collection import collectors, ingest, members
from .collection.ops import Ops
from .collection.post import make_loot_poster, make_poster, post_loot_once, post_once
from .community import (bank_ui, items, commands, common, counters, crafts_ui, directory_ui, instant_ui, onboarding_ui,
                        openweek_ui, raidmessages, raidping, raidpost_ui, raidrooms_ui, roles, rolemenus_ui, setup, signup_ui, titles)
from .community.bank import Board
from .community.crafts import CraftForum
from .community.directory import Directory
from .community.instant import Instant
from .community.link import Links
from .community.onboarding import Gate
from .community.onserver import OnServer, on_server_round
from .community.openweek import OpenWeek
from .community.raidmessages import Book as RaidBook
from .community.raidpost import Board as RaidBoard
from .community.raidrooms import Rooms as RaidRooms
from .community.raidweeks import Weeks as RaidWeeks
from .community.rolemenus import RoleMenus
from .community.settings import Settings
from .community.signup import Signup
from .community.titles import TitleRoles
from .config import BotConfig
from .store import Archive, Outcome

log = logging.getLogger(__name__)

OK, BAD = "✅", "❌"
NO_MENTIONS = dpy.AllowedMentions.none()


class LedgerBot(dpy.Client):
    def __init__(self, cfg: BotConfig, once: bool = False, members: bool = True):
        intents = dpy.Intents.none()
        intents.guilds = True
        intents.guild_messages = True
        intents.dm_messages = True     # a matching key sent to the bot as a private message (instant_ui.py)
        intents.message_content = True  # privileged: needed to read the upload messages
        intents.members = members       # privileged, optional (__main__): who leaves, which roles are unused (sign-up)
        intents.voice_states = True     # is anybody still in a raid's voice room before it goes
        super().__init__(intents=intents, allowed_mentions=NO_MENTIONS)
        self.cfg = cfg
        self.once = once  # "backfill" command: catch up, post, exit
        self._pool = ThreadPoolExecutor(max_workers=1, thread_name_prefix="archive")
        self._bg_pool = ThreadPoolExecutor(max_workers=1, thread_name_prefix="background")
        self._archive: Archive | None = None
        self._bg_archive: Archive | None = None  # the background thread's own connection
        self._member_names: list[str] = []  # current guild members, for autocomplete without a database call
        self._poster = None
        self._loot_poster = None
        self._ops: Ops | None = None
        self._member_uploads: members.MemberUploads | None = None
        self._links: Links | None = None
        self._instant: Instant | None = None
        self._collectors: collectors.Registry | None = None
        self._settings: Settings | None = None
        self._gate: Gate | None = None
        self._signup: Signup | None = None
        self._titles: TitleRoles | None = None
        self._menus: RoleMenus | None = None
        self._directory: Directory | None = None
        self._crafts: CraftForum | None = None
        self._bank: Board | None = None
        self._raids: RaidBoard | None = None
        self._weeks: RaidWeeks | None = None
        self._rooms: RaidRooms | None = None
        self._raid_book: RaidBook | None = None
        self._command_ids: dict[str, int] = {}      # slash command -> its id, to show it as something to click
        self._rooms_absent: dict[int, float] = {}   # raiders who are not on the server, when looked for last
        self._week: OpenWeek | None = None
        self._on_server: OnServer | None = None
        self._owner_nick_logged: set[int] = set()
        self._menu_refusal_logged = False
        self._directory_at = 0.0
        self._crafts_at = 0.0
        self._bank_at = 0.0
        self._raids_at = 0.0
        self._counters_at = 0.0
        self._week_at = float("-inf")
        self._on_server_at = float("-inf")
        self._hooks: dict[int, str] = dict(cfg.collectors)  # webhook ID -> collector name (config + registry)
        self.tree = app_commands.CommandTree(self)
        self._roles_at = 0.0
        self._daily_at: float | None = None
        self._post_task: asyncio.Task | None = None
        self._backfilling = asyncio.Lock()
        self._missed = False  # a live upload arrived during a backfill: run it once more

    async def _db(self, fn: Callable[..., Any], *args: Any) -> Any:
        return await asyncio.get_running_loop().run_in_executor(self._pool, fn, *args)

    async def _bg(self, fn: Callable[..., Any], *args: Any) -> Any:
        return await asyncio.get_running_loop().run_in_executor(self._bg_pool, fn, *args)

    async def refresh_names(self) -> None:
        """The member names autocomplete offers, kept in memory; after each processed upload."""
        if self._links is not None:
            self._member_names = await self._db(self._links.member_names)

    async def setup_hook(self) -> None:
        def open_archive():
            self._archive = Archive(self.cfg.db_path)
            self._archive.db.execute("PRAGMA busy_timeout=15000")  # the other thread may be writing
            self._links = Links(self._archive)
            self._instant = Instant(self._links)
            self._collectors = collectors.Registry(self._archive)
            self._settings = Settings(self._archive)
            self._settings.load_all()
            self._gate = Gate(self._archive)
            self._signup = Signup(self._archive)
            self._titles = TitleRoles(self._archive)
            self._menus = RoleMenus(self._archive)
            self._directory = Directory(self._archive)
            self._crafts = CraftForum(self._archive)
            self._bank = Board(self._archive)
            self._raids = RaidBoard(self._archive, resolve_tz(self.cfg.timezone))
            # the website keeps its data beside the archive (web/deploy/web.example.toml `web_db`)
            self._weeks = RaidWeeks(self._archive, resolve_tz(self.cfg.timezone), Path(self.cfg.db_path).with_name("web.db"))
            self._rooms, self._raid_book = RaidRooms(self._archive), RaidBook(self._archive)
            self._week = OpenWeek(self._archive)
            self._on_server = OnServer(self._archive)

        def open_background():
            from .archive import discord as gl_discord
            self._bg_archive = Archive(self.cfg.db_path)
            self._bg_archive.db.execute("PRAGMA busy_timeout=15000")
            self._poster = make_poster(self._bg_archive, self.cfg)
            self._loot_poster = make_loot_poster(self._bg_archive, self.cfg)
            self._member_uploads = members.MemberUploads(self._bg_archive.db, Path(self.cfg.db_path).with_name("web.db"))
            hook = gl_discord.Webhook(self.cfg.ops_webhook, "ops") if self.cfg.ops_webhook else None
            self._ops = Ops(self._bg_archive, hook, self.cfg.timezone, self.cfg.report_hour,
                            self.cfg.alert_after_hours)
        await self._db(open_archive)   # first: it creates the community tables
        await self._bg(open_background)
        await self.refresh_names()
        await self.refresh_collectors()
        commands.register(self)
        collectors.register(self)
        setup.register_setup(self)
        crafts_ui.register_crafts(self)
        bank_ui.register_bank(self)
        items.register_items(self)
        raidping.register_raidping(self)
        common.defer_all(self.tree)   # every command says "thinking" before its first database call
        self.add_dynamic_items(commands.LinkButton, collectors.PackageButton, collectors.PanelButton, onboarding_ui.VerifyButton,
                               onboarding_ui.PickButton, onboarding_ui.CodeButton, instant_ui.KeyButton, rolemenus_ui.RoleSelect,
                               raidmessages.RaidButton, signup_ui.SignupButton, signup_ui.Menu, signup_ui.PendingButton)
        if not self.once:
            try:
                if self.cfg.server_id:
                    server = dpy.Object(id=self.cfg.server_id)
                    self.tree.copy_global_to(guild=server)
                    made = await self.tree.sync(guild=server)
                else:
                    made = await self.tree.sync()
                self._command_ids = {c.name: c.id for c in made or () if c.type is dpy.AppCommandType.chat_input}
            except dpy.DiscordException as e:
                log.error("could not register slash commands (re-invite the bot with the applications.commands"
                          " scope?): %s", e)

    async def refresh_collectors(self) -> None:
        """Allowed upload webhooks: the config file's plus those made with /collector invite."""
        registered = await self._db(self._collectors.names)
        self._hooks = {**registered, **self.cfg.collectors}

    async def _welcome_collector(self, webhook_id: int) -> None:
        """The first accepted upload of a collector set up through the bot: tell the admin it works."""
        c = await self._db(self._collectors.first_upload, webhook_id)
        if c is None:
            return
        text = f"✅ <@{c.user_id}>'s collector (**{dpy.utils.escape_markdown(c.name)}**) is connected: first upload received."
        log.info("collector %s: first upload received", c.name)
        try:
            channel = self.get_channel(c.channel_id) if c.channel_id else None
            if channel is not None:
                await channel.send(text, allowed_mentions=NO_MENTIONS)
                return
        except dpy.DiscordException as e:
            log.info("could not announce collector %s in the invitation channel: %s", c.name, e)
        await self._bg(self._ops.send, f"✅ Collector {c.name} is connected: first upload received.")

    async def on_ready(self) -> None:
        log.info("connected as %s; ingest channel %s; %d collector webhook(s)",
                 self.user, self.cfg.ingest_channel_id, len(self._hooks))
        await self.backfill()  # every (re)connect: whatever arrived while the bot was away
        if self.once:
            await self._bg(post_once, self._bg_archive, self.cfg, self._poster)
            await self._bg(post_loot_once, self._bg_archive, self.cfg, self._loot_poster)
            await self.close()
            return
        if self._post_task is None:
            self._post_task = asyncio.create_task(self._post_loop())

    async def _post_loop(self) -> None:
        while not self.is_closed():
            try:
                await self._member_round()
                await self._bg(post_once, self._bg_archive, self.cfg, self._poster)
                await self._bg(post_loot_once, self._bg_archive, self.cfg, self._loot_poster)
                await self._bg(self._ops.tick)
                await self._link_round()
                await on_server_round(self)
                await openweek_ui.week_round(self)
                await self._directory_round()
                await self._crafts_round()
                await self._bank_round()
                await self._raids_round()
                await counters.counters_round(self)
                await raidrooms_ui.rooms_round(self)
            except Exception:  # noqa: BLE001 - keep the loop alive; the next round retries
                log.exception("posting round failed")
            await asyncio.sleep(self.cfg.post_every)

    async def _member_round(self) -> None:
        """What members' companions sent through the website (collection/members.py). Trouble there stops nothing else."""
        try:
            await self._bg(self._member_uploads.run)
        except sqlite3.Error as e:
            log.warning("members' uploads: %s", e)

    async def _link_round(self) -> None:
        """New link requests -> confirmations -> a DM with Confirm / Not me; hourly role sync."""
        if self._links is None:
            return
        await self._db(self._links.process)
        for line in self._links.log:
            log.info(line)
        self._links.log.clear()
        for c in await self._db(self._links.to_notify):
            delivered = False
            try:
                user = self.get_user(c.discord_user_id) or await self.fetch_user(c.discord_user_id)
                await user.send(commands.confirm_text(c.name, c.kind), view=commands.confirm_view(c.id),
                                allowed_mentions=NO_MENTIONS)
                delivered = True
            except dpy.DiscordException as e:
                log.info("link confirmation for %s: DM not possible (%s); /link shows it", c.discord_user_id, e)
            await self._db(self._links.mark_notified, c.id, delivered)
        for nid, uid, text in await self._db(self._links.notices_to_send):  # why a code did nothing
            delivered = False
            try:
                user = self.get_user(uid) or await self.fetch_user(uid)
                await user.send(text, allowed_mentions=NO_MENTIONS)
                delivered = True
            except dpy.DiscordException as e:
                log.info("link notice for %s: DM not possible (%s); /link shows it", uid, e)
            await self._db(self._links.mark_notice, nid, delivered)
        if time.monotonic() - self._roles_at > 3600:
            self._roles_at = time.monotonic()
            for uid in await self._db(self._signup.users_with_record):
                await self.sync_roles(uid)
        if self._daily_at is None or time.monotonic() - self._daily_at > 86400:
            self._daily_at = time.monotonic()
            on = await self.setting_bool("signup.on", False)
            if on:
                await roles.release_left(self)
            server = self.get_guild(self.cfg.server_id) if on and self.intents.members and self.cfg.server_id else None
            n = await titles.tidy(self, server) if server is not None else 0
            if n:
                log.info("title roles: %d unused role(s) deleted", n)

    async def on_member_join(self, member: dpy.Member) -> None:
        if member.guild.id == self.cfg.server_id and self._signup is not None:
            if not member.bot:
                await self._db(self._on_server.joined, member.id)
            await self.sync_roles(member.id)   # someone who came back gets their roles again

    async def on_raw_member_remove(self, payload: dpy.RawMemberRemoveEvent) -> None:
        if payload.guild_id == self.cfg.server_id and self._signup is not None:
            await self._db(self._on_server.left, payload.user.id)
            if await self.setting_bool("signup.on", False) and await self._db(self._signup.has_record, payload.user.id):
                await self._db(self._signup.left_server, payload.user.id)

    async def _directory_round(self) -> None:
        """Character forum (D3): every 10 minutes, at most 10 writes."""
        if time.monotonic() - self._directory_at < 600:
            return
        self._directory_at = time.monotonic()
        n = await directory_ui.directory_round(self)
        if n:
            log.info("directory: %d forum write(s)", n)

    async def _crafts_round(self) -> None:
        """Profession forum (D4): every 10 minutes, at most 10 writes."""
        if time.monotonic() - self._crafts_at < 600:
            return
        self._crafts_at = time.monotonic()
        n = await crafts_ui.crafts_round(self)
        if n:
            log.info("professions: %d forum write(s)", n)

    async def _bank_round(self) -> None:
        """Guild bank (D5): every 5 minutes, the tab messages edited in place and new ledger lines."""
        if time.monotonic() - self._bank_at < 300:
            return
        self._bank_at = time.monotonic()
        n = await bank_ui.bank_round(self)
        if n:
            log.info("bank: %d write(s)", n)

    async def _raids_round(self) -> None:
        """Published raids (admin, 2026-12-15): every 2 minutes, one message per week, and what changed."""
        if time.monotonic() - self._raids_at < 120:
            return
        self._raids_at = time.monotonic()
        n = await raidpost_ui.raids_round(self)
        if n:
            log.info("raids: %d write(s)", n)

    async def ops_line(self, text: str) -> None:
        """One line to #gl-ops when configured (never raises)."""
        if self._ops is None:
            return
        try:
            await self._bg(self._ops.send, text)
        except Exception as e:  # noqa: BLE001
            log.info("ops line not sent: %s", e)

    async def sync_roles(self, user_id: int) -> str | None:
        return await roles.sync_roles(self, user_id)

    async def setting(self, key: str, default: Any = None) -> Any:
        if self._settings is None:
            return default
        return await self._db(self._settings.get, key, default)

    async def setting_bool(self, key: str, default: bool = False) -> bool:
        if self._settings is None:
            return default
        return await self._db(self._settings.get_bool, key, default)

    async def backfill(self) -> None:
        async with self._backfilling:
            channel = self.get_channel(self.cfg.ingest_channel_id)
            if channel is None:
                try:
                    channel = await self.fetch_channel(self.cfg.ingest_channel_id)
                except dpy.DiscordException as e:
                    log.error("cannot open the ingest channel %s: %s", self.cfg.ingest_channel_id, e)
                    return
            n = 0
            while True:
                self._missed = False
                last = await self._db(self._archive.last_ingest_id)
                after = dpy.Object(id=last) if last else None
                async for msg in channel.history(limit=None, after=after, oldest_first=True):
                    await self.handle(msg)
                    n += 1
                if not self._missed:
                    break
            if n:
                log.info("backfill: looked at %d message(s) in the ingest channel", n)

    async def on_message(self, msg: dpy.Message) -> None:
        if msg.channel.id != self.cfg.ingest_channel_id:
            if isinstance(msg.channel, dpy.DMChannel):
                await instant_ui.private_message(self, msg)
            return
        if self._backfilling.locked():
            # Processing it now could move "last processed" past older messages the backfill has
            # not reached yet; the backfill picks it up in order instead.
            self._missed = True
            return
        await self.handle(msg)

    async def handle(self, msg: dpy.Message) -> None:
        collector = self._hooks.get(msg.webhook_id) if msg.webhook_id else None
        if collector is None:
            return  # not a collector's webhook (config file or /collector invite): ignored (CLAUDE.md 7.1)
        data = None
        if len(msg.attachments) == 1 and msg.attachments[0].size <= ingest.MAX_ATTACHMENT:
            try:
                data = await msg.attachments[0].read()
            except dpy.DiscordException as e:
                log.warning("upload %s from %s: download failed (%s); will retry on next backfill",
                            msg.id, collector, e)
                return
        out: Outcome = await self._bg(self._bg_archive.process_upload, msg.id, collector, msg.content, data)
        if out.status == "seen":
            return
        try:
            if out.status == "ok":
                log.info("upload %s from %s: %s%s", msg.id, collector, out.result.summary(),
                         f"; {out.loot_result.summary()}" if out.loot_result and out.loot_result.changed else "")
                await self.refresh_names()
                await msg.add_reaction(OK)
                await signup_ui.after_upload(self)
                if msg.webhook_id not in self.cfg.collectors:
                    await self._welcome_collector(msg.webhook_id)
            else:
                log.warning("upload %s from %s rejected: %s", msg.id, collector, out.reason)
                await self._bg(self._ops.send, f"❌ Upload from {collector} rejected: {out.reason}")
                await msg.add_reaction(BAD)
                await msg.reply(f"rejected: {out.reason}", mention_author=False, allowed_mentions=NO_MENTIONS)
        except dpy.DiscordException as e:
            log.warning("could not react to upload %s: %s", msg.id, e)

    async def close(self) -> None:
        if self._post_task:
            self._post_task.cancel()
        await super().close()
        if self._archive is not None:
            await self._db(self._archive.close)
        if self._bg_archive is not None:
            await self._bg(self._bg_archive.close)
        self._pool.shutdown(wait=True)
        self._bg_pool.shutdown(wait=True)
