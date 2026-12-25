"""Who is on the Discord server, written down for the website: only people on the server get past its sign-in.
The site reads the table read-only (shared/schema.md); no table or no rows means "not known yet"."""

from __future__ import annotations

import logging
import time
from typing import TYPE_CHECKING

from ..store import Archive

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)

EVERY = 300   # joins and leaves are written at once; this catches what happened while the bot was away

_DDL = "CREATE TABLE IF NOT EXISTS server_members(user_id INTEGER PRIMARY KEY, since INTEGER NOT NULL);"


class OnServer:
    def __init__(self, archive: Archive, now=time.time):
        self.now = now
        self.db = archive.db
        self.db.executescript(_DDL)

    def replace(self, people: set[int]) -> int:
        """The whole list as Discord has it now; `since` stays for those already in it. Returns how many changed."""
        have = {r[0] for r in self.db.execute("SELECT user_id FROM server_members")}
        new, gone = sorted(people - have), sorted(have - people)
        if new or gone:
            at = int(self.now())
            with self.db:
                self.db.executemany("INSERT INTO server_members VALUES(?,?)", [(u, at) for u in new])
                self.db.executemany("DELETE FROM server_members WHERE user_id=?", [(u,) for u in gone])
        return len(new) + len(gone)

    def joined(self, user_id: int) -> None:
        with self.db:
            self.db.execute("INSERT OR IGNORE INTO server_members VALUES(?,?)", (user_id, int(self.now())))

    def left(self, user_id: int) -> None:
        with self.db:
            self.db.execute("DELETE FROM server_members WHERE user_id=?", (user_id,))


async def on_server_round(bot: "LedgerBot") -> None:
    """Every round of the post loop; does something every five minutes."""
    if time.monotonic() - bot._on_server_at < EVERY or not bot.cfg.server_id or not bot.intents.members:
        return
    server = bot.get_guild(bot.cfg.server_id)
    if server is None or not server.chunked:   # a half list would lock people out of the website
        return
    people = {m.id for m in server.members if not m.bot}
    if not people:
        return
    bot._on_server_at = time.monotonic()
    n = await bot._db(bot._on_server.replace, people)
    if n:
        log.info("people on the server: %d (%d changed)", len(people), n)
