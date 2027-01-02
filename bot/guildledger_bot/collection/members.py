"""What members' companions send (admin, 2026-12-31). Everybody can change a file on their own PC, so the bot believes a
member only about themselves:

- their OWN characters' raid sign-up, wishlist and professions count at once, like an officer's upload;
- what every guild member sees (guild chat, guild bank, boss drops) is kept apart in the table `unconfirmed` until an
  officer's upload shows the same (`settle`). The website marks it, Discord and the game never get it;
- everything else is thrown away: points, loot, ranks, raid plans, link codes, keys, deletions, officer chat.

The way in: companion -> the website's `POST /api/upload` (personal key) -> `web.db` table `member_uploads` -> here. The
rows are the ones of shared/schema.md 4 and 8; section 11 describes this file's tables. Pure database logic, no Discord.
"""

from __future__ import annotations

import json
import logging
import re
import sqlite3
import time
from contextlib import closing
from pathlib import Path
from typing import Any

from ..archive import hubdata
from ..archive.store import MERGE_WINDOW
from . import ingest

log = logging.getLogger(__name__)
SWITCH = "sw_member_upload"      # the website's switch for all of it
AHEAD = 600                      # s: a clock may run this far ahead, a later time is not taken
CHAT_BACK = 14 * 86400           # s: older chat is not taken
KEEP = 30 * 86400                # s: what no officer's upload confirmed by then goes
MOST = 5000                      # unconfirmed rows of one person; the oldest go first
SHARED = ("chat", "bank_tab", "bank_money", "bank_log", "drop")
_ODD = re.compile(r"[\x00-\x1f\x7f|]")

_DDL = """
CREATE TABLE IF NOT EXISTS unconfirmed(
  guild TEXT NOT NULL, kind TEXT NOT NULL, id TEXT NOT NULL, user_id INTEGER NOT NULL, name TEXT NOT NULL, t INTEGER NOT NULL,
  received_at INTEGER NOT NULL, rec TEXT NOT NULL, PRIMARY KEY (guild, kind, id, user_id));
CREATE TABLE IF NOT EXISTS from_members(
  guild TEXT NOT NULL, kind TEXT NOT NULL, member TEXT NOT NULL, at INTEGER NOT NULL, PRIMARY KEY (guild, kind, member));
"""


def ensure(db: sqlite3.Connection) -> None:
    db.executescript(_DDL)


def mkey(name: Any) -> str:
    return str(name or "").split("-", 1)[0].strip().lower()


# ---------------------------------------------------------------------- checking one row
# Each function gives back a new row with only the known fields, or None when anything is odd.

def _num(v: Any, low: int, high: int) -> int | None:
    return v if type(v) is int and low <= v <= high else None


def _name(v: Any, most: int = 48) -> str | None:
    return v if isinstance(v, str) and 2 <= len(v) <= most and not _ODD.search(v) else None


def _time(v: Any, now: int) -> int | None:
    return _num(v, 1_500_000_000, now + AHEAD)


def _signup(r: dict, now: int) -> dict | None:
    """The hub's own rules (Features/Raids/Org.lua, Org.Validate). One an officer changed (`x`) comes from officers."""
    rec = r.get("rec")
    if not isinstance(rec, dict) or "x" in rec or _num(rec.get("v"), 1, 99) is None or _time(rec.get("at"), now) is None:
        return None
    out: dict[str, Any] = {"v": rec["v"], "at": rec["at"]}
    if rec.get("web") is True:
        out["web"] = True
    alts = {k: rec[k] for k in ("a1", "a2", "a3", "a4", "a5") if _name(rec.get(k), 60)}
    if _num(rec.get("p"), 0, 3) is not None:
        alts["p"] = rec["p"]
    if rec.get("off") is True:
        return {"at": rec["at"], "off": True, "rec": {**out, **alts, "off": True}}

    def fits(key: str, pattern: str) -> bool:
        return isinstance(rec.get(key), str) and re.fullmatch(pattern, rec[key]) is not None
    if not fits("r", "[THD]{1,3}") or len(set(rec["r"])) != len(rec["r"]) or not fits("w", "[WCBN]{7}") \
            or _num(rec.get("s"), 1, 7) is None or _num(rec.get("n"), 1, 7) is None:
        return None
    out |= {k: rec[k] for k in ("r", "w", "s", "n")}
    out["ok"] = rec["ok"] if _time(rec.get("ok"), now) else rec["at"]
    if _num(rec.get("f"), 1_500_000_000, rec["at"]):
        out["f"] = rec["f"]
    out |= {k: True for k in ("l", "e") if rec.get(k) is True}
    out |= {k: rec[k] for k in ("b", "b2", "b3") if _name(rec.get(k))}
    if rec.get("m") in ("C", "R", "CR"):
        out["m"] = rec["m"]
    if fits("h", r"([01]\d|2[0-3]){2}") and rec["h"][:2] != rec["h"][2:]:
        out["h"] = rec["h"]
    dates = rec.get("d")
    if isinstance(dates, dict) and 0 < len(dates) <= 20:
        days = {k: v for k, v in dates.items() if re.fullmatch(r"20\d{6}", k, re.ASCII) and v in ("W", "C", "B", "N")}
        if days:
            out["d"] = days
    out |= {k: rec[k] for k in ("d2", "d3") if fits(k, r"20\d{6}[WCBN-]{1,52}")}     # the dates after the first 20
    return {"at": rec["at"], "off": False, "rec": {**out, **alts}}


