"""Discord link (docs/dev/archive/PACK_PLAN.md section 10): characters <-> Discord users. Pure database logic, no Discord.

Flow: /link gives the Discord user a one-time code -> in game `/gl link CODE` -> a collector records it ->
upload -> `process()` checks it and opens a *confirmation* for that Discord user -> only the user's click
("Confirm" / "Not me") creates the link or blocks the character. Alts: a character whose account tag
belongs to a linked user gets the same kind of confirmation.
"""

from __future__ import annotations

import re
import secrets
import unicodedata
import time
import json
from dataclasses import dataclass
from typing import Any

from ..store import Archive

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # no I, O, 0, 1 (same as the addon)
CODE_LEN = 8
CODE_TTL = 1800
CHAT_CODE_TTL = 600  # "!link CODE" in guild chat: everyone there sees the line, so a shorter life
CHAT_CODE = re.compile(r"^\s*!link\s+([A-Za-z0-9]{%d})\b" % CODE_LEN)
CHAT_LOOK_BACK = 3 * 86400  # s: a line's text can come later than the line (members pass it on; they keep it 3 days)
INSTANT = "instant"  # links.via_collector of a link made with a matching key (instant.py)
MAX_OPEN = 3  # open confirmations per Discord user

_DDL = """
CREATE TABLE IF NOT EXISTS link_codes(
  code TEXT PRIMARY KEY, discord_user_id INTEGER NOT NULL, created_at INTEGER NOT NULL, used_at INTEGER);
CREATE TABLE IF NOT EXISTS links(
  guild TEXT NOT NULL, guid TEXT NOT NULL, name TEXT NOT NULL, discord_user_id INTEGER NOT NULL, tag TEXT,
  linked_at INTEGER NOT NULL, via_collector TEXT, PRIMARY KEY (guild, guid));
CREATE TABLE IF NOT EXISTS link_blocks(
  discord_user_id INTEGER NOT NULL, guild TEXT NOT NULL, guid TEXT NOT NULL,
  PRIMARY KEY (discord_user_id, guild, guid));
CREATE TABLE IF NOT EXISTS link_confirms(
  id INTEGER PRIMARY KEY AUTOINCREMENT, discord_user_id INTEGER NOT NULL, guild TEXT NOT NULL, guid TEXT NOT NULL,
  name TEXT NOT NULL, tag TEXT, code TEXT, via_collector TEXT, created_at INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'open', notified INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS link_user_state(discord_user_id INTEGER PRIMARY KEY, out_since INTEGER);
CREATE TABLE IF NOT EXISTS link_mains(discord_user_id INTEGER PRIMARY KEY, guild TEXT NOT NULL, guid TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS link_welcomed(discord_user_id INTEGER PRIMARY KEY, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS claims(
  guild TEXT NOT NULL, guid TEXT NOT NULL, name TEXT NOT NULL, discord_user_id INTEGER NOT NULL,
  claimed_at INTEGER NOT NULL, PRIMARY KEY (guild, guid));
CREATE TABLE IF NOT EXISTS link_chat_seen(
  guild TEXT NOT NULL, id TEXT NOT NULL, ts_utc INTEGER NOT NULL, PRIMARY KEY (guild, id));
CREATE TABLE IF NOT EXISTS link_notices(
  id INTEGER PRIMARY KEY AUTOINCREMENT, discord_user_id INTEGER NOT NULL, text TEXT NOT NULL,
  created_at INTEGER NOT NULL, delivered INTEGER NOT NULL DEFAULT 0, shown INTEGER NOT NULL DEFAULT 0);
"""
NOTICE_DAYS = 7  # an undelivered notice is shown by /link (and the sign-up summary) for this long

