"""Sign-up, second version (docs/dev/archive/signup-instructions.md, phase F1): naming characters inside the sign-up.
Pure database logic, no Discord (the conversation is signup_ui.py, the roles roles.py).

A member names their main (and alts) from the bot's member list and answers a question only the player is likely
to know without looking: the character's class. A right answer makes a *claim*: the character is theirs until an
in-game link (link.py) says otherwise. Rules (section 6):
- a claim is not proof: rank roles, Verified and everything officers rely on use links only;
- one person per character: claims(guild, guid) is the key; a link always wins over a claim, a claim never over
  a link;
- the class is never shown before the answer (search() returns no class);
- two wrong answers close that character for that user for 24 hours; three closed characters in a day close the
  sign-up for that user for a day;
- characters of a protected rank (index 0 and 1 by default) cannot be claimed.
A character that is not on the member list yet can be entered by hand (*pending*): an officer approves it, or a
later member list with that name and class does.
"""

from __future__ import annotations

import json
import time
from dataclasses import dataclass, field
from typing import Any

from ..store import Archive
from .link import Links, fold

MAX_RESULTS = 5     # search results shown as buttons
MAX_CHARS = 10      # characters (main and alts) one person may name in the sign-up
WRONG_MAX = 2       # wrong class answers before a character closes for that person
LOCK_SECONDS = 86400
MAX_PENDING = 3     # characters "not on the list" one person may have waiting
DAY_LOCKS = 3       # closed characters in a day that close the whole sign-up for a day
ALL = "*"           # claim_locks.guid for "the whole sign-up"
DEFAULT_PROTECTED = 1   # rank index 0 and 1 (guild master, officers by default) need the in-game link

_DDL = """
CREATE TABLE IF NOT EXISTS signup_state(
  user_id INTEGER PRIMARY KEY, step TEXT NOT NULL, data TEXT NOT NULL DEFAULT '{}', updated_at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS claim_tries(
  user_id INTEGER NOT NULL, guild TEXT NOT NULL, guid TEXT NOT NULL, wrong INTEGER NOT NULL DEFAULT 0,
  at INTEGER NOT NULL, PRIMARY KEY (user_id, guild, guid));
CREATE TABLE IF NOT EXISTS claim_locks(
  user_id INTEGER NOT NULL, guild TEXT NOT NULL, guid TEXT NOT NULL, until INTEGER NOT NULL,
  created_at INTEGER NOT NULL, PRIMARY KEY (user_id, guild, guid));
CREATE TABLE IF NOT EXISTS claim_pending(
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, name TEXT NOT NULL, class TEXT NOT NULL,
  created_at INTEGER NOT NULL, status TEXT NOT NULL DEFAULT 'open', decided_by INTEGER, decided_at INTEGER);
CREATE TABLE IF NOT EXISTS guests(user_id INTEGER PRIMARY KEY, since INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS signup_told(user_id INTEGER PRIMARY KEY, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS signup_left(user_id INTEGER PRIMARY KEY, left_at INTEGER NOT NULL);
"""

# The game's class tokens (GetGuildRosterInfo return 11) -> the name people know. Anything else: title case.
CLASS_NAMES = {
    "DEATHKNIGHT": "Death Knight", "DEMONHUNTER": "Demon Hunter", "DRUID": "Druid", "EVOKER": "Evoker",
    "HUNTER": "Hunter", "MAGE": "Mage", "MONK": "Monk", "PALADIN": "Paladin", "PRIEST": "Priest",
    "ROGUE": "Rogue", "SHAMAN": "Shaman", "WARLOCK": "Warlock", "WARRIOR": "Warrior",
}


def class_name(token: str | None) -> str:
    t = (token or "").upper()
    return CLASS_NAMES.get(t) or (token or "?").replace("_", " ").title()


@dataclass
class Hit:
    guild: str
    guid: str
    name: str
    level: int | None
    taken: bool = False      # another person claimed or linked it
    mine: bool = False       # this person already has it
    protected: bool = False  # a rank that needs the in-game link

    def label(self) -> str:
        """The button text: name and level, never the class (rule 3)."""
        return f"{self.name} (level {self.level})" if self.level else self.name


@dataclass
class Search:
    hits: list[Hit] = field(default_factory=list)
    more: bool = False       # more than MAX_RESULTS matched: "type the surname too"


