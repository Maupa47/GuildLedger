"""Instant link (0.16.0, admin 2026-12-29): the matching key from the game links a character at once.

`/gl link CODE` in game answers with a matching key: the first 8 letters of SHA-256(weekly guild key, code, character
name) (addon/GuildLedger/Key.lua). The weekly guild key is made by a collector's addon, travels to members on the hidden
guild channel and to the bot with an upload (`link_rows`, kind `key`). Whoever has a right key was in the guild with the
addon. That does not prove whose character it is, so an instant link

- never takes a character that is linked already,
- never links an officer's character (ranks 0 to 3) or one whose rank is unknown,
- gives way when the character's own game sends a code of somebody else (link.py, `_process_code` and `answer`).

Pure database logic, no Discord (that is instant_ui.py).
"""

from __future__ import annotations

import hashlib
import re
from dataclasses import dataclass

from .link import ALPHABET, CODE_TTL, INSTANT, Links

KEY_LIFE = 28 * 86400       # a guild key counts this long (the addon drops it at the same age)
KEYS_MAX = 40               # the newest guild keys tried
MAX_TRIES = 3               # wrong keys, then the user's open codes are void
OFFICER_RANK = 3
KEY = re.compile(r"^[%s]{8}$" % ALPHABET)

_DDL = """
CREATE TABLE IF NOT EXISTS link_tries(code TEXT PRIMARY KEY, tries INTEGER NOT NULL);
"""


@dataclass
class Answer:
    ok: bool
    text: str
    name: str = ""


def clean(text: str) -> str | None:
    """What somebody typed as a matching key, or None when it cannot be one."""
    key = re.sub(r"[\s*`-]", "", text or "").upper()
    return key if KEY.match(key) else None


def matching_key(secret: str, code: str, name: str) -> str:
    """The same calculation as Key.lua `M.Calculate`, without the hyphen in the middle."""
    digest = hashlib.sha256("|".join(("gl1", secret, code, name.replace("-", " "))).encode()).digest()
    return "".join(ALPHABET[b % 32] for b in digest[:8])


class Instant:
    def __init__(self, links: Links):
        self.links, self.db, self.now = links, links.db, links.now
        self.db.executescript(_DDL)

    def _codes(self, user_id: int) -> list[str]:
        """The user's codes that still count, newest first."""
        return [r[0] for r in self.db.execute(
            "SELECT c.code FROM link_codes c LEFT JOIN link_tries t ON t.code=c.code WHERE c.discord_user_id=? AND"
            " c.used_at IS NULL AND c.created_at>=? AND COALESCE(t.tries, 0)<? ORDER BY c.created_at DESC LIMIT 5",
            (user_id, int(self.now()) - CODE_TTL, MAX_TRIES))]

    def _match(self, key: str, codes: list[str]):
        secrets = self.db.execute("SELECT guild, code FROM link_rows WHERE kind='key' AND ts_utc>=? ORDER BY ts_utc DESC"
                                  " LIMIT ?", (int(self.now()) - KEY_LIFE, KEYS_MAX)).fetchall()
        members: dict[str, list] = {}
        for guild, secret in secrets:
            if guild not in members:
                members[guild] = self.db.execute("SELECT guild, guid, name, rank_index FROM members WHERE guild=? AND"
                                                 " in_guild=1", (guild,)).fetchall()
            for code in codes:
                for m in members[guild]:
                    if matching_key(secret, code, m["name"]) == key:
                        return code, m
        return None

    def enter(self, user_id: int, text: str) -> Answer:
        key = clean(text)
        if key is None:
            return Answer(False, "That is not a matching key. It has 8 letters and digits, like `ABCD-EFGH`; the game"
                                 " shows it after `/gl link` and your code.")
        codes = self._codes(user_id)
        if key in codes:
            return Answer(False, f"That is the code for the game. Type `/gl link {key}` in WoW; it answers with the"
                                 " matching key for here.")
        if not codes:
            return Answer(False, "You have no code that still works (a code lasts 30 minutes). Get a new one with"
                                 " /link, type it in the game and enter the new matching key.")
        hit = self._match(key, codes)
        if hit is None:
            with self.db:
                for code in codes:
                    self.db.execute("INSERT INTO link_tries VALUES(?,1) ON CONFLICT(code) DO UPDATE SET tries=tries+1",
                                    (code,))
            if self._codes(user_id):
                return Answer(False, "That key does not match. Check it letter by letter and enter it again. If it is"
                                     " right, I do not know your character or this week's guild key yet: then just wait,"
                                     " an officer's upload brings your code and I ask you here to confirm.")
            return Answer(False, f"That key does not match either; after {MAX_TRIES} wrong keys a code is closed for"
                                 " matching keys. If you typed it in the game, I still ask you here to confirm as soon as"
                                 " an officer's upload brings it. Or start again with /link.")
        code, m = hit
        return self._link(user_id, code, m)

    def _link(self, user_id: int, code: str, m) -> Answer:
        guild, guid, name = m["guild"], m["guid"], m["name"]
        taken = self.db.execute("SELECT discord_user_id FROM links WHERE guild=? AND guid=?", (guild, guid)).fetchone()
        if taken and taken[0] == user_id:
            return Answer(False, f"{name} is already linked to you; nothing more to do.")
        if taken:
            return Answer(False, f"{name} is already linked to another Discord account. If that account is yours too,"
                                 " remove the link there with /unlink; otherwise ask an officer.")
        if m["rank_index"] is None or m["rank_index"] <= OFFICER_RANK:
            return Answer(False, f"The key is right, but an officer's character is not linked by a key. Your code for"
                                 f" {name} is on its way: I ask you here to confirm after the next upload.")
        now = int(self.now())
        with self.db:
            self.db.execute("INSERT INTO links(guild, guid, name, discord_user_id, tag, linked_at, via_collector)"
                            " VALUES(?,?,?,?,?,?,?)", (guild, guid, name, user_id, None, now, INSTANT))
            self.db.execute("UPDATE link_codes SET used_at=? WHERE code=?", (now, code))
            self.db.execute("DELETE FROM link_blocks WHERE discord_user_id=? AND guild=? AND guid=?",
                            (user_id, guild, guid))
            self.db.execute("UPDATE link_confirms SET status='expired' WHERE status='open' AND discord_user_id=? AND"
                            " guild=? AND guid=?", (user_id, guild, guid))
        return Answer(True, f"Linked: {name} is now your character.", name)