# Why a link request that carried a user's code did not open a confirmation, in plain words (signup-instructions
# 5.2). {name} is the character, {mins} the code's lifetime.
REFUSALS = {
    "sender is not a current guild member": "Your link code arrived from **{name}**, but that character is not on"
        " the guild's member list yet. The list comes with the next upload from an officer; try again later, or ask"
        " an officer to link you (/linkapprove).",
    "code expired": "Your link code arrived after it had run out (it lasts {mins} minutes). Get a new one with"
        " /link and use it straight away.",
    "code already used": "That link code was already used. Get a new one with /link.",
    "already linked": "**{name}** is already linked to you; nothing more to do.",
    "character is linked to another Discord user": "**{name}** is already linked to another Discord account. If"
        " that account is yours too, remove the link there with /unlink; otherwise ask an officer.",
    "blocked by the user": "You said earlier that **{name}** is not yours, so your code was not used for it. Ask an"
        " officer (/linkapprove) if that was a mistake.",
    "confirmation already open": "A confirmation for **{name}** is already waiting for you: answer it in the"
        " private message from this bot, or use /link to see it.",
    "user has %d open confirmations" % MAX_OPEN: "You have %d confirmations waiting; answer them first (/link"
        " shows them), then use your code again." % MAX_OPEN,
}


@dataclass
class Confirm:
    id: int
    discord_user_id: int
    guild: str
    guid: str
    name: str
    kind: str  # "link" (typed a code) or "alt" (another character of a linked account)


def fold(s: str) -> str:
    """Lower case without accents, for matching what someone typed ("Zoe" finds "Zoë")."""
    return "".join(c for c in unicodedata.normalize("NFKD", s or "") if not unicodedata.combining(c)).lower()


def filter_names(names: list[str], text: str, limit: int = 25) -> list[str]:
    """Autocomplete from a list in memory: names starting with the text first, then names containing it."""
    t = fold(text).strip()
    starts, inner = [], []
    for n in names:
        f = fold(n)
        if not t or f.startswith(t):
            starts.append(n)
        elif t in f:
            inner.append(n)
    return (starts + inner)[:limit]