def _wish(r: dict, now: int) -> dict | None:
    rec = r.get("rec")
    if not isinstance(rec, dict) or _time(r.get("at"), now) is None or not isinstance(rec.get("w"), list):
        return None
    items = list(dict.fromkeys(abs(i) for i in rec["w"][:60] if _num(i, -9_999_999, 9_999_999)))    # negative: off spec until 0.16.0
    out: dict[str, Any] = {"w": items}
    held = rec.get("r")                                     # item, since when, item, since when, ...
    if isinstance(held, list) and len(held) <= 120:
        pairs = [(i, t) for i, t in zip(held[::2], held[1::2]) if type(i) is int and i in items and _time(t, now)]
        if pairs:
            out["r"] = [n for pair in pairs for n in pair]
    return {"at": r["at"], "rec": out}


def _prof(r: dict, now: int) -> dict | None:
    if _num(r.get("prof"), 1, 9_999_999) is None or _time(r.get("seen"), now) is None:
        return None

    def spells(v: Any) -> list[int]:
        return [i for i in v if _num(i, 1, 9_999_999)][:1000] if isinstance(v, list) else []
    return {"prof": r["prof"], "seen": r["seen"], "src": "addon" if r.get("src") == "addon" else "native",
            **{k: _num(r.get(k), 0, 9_999_999) for k in ("skill", "max", "spec")},
            "recipes": spells(r.get("recipes")), "extra": spells(r.get("extra"))}


def _shared(kind: str, r: dict, now: int) -> tuple[str, int, dict] | None:
    """(id, time, the checked row) of something every guild member can see."""
    t = _time(r.get("t"), now)
    if t is None:
        return None
    if kind == "chat":
        rid, author, text = r.get("id"), _name(r.get("a"), 60), r.get("m")
        if r.get("s", "g") != "g" or t < now - CHAT_BACK or not isinstance(rid, str) or not 0 < len(rid) <= 80 or not author \
                or not isinstance(text, str) or not 0 < len(text) <= 1000 or "!link" in text.lower():
            return None                                     # "!link" would link the character of whoever is named as author
        return rid, t, {"a": author, "g": _name(r.get("g"), 60), "m": text, "fd": r.get("fd") is True}
    if kind == "bank_tab":
        tab, slots = _num(r.get("tab"), 1, 20), r.get("slots")
        if tab is None or not isinstance(slots, list) or len(slots) > 120:
            return None
        good = [s for s in slots if isinstance(s, list) and len(s) == 3 and _num(s[0], 1, 200) and _num(s[1], 1, 9_999_999)
                and _num(s[2], 1, 9_999)]
        return str(tab), t, {"name": _name(r.get("name"), 60) or "", "slots": good}
    if kind == "bank_money":
        copper = _num(r.get("copper"), 0, 10 ** 12)
        return None if copper is None else ("money", t, {"copper": copper})
    if kind == "bank_log":
        rid = r.get("id")
        if not isinstance(rid, str) or not re.fullmatch(r"[0-9a-f]{16}(#\d{1,3})?", rid) \
                or not isinstance(r.get("ty"), str) or not re.fullmatch(r"[a-z]{1,12}", r["ty"]):
            return None
        return rid, t, {"ty": r["ty"], "n": _name(r.get("n"), 60) or "", "k": _num(r.get("k"), 0, 20) or 0,
                        "item": _num(r.get("item"), 1, 9_999_999), "c": _num(r.get("c"), 1, 99_999),
                        "g": _num(r.get("g"), 0, 10 ** 12)}
    inst, item = _num(r.get("inst"), 1, 99_999), _num(r.get("item"), 1, 9_999_999)
    enc, npc = _num(r.get("enc"), 0, 9_999_999) or 0, _num(r.get("npc"), 0, 9_999_999) or 0
    if inst is None or item is None:
        return None
    return hubdata.drop_id(inst, enc or npc, item, t), t, {
        "inst": inst, "item": item, "enc": enc, "npc": npc, "ename": _name(r.get("ename"), 80) or "", "iname": _name(r.get("iname"), 80) or ""}


