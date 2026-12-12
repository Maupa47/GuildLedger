"""Title roles (docs/dev/archive/signup-instructions.md 4): class, language and interest roles. They carry no permission.

The bot makes one the first time it is needed (no permissions, no position: Discord puts it at the bottom) and
deletes one IT made that nobody has held for 7 days. A role an admin made by hand, or gave a permission later, is
used when the name fits but never deleted.
"""

from __future__ import annotations

import logging
import time
from typing import TYPE_CHECKING

import discord as dpy

from ..store import Archive
from .signup import CLASS_NAMES

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)

UNUSED_SECONDS = 7 * 86400
# The class colours of signup-instructions 4; a class that is not here gets no colour.
CLASS_COLOURS = {"Druid": 0xFF7C0A, "Hunter": 0xAAD372, "Mage": 0x3FC7EB, "Paladin": 0xF48CBA, "Priest": 0xFFFFFF,
                 "Rogue": 0xFFF468, "Shaman": 0x0070DD, "Warlock": 0x8788EE, "Warrior": 0xC69B6D}
CLASS_LABELS = set(CLASS_NAMES.values())
_POWERS = ("administrator", "manage_guild", "manage_roles", "manage_channels", "manage_messages", "manage_webhooks",
           "kick_members", "ban_members", "moderate_members", "view_audit_log")

_DDL = """
CREATE TABLE IF NOT EXISTS title_roles(role_id INTEGER PRIMARY KEY, label TEXT NOT NULL, unused_since INTEGER);
"""


class TitleRoles:
    """Which roles the bot made itself, and since when nobody holds them."""

    def __init__(self, archive: Archive, now=time.time):
        self.db, self.now = archive.db, now
        self.db.executescript(_DDL)

    def made(self, role_id: int, label: str) -> None:
        with self.db:
            self.db.execute("INSERT OR REPLACE INTO title_roles VALUES(?,?,NULL)", (role_id, label))

    def forget(self, role_id: int) -> None:
        with self.db:
            self.db.execute("DELETE FROM title_roles WHERE role_id=?", (role_id,))

    def all(self) -> list[int]:
        return [r[0] for r in self.db.execute("SELECT role_id FROM title_roles")]

    def check(self, role_id: int, holders: int) -> bool:
        """Note whether anyone holds the role now. True: unused for 7 days, delete it."""
        now = int(self.now())
        with self.db:
            if holders:
                self.db.execute("UPDATE title_roles SET unused_since=NULL WHERE role_id=?", (role_id,))
                return False
            self.db.execute("UPDATE title_roles SET unused_since=COALESCE(unused_since, ?) WHERE role_id=?",
                            (now, role_id))
        r = self.db.execute("SELECT unused_since FROM title_roles WHERE role_id=?", (role_id,)).fetchone()
        return bool(r) and now - r[0] >= UNUSED_SECONDS


def harmless(role) -> bool:
    """A role with moderator powers is never handed out as a title, whatever its name."""
    p = getattr(role, "permissions", None)
    return p is None or not any(getattr(p, x, False) for x in _POWERS)


async def class_role(bot: "LedgerBot", guild, label: str):
    """The role of a class: an existing one with that name, else a new one in the class colour."""
    role = dpy.utils.get(guild.roles, name=label)
    if role is not None:
        return role if harmless(role) else None
    kw = {"colour": dpy.Colour(CLASS_COLOURS[label])} if label in CLASS_COLOURS else {}
    role = await guild.create_role(name=label, permissions=dpy.Permissions.none(), mentionable=False,
                                   reason="GuildLedger: class of a member's main", **kw)
    await bot._db(bot._titles.made, role.id, label)
    return role


async def tidy(bot: "LedgerBot", guild) -> int:
    """The daily check: delete title roles the bot made and nobody has held for 7 days."""
    if not getattr(guild, "chunked", False):
        return 0   # without the whole member list every role would look unused
    n = 0
    for rid in await bot._db(bot._titles.all):
        role = guild.get_role(rid)
        if role is not None:
            if role.permissions.value or not await bot._db(bot._titles.check, rid, len(role.members)):
                continue
            try:
                await role.delete(reason="GuildLedger: title role unused for 7 days")
            except dpy.DiscordException as e:
                log.info("unused title role %s not deleted: %s", rid, e)
                continue
            n += 1
        await bot._db(bot._titles.forget, rid)   # deleted now, or by hand before
        await bot._db(bot._menus.forget_role, rid)
    return n