class Links:
    def __init__(self, archive: Archive, now=time.time):
        self.a, self.now = archive, now
        self.db = archive.db
        self.db.executescript(_DDL)
        self.replaced: list[tuple[int, str, int]] = []  # (old user, character, new user): instant links that gave way
        self.log: list[str] = []  # what process() decided, for the bot's log

    # ------------------------------------------------------------------ codes

    def new_code(self, user_id: int) -> str:
        with self.db:
            while True:
                code = "".join(secrets.choice(ALPHABET) for _ in range(CODE_LEN))
                if not self.db.execute("SELECT 1 FROM link_codes WHERE code=?", (code,)).fetchone():
                    break
            self.db.execute("INSERT INTO link_codes(code, discord_user_id, created_at) VALUES(?,?,?)",
                            (code, user_id, int(self.now())))
        return code

    # ------------------------------------------------------------------ processing uploads

    def _member(self, guild: str, guid: str | None, sender: str) -> tuple[str, str] | None:
        """(guid, name) of a current guild member matching the sender, or None."""
        if guid:
            r = self.db.execute("SELECT guid, name FROM members WHERE guild=? AND guid=? AND in_guild=1",
                                (guild, guid)).fetchone()
            if r:
                return r["guid"], r["name"]
        for r in self.db.execute("SELECT guid, name FROM members WHERE guild=? AND in_guild=1", (guild,)):
            n = r["name"]
            if sender == n or sender.startswith(n + "-"):  # the sender may carry "-Realm"; never split names
                return r["guid"], n
        return None

    def _open_count(self, user_id: int) -> int:
        return self.db.execute("SELECT COUNT(*) FROM link_confirms WHERE discord_user_id=? AND status='open'",
                               (user_id,)).fetchone()[0]

    def _blocked(self, user_id: int, guild: str, guid: str) -> bool:
        return self.db.execute("SELECT 1 FROM link_blocks WHERE discord_user_id=? AND guild=? AND guid=?",
                               (user_id, guild, guid)).fetchone() is not None

    def _open_confirm(self, user_id: int, guild: str, guid: str, name: str, tag: str | None, code: str | None,
                      via: str | None) -> str:
        if self._blocked(user_id, guild, guid):
            return "blocked by the user"
        if self.db.execute("SELECT 1 FROM link_confirms WHERE discord_user_id=? AND guild=? AND guid=?"
                           " AND status='open'", (user_id, guild, guid)).fetchone():
            return "confirmation already open"
        if self._open_count(user_id) >= MAX_OPEN:
            return f"user has {MAX_OPEN} open confirmations"
        self.db.execute("INSERT INTO link_confirms(discord_user_id, guild, guid, name, tag, code, via_collector,"
                        " created_at) VALUES(?,?,?,?,?,?,?,?)",
                        (user_id, guild, guid, name, tag, code, via, int(self.now())))
        return "confirmation opened"

    def process(self) -> int:
        """Handle uploaded link requests not seen yet. Returns how many confirmations were opened."""
        opened = 0
        rows = self.db.execute("SELECT * FROM link_rows WHERE processed=0 ORDER BY ts_utc").fetchall()
        opened += self._process_chat_codes()
        with self.db:
            for r in rows:
                if r["kind"] == "key":   # the weekly guild key (instant.py reads it from link_rows); never logged
                    self.db.execute("UPDATE link_rows SET processed=1 WHERE guild=? AND id=?", (r["guild"], r["id"]))
                    continue
                result = self._process_row(r)
                if result == "confirmation opened":
                    opened += 1
                self.log.append(f"link request {r['kind']} from {r['name']}: {result}")
                self.db.execute("UPDATE link_rows SET processed=1 WHERE guild=? AND id=?", (r["guild"], r["id"]))
        return opened

    def _process_chat_codes(self) -> int:
        """Members without the addon type "!link CODE" in guild chat; a collector archives the line with its text.
        Each such line is handled once (link_chat_seen) and then treated like a link request from its author. Nobody
        may have been collecting when it was written: then the row comes first without text, and the text follows
        when a member's addon passes it on. So the last days are looked at, not only new rows."""
        since = int(self.now()) - CHAT_LOOK_BACK
        last = int(self.a.get_state("link.chat_rowid", "0") or 0)
        opened = 0
        with self.db:
            if last:  # up to 0.14.0 lines were read by row number: what was read then is not read again
                self.db.execute("INSERT OR IGNORE INTO link_chat_seen(guild, id, ts_utc) SELECT guild, id, ts_utc FROM"
                                " chat WHERE rowid<=? AND ts_utc>=? AND stream='g' AND text LIKE '%!link %'",
                                (last, since))
                self.db.execute("DELETE FROM state WHERE key='link.chat_rowid'")
            self.db.execute("DELETE FROM link_chat_seen WHERE ts_utc<?", (since - 86400,))
            rows = self.db.execute(
                "SELECT c.guild, c.id, c.ts_utc, c.author, c.guid, c.text, c.first_collector FROM chat c"
                " WHERE c.guild IN (SELECT DISTINCT guild FROM members) AND c.ts_utc>=? AND c.stream='g' AND c.text LIKE '%!link %' AND NOT EXISTS"
                " (SELECT 1 FROM link_chat_seen s WHERE s.guild=c.guild AND s.id=c.id) ORDER BY c.ts_utc, c.id",
                (since,)).fetchall()
            for c in rows:
                self.db.execute("INSERT INTO link_chat_seen(guild, id, ts_utc) VALUES(?,?,?)",
                                (c["guild"], c["id"], c["ts_utc"]))
                m = CHAT_CODE.match(c["text"] or "")
                if not m:
                    continue
                req = {"guild": c["guild"], "guid": c["guid"], "name": c["author"], "kind": "chat",
                       "id": c["id"], "code": m.group(1).upper(), "ts_utc": c["ts_utc"], "tag": None,
                       "first_collector": c["first_collector"]}
                result = self._process_row(req)
                if result == "confirmation opened":
                    opened += 1
                self.log.append(f"link code in guild chat from {c['author']}: {result}")
        return opened

    def _process_row(self, r: Any) -> str:
        if r["kind"] in ("link", "chat"):
            code = self.db.execute("SELECT * FROM link_codes WHERE code=?", (r["code"],)).fetchone()
            if code is None:
                return "unknown code"  # nobody to tell: the code belongs to no one
            result = self._process_code(r, code)
            if result in REFUSALS:   # the code's owner hears why nothing happened
                ttl = CHAT_CODE_TTL if r["kind"] == "chat" else CODE_TTL
                self._notice(code["discord_user_id"], REFUSALS[result].format(name=r["name"], mins=ttl // 60))
            return result
        guild = r["guild"]
        member = self._member(guild, r["guid"], r["name"])
        if member is None:
            return "sender is not a current guild member"
        guid, name = member
        linked = self.db.execute("SELECT discord_user_id FROM links WHERE guild=? AND guid=?",
                                 (guild, guid)).fetchone()
        # alt: another character of an account whose tag belongs to a linked user (no notice: these come at
        # every login of an alt and are only offers)
        owner = self.db.execute("SELECT discord_user_id FROM links WHERE tag=? ORDER BY linked_at LIMIT 1",
                                (r["tag"],)).fetchone()
        if owner is None:
            return "account tag not linked"
        if linked:
            return "already linked"
        return self._open_confirm(owner[0], guild, guid, name, r["tag"], None, r["first_collector"])

    def _process_code(self, r: Any, code: Any) -> str:
        if code["used_at"] is not None:
            return self._after_instant(r, code) or "code already used"
        ttl = CHAT_CODE_TTL if r["kind"] == "chat" else CODE_TTL
        if not (code["created_at"] - 60 <= r["ts_utc"] <= code["created_at"] + ttl):
            return "code expired"
        guild = r["guild"]
        member = self._member(guild, r["guid"], r["name"])
        if member is None:
            return "sender is not a current guild member"
        guid, name = member
        linked = self.db.execute("SELECT discord_user_id FROM links WHERE guild=? AND guid=?",
                                 (guild, guid)).fetchone()
        user = code["discord_user_id"]
        if linked and linked[0] != user and self._own_game(r) and self._instant_link(guild, guid):
            linked = None   # a matching key does not prove whose character it is, the character's own game does
        if linked:
            return "already linked" if linked[0] == user else "character is linked to another Discord user"
        return self._open_confirm(user, guild, guid, name, r["tag"], r["code"], r["first_collector"])

    @staticmethod
    def _own_game(r: Any) -> bool:
        """Did the game vouch for the sender? Not for a request somebody else kept and passed on (Link.lua `K`)."""
        return r["kind"] == "chat" or (r["kind"] == "link" and not str(r["id"]).startswith("kept|"))

    def _instant_link(self, guild: str, guid: str) -> bool:
        return self.db.execute("SELECT 1 FROM links WHERE guild=? AND guid=? AND via_collector=?",
                               (guild, guid, INSTANT)).fetchone() is not None

    def _after_instant(self, r: Any, code: Any) -> str | None:
        """The request of a code that a matching key has used meanwhile: nothing to tell the user. From the
        character's own game it proves the link, which then counts like any other."""
        member = self._member(r["guild"], r["guid"], r["name"])
        link = member and self.db.execute(
            "SELECT via_collector FROM links WHERE guild=? AND guid=? AND discord_user_id=?",
            (r["guild"], member[0], code["discord_user_id"])).fetchone()
        if not link:
            return None
        if link[0] == INSTANT:
            self.db.execute("UPDATE links SET tag=COALESCE(?, tag), via_collector=? WHERE guild=? AND guid=?",
                            (r["tag"], (r["first_collector"] or "?") if self._own_game(r) else INSTANT, r["guild"],
                             member[0]))
            return "instant link confirmed by the game" if self._own_game(r) else "already linked with a matching key"
        return "already linked with this code"

    # ------------------------------------------------------------------ notices (why a code did nothing)

    def _notice(self, user_id: int, text: str) -> None:
        self.db.execute("INSERT INTO link_notices(discord_user_id, text, created_at) VALUES(?,?,?)",
                        (user_id, text, int(self.now())))

    def notices_to_send(self) -> list[tuple[int, int, str]]:
        """(id, user, text) of notices not tried yet; the bot sends each as a private message once."""
        return [(r[0], r[1], r[2]) for r in self.db.execute(
            "SELECT id, discord_user_id, text FROM link_notices WHERE delivered=0 ORDER BY id")]

    def mark_notice(self, notice_id: int, delivered: bool) -> None:
        with self.db:
            self.db.execute("UPDATE link_notices SET delivered=? WHERE id=?", (1 if delivered else 2, notice_id))

    def notices_for(self, user_id: int, mark: bool = True) -> list[str]:
        """Notices a private message could not carry (last NOTICE_DAYS days), for /link and the sign-up summary.
        Each is shown once when `mark`."""
        since = int(self.now()) - NOTICE_DAYS * 86400
        rows = self.db.execute("SELECT id, text FROM link_notices WHERE discord_user_id=? AND delivered=2 AND"
                               " shown=0 AND created_at>=? ORDER BY id", (user_id, since)).fetchall()
        if mark and rows:
            with self.db:
                self.db.executemany("UPDATE link_notices SET shown=1 WHERE id=?", [(r[0],) for r in rows])
        return [r[1] for r in rows]

    # ------------------------------------------------------------------ confirmations

    def to_notify(self) -> list[Confirm]:
        rows = self.db.execute("SELECT * FROM link_confirms WHERE status='open' AND notified=0 ORDER BY id").fetchall()
        return [Confirm(r["id"], r["discord_user_id"], r["guild"], r["guid"], r["name"],
                        "link" if r["code"] else "alt") for r in rows]

    def mark_notified(self, confirm_id: int, delivered: bool) -> None:
        with self.db:
            self.db.execute("UPDATE link_confirms SET notified=? WHERE id=?", (1 if delivered else 2, confirm_id))

    def open_for(self, user_id: int) -> list[Confirm]:
        rows = self.db.execute("SELECT * FROM link_confirms WHERE status='open' AND discord_user_id=? ORDER BY id",
                               (user_id,)).fetchall()
        return [Confirm(r["id"], r["discord_user_id"], r["guild"], r["guid"], r["name"],
                        "link" if r["code"] else "alt") for r in rows]

    def answer(self, confirm_id: int, user_id: int, accept: bool) -> str:
        """The Discord user's click. Only the user the confirmation belongs to can answer it."""
        r = self.db.execute("SELECT * FROM link_confirms WHERE id=?", (confirm_id,)).fetchone()
        if r is None or r["discord_user_id"] != user_id:
            return "This confirmation is not for you."
        if r["status"] != "open":
            return "This was already answered."
        now = int(self.now())
        with self.db:
            if not accept:
                self.db.execute("UPDATE link_confirms SET status='rejected' WHERE id=?", (confirm_id,))
                self.db.execute("INSERT OR IGNORE INTO link_blocks VALUES(?,?,?)", (user_id, r["guild"], r["guid"]))
                return f"OK, {r['name']} will not be linked to you."
            taken = self.db.execute("SELECT discord_user_id FROM links WHERE guild=? AND guid=?",
                                    (r["guild"], r["guid"])).fetchone()
            if taken and taken[0] != user_id and self._instant_link(r["guild"], r["guid"]):
                self.replaced.append((taken[0], r["name"], user_id))
                self._notice(taken[0], f"**{r['name']}** was linked by its player from their own game, so it is no longer"
                                       " linked to you. If that is wrong, ask an officer.")
            elif taken and taken[0] != user_id:
                self.db.execute("UPDATE link_confirms SET status='expired' WHERE id=?", (confirm_id,))
                return f"{r['name']} was linked to another Discord account meanwhile."
            self.db.execute("INSERT OR REPLACE INTO links VALUES(?,?,?,?,?,?,?)",
                            (r["guild"], r["guid"], r["name"], user_id, r["tag"], now, r["via_collector"]))
            self.db.execute("UPDATE link_confirms SET status='confirmed' WHERE id=?", (confirm_id,))
            if r["code"]:
                self.db.execute("UPDATE link_codes SET used_at=? WHERE code=?", (now, r["code"]))
        return f"Linked: {r['name']} is now your character."

    # ------------------------------------------------------------------ officer approval, main character

    def find_member(self, name: str) -> list[dict[str, Any]]:
        """Current guild members called `name` (case-insensitive, whole name)."""
        return [dict(r) for r in self.db.execute(
            "SELECT guild, guid, name, level FROM members WHERE in_guild=1 AND lower(name)=lower(?)", (name,))]

    def approve(self, officer_id: int, user_id: int, name: str) -> str:
        """An officer links a current guild member at once (no code, no collector wait)."""
        found = self.find_member(name)
        if not found:
            return f"{name} is not a current guild member (as of the newest member list)."
        if len(found) > 1:
            return f"There are {len(found)} guild members called {name}; ask the member to use /link."
        m = found[0]
        taken = self.db.execute("SELECT discord_user_id FROM links WHERE guild=? AND guid=?",
                                (m["guild"], m["guid"])).fetchone()
        if taken:
            return (f"{m['name']} is already linked to this user." if taken[0] == user_id
                    else f"{m['name']} is linked to another Discord user; unlink it first.")
        with self.db:
            self.db.execute("INSERT INTO links VALUES(?,?,?,?,?,?,?)",
                            (m["guild"], m["guid"], m["name"], user_id, None, int(self.now()),
                             f"approved by {officer_id}"))
            self.db.execute("DELETE FROM link_blocks WHERE discord_user_id=? AND guild=? AND guid=?",
                            (user_id, m["guild"], m["guid"]))
        return f"Linked: {m['name']} is now a character of this user (approved by you)."

    def set_main(self, user_id: int, name: str | None) -> str:
        if not name:
            with self.db:
                self.db.execute("DELETE FROM link_mains WHERE discord_user_id=?", (user_id,))
            return "Main character cleared: your highest-level character counts as main."
        r = self.db.execute("SELECT guild, guid, name FROM links WHERE discord_user_id=? AND lower(name)=lower(?)"
                            " UNION ALL SELECT guild, guid, name FROM claims WHERE discord_user_id=? AND"
                            " lower(name)=lower(?)", (user_id, name, user_id, name)).fetchone()
        if r is None:
            return f"{name} is not one of your characters (see /link)."
        with self.db:
            self.db.execute("INSERT OR REPLACE INTO link_mains VALUES(?,?,?)", (user_id, r["guild"], r["guid"]))
        return f"Main character: {r['name']}."

    def main_of(self, user_id: int) -> dict[str, Any] | None:
        """The main: the one the user chose (if still theirs, linked or claimed, and in the guild), else the
        highest-level linked character in the guild, else the first claim (signup-instructions F1)."""
        r = self.db.execute(
            "SELECT m.name, m.guid, m.guild FROM link_mains x JOIN members m ON m.guild=x.guild AND m.guid=x.guid"
            " WHERE x.discord_user_id=:u AND m.in_guild=1 AND (EXISTS (SELECT 1 FROM links l WHERE l.guild=x.guild"
            " AND l.guid=x.guid AND l.discord_user_id=:u) OR EXISTS (SELECT 1 FROM claims c WHERE c.guild=x.guild"
            " AND c.guid=x.guid AND c.discord_user_id=:u))", {"u": user_id}).fetchone()
        if r is None:
            r = self.db.execute(
                "SELECT l.name, l.guid, l.guild FROM links l JOIN members m ON m.guild=l.guild AND m.guid=l.guid"
                " WHERE l.discord_user_id=? AND m.in_guild=1 ORDER BY m.level DESC, l.linked_at LIMIT 1",
                (user_id,)).fetchone()
        if r is None:
            r = self.db.execute(
                "SELECT c.name, c.guid, c.guild FROM claims c JOIN members m ON m.guild=c.guild AND m.guid=c.guid"
                " WHERE c.discord_user_id=? AND m.in_guild=1 ORDER BY c.claimed_at, c.name LIMIT 1",
                (user_id,)).fetchone()
        return dict(r) if r else None

    def first_link_done(self, user_id: int) -> bool:
        """True exactly once: the first time a user has a confirmed link (role menus, public line)."""
        if not self.db.execute("SELECT 1 FROM links WHERE discord_user_id=?", (user_id,)).fetchone():
            return False
        with self.db:
            cur = self.db.execute("INSERT OR IGNORE INTO link_welcomed VALUES(?,?)", (user_id, int(self.now())))
        return cur.rowcount == 1

    # ------------------------------------------------------------------ queries and unlinking

    def unlink(self, user_id: int, name: str | None = None) -> int:
        """Links and claims (characters named in the sign-up) of one or all characters; how many went."""
        with self.db:
            if name:
                n = sum(self.db.execute(f"DELETE FROM {t} WHERE discord_user_id=? AND lower(name)=lower(?)",
                                        (user_id, name)).rowcount for t in ("links", "claims"))
            else:
                n = sum(self.db.execute(f"DELETE FROM {t} WHERE discord_user_id=?", (user_id,)).rowcount
                        for t in ("links", "claims"))
                self.db.execute("UPDATE link_confirms SET status='expired' WHERE discord_user_id=? AND status='open'",
                                (user_id,))
        return n

    def chars(self, user_id: int) -> list[dict[str, Any]]:
        rows = self.db.execute(
            "SELECT l.name, l.guid, l.guild, m.in_guild, m.level, m.class, m.rank_name, m.last_seen, l.via_collector"
            " FROM links l"
            " LEFT JOIN members m ON m.guild=l.guild AND m.guid=l.guid WHERE l.discord_user_id=? ORDER BY l.name",
            (user_id,)).fetchall()
        return [dict(r) for r in rows]

    def member_names(self) -> list[str]:
        """Every current guild member's name, for the bot's in-memory autocomplete (filter_names)."""
        return [r[0] for r in self.db.execute("SELECT DISTINCT name FROM members WHERE in_guild=1 ORDER BY name"
                                              " COLLATE NOCASE")]

    def search_members(self, text: str, limit: int = 25) -> list[str]:
        """Guild member names for autocomplete: names starting with the text first, then names containing it."""
        t = (text or "").strip().lower()
        rows = [r[0] for r in self.db.execute(
            "SELECT DISTINCT name FROM members WHERE in_guild=1 AND instr(lower(name), ?) > 0"
            " ORDER BY (instr(lower(name), ?) = 1) DESC, name COLLATE NOCASE LIMIT ?", (t, t, limit))]
        return rows

    def lookup(self, name: str) -> list[dict[str, Any]]:
        """/whois: guild characters called `name` (also ones who left), with the Discord user who linked it (uid) or only
        named it in the sign-up (claimed_by)."""
        return [dict(r) for r in self.db.execute(
            "SELECT m.name, m.level, m.class, m.rank_name, m.in_guild, m.last_seen, l.discord_user_id AS uid,"
            " c.discord_user_id AS claimed_by FROM members m LEFT JOIN links l ON l.guild=m.guild AND l.guid=m.guid"
            " LEFT JOIN claims c ON c.guild=m.guild AND c.guid=m.guid WHERE lower(m.name)=lower(?)"
            " ORDER BY m.in_guild DESC", (name,))]

    def whois(self, name: str) -> list[tuple[int, str]]:
        return [(r[0], r[1]) for r in self.db.execute(
            "SELECT discord_user_id, name FROM links WHERE lower(name)=lower(?)", (name,))]

    def status(self) -> dict[str, Any]:
        linked = self.db.execute("SELECT COUNT(*) FROM members m WHERE m.in_guild=1 AND EXISTS"
                                 " (SELECT 1 FROM links l WHERE l.guild=m.guild AND l.guid=m.guid)").fetchone()[0]
        total = self.db.execute("SELECT COUNT(*) FROM members WHERE in_guild=1").fetchone()[0]
        users = self.db.execute("SELECT COUNT(DISTINCT discord_user_id) FROM links").fetchone()[0]
        unlinked = [r[0] for r in self.db.execute(
            "SELECT name FROM members m WHERE in_guild=1 AND NOT EXISTS"
            " (SELECT 1 FROM links l WHERE l.guild=m.guild AND l.guid=m.guid) AND NOT EXISTS"
            " (SELECT 1 FROM claims c WHERE c.guild=m.guild AND c.guid=m.guid) ORDER BY name")]
        claimed = self.db.execute(
            "SELECT COUNT(*) FROM members m JOIN claims c ON c.guild=m.guild AND c.guid=m.guid WHERE m.in_guild=1 AND"
            " NOT EXISTS (SELECT 1 FROM links l WHERE l.guild=m.guild AND l.guid=m.guid)").fetchone()[0]
        return {"claimed": claimed, "members": total, "linked": linked, "users": users, "unlinked": unlinked}

    # ------------------------------------------------------------------ roles (decision 5; off unless configured)

    def desired_rank(self, user_id: int) -> tuple[str | None, bool]:
        """Best guild rank among the user's characters in the guild (lowest rank index), and whether any is in."""
        r = self.db.execute(
            "SELECT m.rank_name FROM links l JOIN members m ON m.guild=l.guild AND m.guid=l.guid"
            " WHERE l.discord_user_id=? AND m.in_guild=1 ORDER BY m.rank_index LIMIT 1", (user_id,)).fetchone()
        return (r[0] if r else None), r is not None

    def out_of_guild_since(self, user_id: int) -> int | None:
        """When the user's last character left (tracked by role sync), None while one is in the guild."""
        _, inside = self.desired_rank(user_id)
        now = int(self.now())
        with self.db:
            if inside:
                self.db.execute("DELETE FROM link_user_state WHERE discord_user_id=?", (user_id,))
                return None
            self.db.execute("INSERT OR IGNORE INTO link_user_state VALUES(?, ?)", (user_id, now))
        return self.db.execute("SELECT out_since FROM link_user_state WHERE discord_user_id=?",
                               (user_id,)).fetchone()[0]

    def linked_users(self) -> list[int]:
        return [r[0] for r in self.db.execute("SELECT DISTINCT discord_user_id FROM links")]

    def users_with_characters(self) -> list[int]:
        """Everyone with a linked or a named (claimed) character."""
        return [r[0] for r in self.db.execute("SELECT discord_user_id FROM links UNION SELECT discord_user_id FROM"
                                              " claims")]

    def main_name(self, user_id: int) -> str | None:
        """Nickname: the main's whole name (decision 2), see main_of."""
        m = self.main_of(user_id)
        return m["name"] if m else None

    # ------------------------------------------------------------------ role settings (set with /roles in Discord)

    def role_settings(self, cfg_verified: int = 0, cfg_ranks: dict[str, int] | None = None) -> tuple[int, dict[str, int]]:
        """(verified role ID, {guild rank name: role ID}). Settings made with /roles win over config.toml."""
        v = self.a.get_state("link.verified_role")
        verified = int(v) if v not in (None, "") else int(cfg_verified or 0)
        r = self.a.get_state("link.rank_roles")
        ranks = {str(k): int(x) for k, x in json.loads(r).items()} if r else dict(cfg_ranks or {})
        return verified, ranks

    def set_verified_role(self, role_id: int | None) -> None:
        self.a.set_state("link.verified_role", str(role_id or 0))

    def set_rank_role(self, rank: str, role_id: int | None, cfg_ranks: dict[str, int] | None = None) -> None:
        _, ranks = self.role_settings(0, cfg_ranks)
        if role_id:
            ranks[rank] = int(role_id)
        else:
            ranks.pop(rank, None)
        self.a.set_state("link.rank_roles", json.dumps(ranks, sort_keys=True))

    def guild_ranks(self) -> list[tuple[str, int | None, int]]:
        """Guild ranks as the newest member list has them: (name, rank index, members), highest rank first."""
        return [(r[0], r[1], r[2]) for r in self.db.execute(
            "SELECT rank_name, MIN(rank_index), COUNT(*) FROM members WHERE in_guild=1 AND rank_name IS NOT NULL"
            " GROUP BY rank_name ORDER BY MIN(rank_index), rank_name")]