# ---------------------------------------------------------------------- taking an upload

def characters(db: sqlite3.Connection, user_id: int) -> dict[str, dict[str, str]]:
    """The person's linked characters that are in the guild: {guild: {member key: name}}, their main first."""
    out: dict[str, dict[str, str]] = {}
    try:
        rows = db.execute("SELECT l.guild, m.name FROM links l JOIN members m ON m.guild=l.guild AND m.guid=l.guid"
                          " LEFT JOIN link_mains k ON k.discord_user_id=l.discord_user_id AND k.guild=l.guild AND k.guid=l.guid"
                          " WHERE l.discord_user_id=? AND m.in_guild=1 ORDER BY k.guid IS NULL, l.linked_at", (user_id,)).fetchall()
    except sqlite3.OperationalError:                        # nobody has linked anything yet
        return out
    for guild, name in rows:
        out.setdefault(guild, {})[mkey(name)] = name
    return out


def take(db: sqlite3.Connection, user_id: int, data: bytes, now: int) -> str:
    """One upload of one member. Returns a line for the log: numbers only."""
    mine = characters(db, user_id)
    guilds = ingest.decode(data, None)
    counts = {"own": 0, "unconfirmed": 0, "dropped": 0}
    for guild, rows in guilds.items():
        own = mine.get(guild)
        everything = [("chat", r) for r in rows.chat] + rows.hub
        counts["dropped"] += len(rows.events) + len(rows.links) + len(rows.loot) + (rows.roster is not None)
        if not own:
            counts["dropped"] += len(everything)
            continue
        with db:
            for kind, r in everything:
                try:
                    done = _take_own(db, guild, own, kind, r, now) if kind in ("signup", "wish", "prof") else \
                        _keep_apart(db, guild, user_id, next(iter(own.values())), kind, r, now) if kind in SHARED else None
                except (TypeError, ValueError, OverflowError):
                    done = None
                counts[done or "dropped"] += 1
            db.execute("DELETE FROM unconfirmed WHERE user_id=? AND rowid NOT IN (SELECT rowid FROM unconfirmed WHERE user_id=?"
                       " ORDER BY t DESC LIMIT ?)", (user_id, user_id, MOST))
        settle(db, guild, now)
    return ", ".join(f"{k} {n}" for k, n in counts.items())


def _take_own(db, guild: str, own: dict[str, str], kind: str, r: dict, now: int) -> str | None:
    member = r.get("id") if kind == "wish" else r.get("member")
    row = {"signup": _signup, "wish": _wish, "prof": _prof}[kind](r, now) if member in own else None
    if row is None:
        return None
    row |= {"id": member} if kind == "wish" else {"member": member, "name": own[member]}
    res = hubdata.HubResult()
    hubdata.merge_one(db, guild, kind, row, None, res)
    if res.changed and kind != "prof":
        # The website goes on offering it to officers' companions until an officer's game has it.
        db.execute("INSERT OR REPLACE INTO from_members(guild, kind, member, at) VALUES(?,?,?,?)", (guild, kind, member, row["at"]))
    return "own"


def _keep_apart(db, guild: str, user_id: int, name: str, kind: str, r: dict, now: int) -> str | None:
    row = _shared(kind, r, now)
    if row is None:
        return None
    rid, t, rec = row
    db.execute("INSERT INTO unconfirmed(guild, kind, id, user_id, name, t, received_at, rec) VALUES(?,?,?,?,?,?,?,?)"
               " ON CONFLICT(guild, kind, id, user_id) DO UPDATE SET name=excluded.name, t=excluded.t, received_at=excluded.received_at,"
               " rec=excluded.rec WHERE excluded.t>=unconfirmed.t",
               (guild, kind, rid, user_id, name, t, now, json.dumps(rec, ensure_ascii=False)))
    return "unconfirmed"


# ---------------------------------------------------------------------- an officer's upload has the last word

def officer_has(db: sqlite3.Connection, guild: str, rows: list[tuple[str, dict]]) -> None:
    """The sign-ups and wishlists that an officer's game has: they no longer wait to get there."""
    with db:
        for kind, r in rows:
            if kind in ("signup", "wish") and type(r.get("at")) is int:
                db.execute("DELETE FROM from_members WHERE guild=? AND kind=? AND member=? AND at<=?",
                           (guild, kind, str(r.get("id") if kind == "wish" else r.get("member")), r["at"]))