@dataclass
class Answer:
    status: str              # claimed | wrong | closed | day_closed | taken | mine | protected | limit | gone | locked
    tries_left: int = 0
    name: str = ""
    officers: str = ""       # a line for the officers' channel, when something should be looked at
    displaced: list[int] = field(default_factory=list)


@dataclass
class Standing:
    """What the database says about a person's access (phase F3)."""
    kind: str                # none | guest | member | verified | keep (out of the guild, grace period) | gone
    rank: str | None = None  # best guild rank of a linked character (verified)
    cls: str | None = None   # the main's class token (verified, member)
    soft: bool = False       # member whose linked character left within the grace period: take nothing yet


class Signup:
    def __init__(self, archive: Archive, now=time.time):
        self.a, self.now = archive, now
        self.db = archive.db
        self._links = Links(archive, now)   # links and claims live there
        self.db.executescript(_DDL)

    # ------------------------------------------------------------------ settings

    def protected_rank(self) -> int:
        """Highest protected rank index (0 = guild master only, -1 = none); /setup signup protected_rank_index."""
        v = self.a.get_state("setup.signup.protected_rank_index")
        try:
            return int(json.loads(v)) if v not in (None, "") else DEFAULT_PROTECTED
        except (TypeError, ValueError):
            return DEFAULT_PROTECTED

    # ------------------------------------------------------------------ where a person stands

    def get_state(self, user_id: int) -> tuple[str, dict[str, Any]]:
        r = self.db.execute("SELECT step, data FROM signup_state WHERE user_id=?", (user_id,)).fetchone()
        if r is None:
            return "start", {}
        try:
            return r[0], json.loads(r[1] or "{}")
        except ValueError:
            return r[0], {}

    def set_state(self, user_id: int, step: str, data: dict[str, Any] | None = None) -> None:
        with self.db:
            self.db.execute("INSERT INTO signup_state(user_id, step, data, updated_at) VALUES(?,?,?,?)"
                            " ON CONFLICT(user_id) DO UPDATE SET step=excluded.step, data=excluded.data,"
                            " updated_at=excluded.updated_at",
                            (user_id, step, json.dumps(data or {}, sort_keys=True), int(self.now())))

    def has_record(self, user_id: int) -> bool:
        """Rule 7: role sync touches only people with a claim, a link, a pending entry or a guest choice."""
        q = ("SELECT 1 FROM claims WHERE discord_user_id=:u UNION ALL SELECT 1 FROM links WHERE discord_user_id=:u"
             " UNION ALL SELECT 1 FROM claim_pending WHERE user_id=:u AND status IN ('open','approved')"
             " UNION ALL SELECT 1 FROM guests WHERE user_id=:u LIMIT 1")
        return self.db.execute(q, {"u": user_id}).fetchone() is not None

    def users_with_record(self) -> list[int]:
        return [r[0] for r in self.db.execute(
            "SELECT discord_user_id FROM claims UNION SELECT discord_user_id FROM links"
            " UNION SELECT user_id FROM claim_pending WHERE status IN ('open','approved') UNION SELECT user_id FROM guests")]

    # ------------------------------------------------------------------ guests

    def set_guest(self, user_id: int) -> None:
        with self.db:
            self.db.execute("INSERT OR IGNORE INTO guests VALUES(?,?)", (user_id, int(self.now())))

    def clear_guest(self, user_id: int) -> None:
        with self.db:
            self.db.execute("DELETE FROM guests WHERE user_id=?", (user_id,))

    def is_guest(self, user_id: int) -> bool:
        return self.db.execute("SELECT 1 FROM guests WHERE user_id=?", (user_id,)).fetchone() is not None

    # ------------------------------------------------------------------ the member list

    def _owner(self, guild: str, guid: str) -> tuple[str, int] | None:
        """("link"|"claim", user) of a character, links first."""
        r = self.db.execute("SELECT discord_user_id FROM links WHERE guild=? AND guid=?", (guild, guid)).fetchone()
        if r:
            return "link", r[0]
        r = self.db.execute("SELECT discord_user_id FROM claims WHERE guild=? AND guid=?", (guild, guid)).fetchone()
        return ("claim", r[0]) if r else None

    def search(self, text: str, user_id: int | None = None) -> Search:
        """Current guild members matching `text`: names that start with it first, then names that contain it; case
        and accents ignored. Never the class (rule 3)."""
        t = fold(text).strip()
        if len(t) < 2:
            return Search()
        starts, inner = [], []
        protected = self.protected_rank()
        for r in self.db.execute("SELECT guild, guid, name, level, rank_index FROM members WHERE in_guild=1"
                                 " ORDER BY name COLLATE NOCASE"):
            f = fold(r["name"])
            if f.startswith(t):
                starts.append(r)
            elif t in f:
                inner.append(r)
        found = starts + inner
        hits = []
        for r in found[:MAX_RESULTS]:
            owner = self._owner(r["guild"], r["guid"])
            hits.append(Hit(r["guild"], r["guid"], r["name"], r["level"],
                            taken=bool(owner and owner[1] != user_id), mine=bool(owner and owner[1] == user_id),
                            protected=r["rank_index"] is not None and r["rank_index"] <= protected))
        return Search(hits, len(found) > MAX_RESULTS)

    def classes(self) -> list[str]:
        """Every class on the member list (tokens), sorted by name: the menu never depends on the character."""
        rows = [r[0] for r in self.db.execute("SELECT DISTINCT class FROM members WHERE in_guild=1 AND class IS NOT"
                                              " NULL AND class<>''")]
        return sorted(rows, key=class_name)

    # ------------------------------------------------------------------ locks

    def locked_until(self, user_id: int, guild: str | None = None, guid: str | None = None) -> int | None:
        """When the whole sign-up (no guid) or one character closed for this person opens again; None when open."""
        now = int(self.now())
        r = self.db.execute("SELECT MAX(until) FROM claim_locks WHERE user_id=? AND guid=? AND until>?",
                            (user_id, ALL, now)).fetchone()
        if r and r[0]:
            return r[0]
        if guid is None:
            return None
        r = self.db.execute("SELECT until FROM claim_locks WHERE user_id=? AND guild=? AND guid=? AND until>?",
                            (user_id, guild, guid, now)).fetchone()
        return r[0] if r else None

    def _lock(self, user_id: int, guild: str, guid: str) -> bool:
        """Close one character for 24 hours. True when this made the day's third and closed the whole sign-up."""
        now = int(self.now())
        self.db.execute("INSERT OR REPLACE INTO claim_locks VALUES(?,?,?,?,?)",
                        (user_id, guild, guid, now + LOCK_SECONDS, now))
        self.db.execute("DELETE FROM claim_tries WHERE user_id=? AND guild=? AND guid=?", (user_id, guild, guid))
        n = self.db.execute("SELECT COUNT(*) FROM claim_locks WHERE user_id=? AND guid<>? AND created_at>?",
                            (user_id, ALL, now - LOCK_SECONDS)).fetchone()[0]
        if n >= DAY_LOCKS:
            self.db.execute("INSERT OR REPLACE INTO claim_locks VALUES(?,?,?,?,?)",
                            (user_id, "", ALL, now + LOCK_SECONDS, now))
            return True
        return False

    # ------------------------------------------------------------------ claiming

    def count(self, user_id: int) -> int:
        return self.db.execute(
            "SELECT (SELECT COUNT(*) FROM claims WHERE discord_user_id=:u) + (SELECT COUNT(*) FROM links WHERE"
            " discord_user_id=:u) + (SELECT COUNT(*) FROM claim_pending WHERE user_id=:u AND status IN"
            " ('open','approved'))", {"u": user_id}).fetchone()[0]

    def check(self, user_id: int, guild: str, guid: str) -> Answer:
        """May this person be asked about this character at all? ("ok" or why not.)"""
        m = self.db.execute("SELECT name, rank_index, in_guild FROM members WHERE guild=? AND guid=?",
                            (guild, guid)).fetchone()
        if m is None or not m["in_guild"]:
            return Answer("gone")
        name = m["name"]
        if self.locked_until(user_id, guild, guid):
            return Answer("locked", name=name)
        owner = self._owner(guild, guid)
        if owner and owner[1] == user_id:
            return Answer("mine", name=name)
        if owner:
            return Answer("taken", name=name)
        if m["rank_index"] is not None and m["rank_index"] <= self.protected_rank():
            return Answer("protected", name=name)
        if self.count(user_id) >= MAX_CHARS:
            return Answer("limit", name=name)
        return Answer("ok", name=name)

    def answer_class(self, user_id: int, guild: str, guid: str, cls: str) -> Answer:
        """The class question. Right: a claim. Wrong: one more try, then the character closes for 24 hours."""
        pre = self.check(user_id, guild, guid)
        if pre.status != "ok":
            return pre
        name = pre.name
        real = self.db.execute("SELECT class FROM members WHERE guild=? AND guid=?", (guild, guid)).fetchone()[0]
        now = int(self.now())
        with self.db:
            if (real or "").upper() == (cls or "").upper():
                self.db.execute("INSERT INTO claims(guild, guid, name, discord_user_id, claimed_at) VALUES(?,?,?,?,?)",
                                (guild, guid, name, user_id, now))
                self.db.execute("DELETE FROM claim_tries WHERE user_id=? AND guild=? AND guid=?", (user_id, guild, guid))
                self.db.execute("DELETE FROM guests WHERE user_id=?", (user_id,))
                return Answer("claimed", name=name)
            self.db.execute("INSERT INTO claim_tries VALUES(?,?,?,1,?) ON CONFLICT(user_id, guild, guid) DO UPDATE"
                            " SET wrong=wrong+1, at=excluded.at", (user_id, guild, guid, now))
            wrong = self.db.execute("SELECT wrong FROM claim_tries WHERE user_id=? AND guild=? AND guid=?",
                                    (user_id, guild, guid)).fetchone()[0]
            if wrong < WRONG_MAX:
                return Answer("wrong", tries_left=WRONG_MAX - wrong, name=name)
            day = self._lock(user_id, guild, guid)
        if day:
            return Answer("day_closed", name=name, officers=f"Sign-up: <@{user_id}> gave the wrong class for"
                          f" {DAY_LOCKS} characters today (last: {name}); their sign-up is closed for a day.")
        return Answer("closed", name=name, officers=f"Sign-up: <@{user_id}> gave the wrong class twice for {name};"
                      " that character is closed for them for 24 hours.")

    def unclaim(self, user_id: int, guild: str, guid: str) -> bool:
        with self.db:
            cur = self.db.execute("DELETE FROM claims WHERE guild=? AND guid=? AND discord_user_id=?",
                                  (guild, guid, user_id))
        return cur.rowcount > 0

    # ------------------------------------------------------------------ not on the list (pending)

    def add_pending(self, user_id: int, name: str, cls: str) -> int:
        name = " ".join((name or "").split())[:48]
        with self.db:
            cur = self.db.execute("INSERT INTO claim_pending(user_id, name, class, created_at) VALUES(?,?,?,?)",
                                  (user_id, name, (cls or "").upper(), int(self.now())))
        return cur.lastrowid

    def on_list(self, name: str) -> bool:
        """Is exactly this character a current guild member? Then it goes through the class question, not through
        "Not on the list" (which would get round the two tries and the protected ranks)."""
        t = fold(" ".join((name or "").split()))
        return any(fold(r[0]) == t for r in self.db.execute("SELECT name FROM members WHERE in_guild=1"))

    def ask_pending(self, user_id: int, name: str, cls: str) -> tuple[int | None, str]:
        """add_pending with its limits: (id, "") or (None, why not)."""
        if self.locked_until(user_id):
            return None, "The sign-up is closed for you today; ask an officer."
        if self.on_list(name):
            return None, "That character is on the list: press its name."
        waiting = self.pending_of(user_id)
        if any(fold(p["name"]) == fold(name) for p in waiting):
            return None, "That character is waiting already."
        if len(waiting) >= MAX_PENDING or self.count(user_id) >= MAX_CHARS:
            return None, "You have enough characters waiting; ask an officer."
        return self.add_pending(user_id, name, cls), ""

    def pending(self, pid: int) -> dict[str, Any] | None:
        r = self.db.execute("SELECT * FROM claim_pending WHERE id=?", (pid,)).fetchone()
        return dict(r) if r else None

    def pending_of(self, user_id: int) -> list[dict[str, Any]]:
        return [dict(r) for r in self.db.execute("SELECT * FROM claim_pending WHERE user_id=? AND status IN"
                                                 " ('open','approved') ORDER BY id", (user_id,))]

    def approve_pending(self, pid: int, officer_id: int) -> dict[str, Any] | None:
        """An officer's Approve: the person counts as a member at once; the character becomes a claim when it shows
        up on the member list (resolve_pending). None when it was decided already."""
        with self.db:
            cur = self.db.execute("UPDATE claim_pending SET status='approved', decided_by=?, decided_at=? WHERE id=?"
                                  " AND status='open'", (officer_id, int(self.now()), pid))
        if cur.rowcount == 0:
            return None
        self.clear_guest(self.pending(pid)["user_id"])
        self.resolve_pending()
        return self.pending(pid)

    def decline_pending(self, pid: int, officer_id: int) -> dict[str, Any] | None:
        with self.db:
            cur = self.db.execute("UPDATE claim_pending SET status='declined', decided_by=?, decided_at=? WHERE id=?"
                                  " AND status='open'", (officer_id, int(self.now()), pid))
        if cur.rowcount == 0:
            return None
        p = self.pending(pid)
        if not self.has_record(p["user_id"]):
            self.set_guest(p["user_id"])   # they stay the guest they were while waiting
        return p

    def resolve_pending(self) -> list[tuple[int, str]]:
        """After each processed upload: an open entry whose name and class are now on the member list, and an
        approved entry whose name is, becomes a claim (when nobody else has the character). Returns (user, name)."""
        done = []
        rows = self.db.execute("SELECT * FROM claim_pending WHERE status IN ('open','approved')").fetchall()
        with self.db:
            for p in rows:
                ms = self.db.execute("SELECT guild, guid, name, class, rank_index FROM members WHERE in_guild=1 AND"
                                     " lower(name)=lower(?)", (p["name"],)).fetchall()
                if p["status"] == "open":
                    ms = [m for m in ms if (m["class"] or "").upper() == p["class"]]
                if len(ms) != 1:
                    continue
                m = ms[0]
                if self._owner(m["guild"], m["guid"]) is not None:
                    continue
                if m["rank_index"] is not None and m["rank_index"] <= self.protected_rank():
                    continue   # rule 5: this rank needs the in-game link
                if p["status"] == "open" and self.locked_until(p["user_id"], m["guild"], m["guid"]):
                    continue   # rule 4: closed for this person; an officer decides
                self.db.execute("INSERT INTO claims(guild, guid, name, discord_user_id, claimed_at) VALUES(?,?,?,?,?)",
                                (m["guild"], m["guid"], m["name"], p["user_id"], int(self.now())))
                self.db.execute("UPDATE claim_pending SET status='done' WHERE id=?", (p["id"],))
                self.db.execute("DELETE FROM guests WHERE user_id=?", (p["user_id"],))
                done.append((p["user_id"], m["name"]))
        return done

    # ------------------------------------------------------------------ what a person has

    def characters(self, user_id: int) -> list[dict[str, Any]]:
        """Links and claims together, links first, each with `verified`; approved pending entries last."""
        rows = [dict(r, verified=True) for r in self.db.execute(
            "SELECT l.guild, l.guid, l.name, m.level, m.class, m.in_guild, m.rank_name, m.last_seen FROM links l LEFT JOIN members m"
            " ON m.guild=l.guild AND m.guid=l.guid WHERE l.discord_user_id=? ORDER BY l.name", (user_id,))]
        rows += [dict(r, verified=False) for r in self.db.execute(
            "SELECT c.guild, c.guid, c.name, m.level, m.class, m.in_guild, m.rank_name, m.last_seen FROM claims c LEFT JOIN members m"
            " ON m.guild=c.guild AND m.guid=c.guid WHERE c.discord_user_id=? ORDER BY c.name", (user_id,))]
        rows += [{"guild": None, "guid": None, "name": p["name"], "level": None, "class": p["class"], "in_guild": None,
                  "verified": False, "pending": p["status"]} for p in self.pending_of(user_id)]
        return rows

    def standing(self, user_id: int, grace_days: int) -> Standing:
        """Which roles a person should have (the table in signup-instructions F3)."""
        if not self.has_record(user_id):
            return Standing("none")   # rule 7: untouched
        q = ("SELECT MAX(COALESCE(m.in_guild, 0)) FROM {t} x LEFT JOIN members m ON m.guild=x.guild AND m.guid=x.guid"
             " WHERE x.discord_user_id=?")   # None: no such character, 0: none in the guild, 1: one is
        linked, claimed = (self.db.execute(q.format(t=t), (user_id,)).fetchone()[0] for t in ("links", "claims"))
        main = self._links.main_of(user_id)
        cls = self.db.execute("SELECT class FROM members WHERE guild=? AND guid=?",
                              (main["guild"], main["guid"])).fetchone()[0] if main else None
        if linked:
            self._inside(user_id)
            return Standing("verified", rank=self._links.desired_rank(user_id)[0], cls=cls)
        member = bool(claimed) or any(p["status"] == "approved" for p in self.pending_of(user_id))
        if member and linked is None:
            self._inside(user_id)
            return Standing("member", cls=cls)
        if linked is None and claimed is None:
            return Standing("guest")
        # characters, but of the linked ones none in the guild: the grace period runs
        now = int(self.now())
        with self.db:
            self.db.execute("INSERT OR IGNORE INTO link_user_state VALUES(?,?)", (user_id, now))
        since = self.db.execute("SELECT out_since FROM link_user_state WHERE discord_user_id=?",
                                (user_id,)).fetchone()[0]
        grace = now - (since or now) <= grace_days * 86400
        if member:
            return Standing("member", cls=cls, soft=grace)
        return Standing("keep" if grace else "gone")

    def _inside(self, user_id: int) -> None:
        with self.db:
            self.db.execute("DELETE FROM link_user_state WHERE discord_user_id=?", (user_id,))
            self.db.execute("DELETE FROM signup_told WHERE user_id=?", (user_id,))

    def tell_gone(self, user_id: int) -> bool:
        """True once per time out of the guild: the private message saying why they are a guest now."""
        with self.db:
            return self.db.execute("INSERT OR IGNORE INTO signup_told VALUES(?,?)",
                                   (user_id, int(self.now()))).rowcount == 1

    def in_guild_since(self, user_id: int) -> tuple[bool, int | None]:
        """(has a character in the guild now, last time one was seen) over links and claims."""
        r = self.db.execute(
            "SELECT MAX(m.in_guild), MAX(m.last_seen) FROM members m WHERE EXISTS (SELECT 1 FROM links l WHERE"
            " l.guild=m.guild AND l.guid=m.guid AND l.discord_user_id=:u) OR EXISTS (SELECT 1 FROM claims c WHERE"
            " c.guild=m.guild AND c.guid=m.guid AND c.discord_user_id=:u)", {"u": user_id}).fetchone()
        return bool(r[0]), r[1]

    # ------------------------------------------------------------------ links win, people leave

    def on_linked(self, user_id: int, guild: str, guid: str) -> list[int]:
        """A proven link of `user_id`: any claim on that character goes (theirs becomes the link). Returns the other
        people who lost their claim, to be told (rule 2)."""
        others = [r[0] for r in self.db.execute("SELECT discord_user_id FROM claims WHERE guild=? AND guid=? AND"
                                                " discord_user_id<>?", (guild, guid, user_id))]
        with self.db:
            self.db.execute("DELETE FROM claims WHERE guild=? AND guid=?", (guild, guid))
            self.db.execute("DELETE FROM guests WHERE user_id=?", (user_id,))
        return others

    def on_links(self, user_id: int) -> list[tuple[int, str]]:
        """on_linked for every link of `user_id`: (other person, character) who lost a claim. Someone left with
        nothing becomes a guest, so their member role goes too."""
        lost = []
        for r in self.db.execute("SELECT guild, guid, name FROM links WHERE discord_user_id=?", (user_id,)).fetchall():
            lost += [(o, r["name"]) for o in self.on_linked(user_id, r["guild"], r["guid"])]
        for other, _ in lost:
            if not self.has_record(other):
                self.set_guest(other)
        return lost

    def left_server(self, user_id: int) -> None:
        with self.db:
            self.db.execute("INSERT OR IGNORE INTO signup_left VALUES(?,?)", (user_id, int(self.now())))

    def back_on_server(self, user_id: int) -> None:
        with self.db:
            self.db.execute("DELETE FROM signup_left WHERE user_id=?", (user_id,))

    def due_for_release(self, days: int = 7) -> list[int]:
        return [r[0] for r in self.db.execute("SELECT user_id FROM signup_left WHERE left_at<=?",
                                              (int(self.now()) - days * 86400,))]

    def release(self, user_id: int) -> list[str]:
        """Someone left the server more than 7 days ago (rule 6): their claims, links, pending entries, guest choice
        and sign-up state go. Returns the character names that were released."""
        names = [r[0] for r in self.db.execute("SELECT name FROM claims WHERE discord_user_id=? UNION ALL SELECT name"
                                               " FROM links WHERE discord_user_id=?", (user_id, user_id))]
        with self.db:
            for t, col in (("claims", "discord_user_id"), ("links", "discord_user_id"), ("link_mains", "discord_user_id"),
                           ("guests", "user_id"), ("signup_state", "user_id"), ("signup_left", "user_id"),
                           ("signup_told", "user_id"), ("link_user_state", "discord_user_id")):
                self.db.execute(f"DELETE FROM {t} WHERE {col}=?", (user_id,))
            self.db.execute("UPDATE claim_pending SET status='released' WHERE user_id=? AND status IN ('open','approved')",
                            (user_id,))
        return names