def settle(db: sqlite3.Connection, guild: str, now: int | None = None) -> int:
    """After every upload: what the officers' data has now, or knows better, leaves `unconfirmed`. A chat line that an
    officer's game saw without its text gets the text, when everybody who sent it says the same. Returns how many left."""
    now = int(time.time()) if now is None else now
    gone: list[int] = []
    with db:
        n = db.execute("DELETE FROM unconfirmed WHERE received_at<?", (now - KEEP,)).rowcount
        lines: dict[str, list[tuple[int, str, dict]]] = {}
        for rowid, kind, rid, name, t, rec in db.execute(
                "SELECT rowid, kind, id, name, t, rec FROM unconfirmed WHERE guild=? ORDER BY received_at", (guild,)).fetchall():
            if kind == "chat":
                lines.setdefault(rid, []).append((rowid, name, {**json.loads(rec), "t": t}))
            elif kind == "bank_tab":
                if db.execute("SELECT 1 FROM bank_tabs WHERE guild=? AND tab=? AND read_at>=?", (guild, int(rid), t)).fetchone():
                    gone.append(rowid)
            elif kind == "bank_money":
                if db.execute("SELECT 1 FROM bank_money WHERE guild=? AND read_at>=?", (guild, t)).fetchone():
                    gone.append(rowid)
            elif kind == "bank_log":
                if db.execute("SELECT 1 FROM bank_log WHERE guild=? AND id=?", (guild, rid)).fetchone():
                    gone.append(rowid)
            else:
                r = json.loads(rec)
                ids = [hubdata.drop_id(r["inst"], r["enc"] or r["npc"], r["item"], t + d) for d in (0, -300, 300)]
                if db.execute("SELECT 1 FROM drops WHERE guild=? AND id IN (?,?,?)", (guild, *ids)).fetchone():
                    gone.append(rowid)
        for rid, said in lines.items():
            if _settle_line(db, guild, rid, said):
                gone += [rowid for rowid, _, _ in said]
        db.executemany("DELETE FROM unconfirmed WHERE rowid=?", [(r,) for r in gone])
    return n + len(gone)


def _settle_line(db, guild: str, rid: str, said: list[tuple[int, str, dict]]) -> bool:
    """True when the officers' data has this line, so that the members' copies can go."""
    have = db.execute("SELECT author, guid, text FROM chat WHERE guild=? AND stream='g' AND id=?", (guild, rid)).fetchone()
    if have is None:                                        # an officer's game may have seen it without the server's number
        r = said[0][2]
        return db.execute("SELECT 1 FROM chat WHERE guild=? AND stream='g' AND author=? AND text=? AND ts_utc BETWEEN ? AND ?",
                          (guild, r["a"], r["m"], r["t"] - MERGE_WINDOW, r["t"] + MERGE_WINDOW)).fetchone() is not None
    right = [(name, r) for _, name, r in said if r["a"] == have["author"] or (r["g"] and r["g"] == have["guid"])]
    if have["text"] is None and right and len({r["m"] for _, r in right}) == 1:
        db.execute("UPDATE chat SET text=?, src='live', relayed_by=?, posted=0, uploaded=0 WHERE guild=? AND stream='g' AND id=?",
                   (right[0][1]["m"], right[0][0], guild, rid))
    elif have["text"] is None and right:
        return False                                        # two members say different things: it stays without its text
    return True


# ---------------------------------------------------------------------- from the website's database

class MemberUploads:
    """What the website took in and left in `web.db`, one upload after the other."""

    def __init__(self, db: sqlite3.Connection, web_path: Path, now=time.time):
        self.db, self.web_path, self.now = db, Path(web_path), now
        ensure(db)

    def _web(self) -> sqlite3.Connection | None:
        if not self.web_path.is_file():
            return None
        return sqlite3.connect(f"{self.web_path.resolve().as_uri()}?mode=rw", uri=True, timeout=5)

    def switched_on(self) -> bool:
        web = self._web()
        if web is None:
            return False
        with closing(web):
            r = web.execute("SELECT value FROM settings WHERE key=?", (SWITCH,)).fetchone()
        return bool(r and r[0] == "1")

    def run(self, most: int = 50) -> int:
        web = self._web()
        if web is None:
            return 0
        n = 0
        with closing(web):
            try:
                waiting = [r[0] for r in web.execute("SELECT id FROM member_uploads ORDER BY id LIMIT ?", (most,))]
            except sqlite3.OperationalError:                # a website from before this
                return 0
            for uid in waiting:
                user, data = web.execute("SELECT user_id, data FROM member_uploads WHERE id=?", (uid,)).fetchone()
                try:
                    log.info("member upload from %s: %s", user, take(self.db, user, data, int(self.now())))
                except ingest.Rejected as e:
                    log.warning("member upload from %s rejected: %s", user, e)
                except (TypeError, ValueError, KeyError, AttributeError, OverflowError) as e:   # one odd file must not hold up the rest
                    log.warning("member upload from %s cannot be read: %s", user, type(e).__name__)
                with web:                                   # only after it is in the archive; taking one twice changes nothing
                    web.execute("DELETE FROM member_uploads WHERE id=?", (uid,))
                n += 1
        return n
