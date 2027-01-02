"""Hub data outside the game (shared/schema.md 8): professions and recipes, the guild bank, alt links, the raid
organisation (sign-ups, published weeks, counts, raid nights), the guild's lists, trainers and drops. Merged into the same
SQLite file as the chat archive; several officers uploading the same data produce each row once. The rows are made by
companion/companion.py (part 6).
"""

from __future__ import annotations

import json
import sqlite3
from dataclasses import dataclass
from typing import Any, Iterable

ROW_TYPES = ("prof", "bank_tab", "bank_money", "bank_log", "altlink", "signup", "raidplan", "raidstats",
             "trainer", "drop", "calevent", "craftorder", "bankreq", "bankneeds", "poll", "bulletin", "wish",
             "raidnight")
DOC_TYPES = ROW_TYPES[10:17]      # the guild's lists (0.14.0; wish: 2026-12-26): kept whole in one table, `hub_docs`

DDL = """
CREATE TABLE IF NOT EXISTS hub_profs(
  guild TEXT NOT NULL, member TEXT NOT NULL, prof INTEGER NOT NULL, name TEXT NOT NULL, skill INTEGER, max INTEGER,
  spec INTEGER, recipes TEXT NOT NULL DEFAULT '[]', extra TEXT NOT NULL DEFAULT '[]', src TEXT, seen_at INTEGER NOT NULL,
  uploaded INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, member, prof));
CREATE TABLE IF NOT EXISTS bank_tabs(
  guild TEXT NOT NULL, tab INTEGER NOT NULL, name TEXT, read_at INTEGER NOT NULL, read_by TEXT,
  slots TEXT NOT NULL DEFAULT '[]', uploaded INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, tab));
CREATE TABLE IF NOT EXISTS bank_money(
  guild TEXT NOT NULL PRIMARY KEY, read_at INTEGER NOT NULL, copper INTEGER NOT NULL, read_by TEXT,
  uploaded INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS bank_log(
  guild TEXT NOT NULL, id TEXT NOT NULL, ts_utc INTEGER NOT NULL, stream INTEGER NOT NULL, kind TEXT NOT NULL,
  who TEXT, item_id INTEGER, count INTEGER, copper INTEGER, tab2 INTEGER, first_collector TEXT,
  uploaded INTEGER NOT NULL DEFAULT 0, posted INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, id));
CREATE INDEX IF NOT EXISTS bank_log_ts ON bank_log(guild, ts_utc);
CREATE TABLE IF NOT EXISTS alt_links(
  guild TEXT NOT NULL, alt TEXT NOT NULL, main TEXT, author TEXT, ts INTEGER NOT NULL DEFAULT 0,
  removed INTEGER NOT NULL DEFAULT 0, legacy INTEGER NOT NULL DEFAULT 0, uploaded INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, alt));
-- Raid organisation (0.9.0, docs/dev/archive/organisation-instructions.md 8): each record kept whole as the hub wrote it
-- (JSON), so a later format of the addon can read it back.
CREATE TABLE IF NOT EXISTS raid_signups(
  guild TEXT NOT NULL, member TEXT NOT NULL, name TEXT NOT NULL, at INTEGER NOT NULL, off INTEGER NOT NULL DEFAULT 0,
  rec TEXT NOT NULL, uploaded INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, member));
CREATE TABLE IF NOT EXISTS raid_plans(
  guild TEXT NOT NULL, week INTEGER NOT NULL, rev INTEGER NOT NULL, at INTEGER NOT NULL, by TEXT,
  plan TEXT NOT NULL, answers TEXT NOT NULL DEFAULT '{}', uploaded INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, week));
CREATE TABLE IF NOT EXISTS raid_stats(
  guild TEXT NOT NULL PRIMARY KEY, rev INTEGER NOT NULL, at INTEGER NOT NULL, by TEXT, stats TEXT NOT NULL,
  uploaded INTEGER NOT NULL DEFAULT 0);
-- One planned raid: who had a seat, every answer, who came (admin, 2026-12-26; shared/schema.md 8 "Raid nights").
CREATE TABLE IF NOT EXISTS raid_nights(
  guild TEXT NOT NULL, id TEXT NOT NULL, week INTEGER NOT NULL, start INTEGER NOT NULL, rec TEXT NOT NULL,
  uploaded INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (guild, id));
-- What collectors' clients saw (0.9.4, docs/dev/archive/database-instructions.md B3, B4).
CREATE TABLE IF NOT EXISTS trainer_seen(
  guild TEXT NOT NULL, spell INTEGER NOT NULL, skill INTEGER NOT NULL, seen_at INTEGER NOT NULL,
  uploaded INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (guild, spell));
CREATE TABLE IF NOT EXISTS drops(
  guild TEXT NOT NULL, id TEXT NOT NULL, ts_utc INTEGER NOT NULL, instance_id INTEGER NOT NULL, instance TEXT,
  kind TEXT, encounter_id INTEGER NOT NULL DEFAULT 0, encounter TEXT, npc INTEGER NOT NULL DEFAULT 0,
  item_id INTEGER NOT NULL, item_name TEXT, quality INTEGER, exact INTEGER NOT NULL DEFAULT 0, first_collector TEXT,
  uploaded INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (guild, id));
-- The guild's lists (0.14.0): calendar events, craft orders, bank requests and needs, polls, the bulletin; wishlists.
CREATE TABLE IF NOT EXISTS hub_docs(
  guild TEXT NOT NULL, kind TEXT NOT NULL, id TEXT NOT NULL, rev INTEGER NOT NULL DEFAULT 0,
  at INTEGER NOT NULL DEFAULT 0, gone INTEGER NOT NULL DEFAULT 0, rec TEXT NOT NULL DEFAULT '{}',
  uploaded INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (guild, kind, id));
"""


def ensure(db: sqlite3.Connection) -> None:
    db.row_factory = sqlite3.Row
    db.executescript(DDL)


@dataclass
class HubResult:
    profs: int = 0
    tabs: int = 0
    money: int = 0
    log_new: int = 0
    alts: int = 0
    signups: int = 0
    plans: int = 0
    stats: int = 0
    trainer: int = 0
    drops: int = 0
    docs: int = 0
    nights: int = 0
    skipped: int = 0

    @property
    def changed(self) -> int:
        return (self.profs + self.tabs + self.money + self.log_new + self.alts + self.signups + self.plans + self.stats
                + self.trainer + self.drops + self.docs + self.nights)

    def add(self, other: "HubResult") -> None:
        for k in self.__dataclass_fields__:
            setattr(self, k, getattr(self, k) + getattr(other, k))

    def summary(self) -> str:
        return (f"hub: professions {self.profs}, bank tabs {self.tabs}, money {self.money},"
                f" ledger +{self.log_new}, alt links {self.alts}, raid sign-ups {self.signups}, raid weeks {self.plans},"
                f" raid counts {self.stats}, trainer levels {self.trainer}, drops +{self.drops},"
                f" guild lists {self.docs}, raid nights {self.nights}")


def _int(v: Any) -> int | None:
    try:
        return int(float(v))
    except (TypeError, ValueError):
        return None


def as_dict(v: Any) -> dict[Any, Any]:
    """A table that should be a map: dict as is, list -> {1: ...}, anything else -> {}."""
    if isinstance(v, dict):
        return v
    return dict(enumerate(v, 1)) if isinstance(v, list) else {}


def _str(v: Any) -> str:
    return v if isinstance(v, str) else ""


def drop_id(inst: int, source: int, item: int, t: int) -> str:
    return f"{inst}|{source}|{item}|{t // 300}"


# ---------------------------------------------------------------------- merge

def merge(db: sqlite3.Connection, guild: str, kind: str, rows: Iterable[dict[str, Any]],
          collector: str | None) -> HubResult:
    res = HubResult()
    with db:
        for r in rows:
            merge_one(db, guild, kind, r, collector, res)
    return res


def merge_one(db: sqlite3.Connection, guild: str, kind: str, r: dict[str, Any], collector: str | None, res: HubResult) -> None:
    """One row, inside the caller's transaction."""
    fn = {"prof": _merge_prof, "bank_tab": _merge_tab, "bank_money": _merge_money, "bank_log": _merge_log,
          "altlink": _merge_alt, "signup": _merge_signup, "raidplan": _merge_plan, "raidstats": _merge_stats,
          "trainer": _merge_trainer, "drop": _merge_drop,
          "raidnight": _merge_night}.get(kind)
    if fn is None and kind in DOC_TYPES:
        def fn(db, guild, r, collector, res):
            _merge_doc(db, guild, kind, r, res)
    if fn is None:
        return
    try:
        fn(db, guild, r, collector, res)
    except (KeyError, TypeError, ValueError):
        res.skipped += 1


def _merge_prof(db, guild, r, collector, res):
    seen, src = int(r["seen"]), str(r.get("src") or "native")
    key = (guild, str(r["member"]), int(r["prof"]))
    vals = (r.get("skill"), r.get("max"), r.get("spec"), json.dumps(sorted(r.get("recipes") or [])),
            json.dumps(sorted(r.get("extra") or [])), src)
    old = db.execute("SELECT seen_at, skill, max, spec, recipes, extra, src FROM hub_profs"
                     " WHERE guild=? AND member=? AND prof=?", key).fetchone()
    if old:
        if old[0] > seen or (old[0] == seen and not (old[6] == "native" and src == "addon")):
            return
        if tuple(old)[1:] == vals:
            db.execute("UPDATE hub_profs SET seen_at=? WHERE guild=? AND member=? AND prof=?", (seen, *key))
            return
    db.execute("INSERT INTO hub_profs(guild, member, prof, name, skill, max, spec, recipes, extra, src, seen_at, uploaded)"
               " VALUES(?,?,?,?,?,?,?,?,?,?,?,0) ON CONFLICT(guild, member, prof) DO UPDATE SET name=excluded.name,"
               " skill=excluded.skill, max=excluded.max, spec=excluded.spec, recipes=excluded.recipes,"
               " extra=excluded.extra, src=excluded.src, seen_at=excluded.seen_at, uploaded=0",
               (*key, str(r.get("name") or r["member"]), *vals, seen))
    res.profs += 1


def _merge_tab(db, guild, r, collector, res):
    t, tab = int(r["t"]), int(r["tab"])
    old = db.execute("SELECT read_at FROM bank_tabs WHERE guild=? AND tab=?", (guild, tab)).fetchone()
    if old and old[0] >= t:
        return
    db.execute("INSERT INTO bank_tabs(guild, tab, name, read_at, read_by, slots, uploaded) VALUES(?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, tab) DO UPDATE SET name=excluded.name, read_at=excluded.read_at,"
               " read_by=excluded.read_by, slots=excluded.slots, uploaded=0",
               (guild, tab, r.get("name"), t, r.get("by"), json.dumps(r.get("slots") or [])))
    res.tabs += 1


def _merge_money(db, guild, r, collector, res):
    t = int(r["t"])
    old = db.execute("SELECT read_at FROM bank_money WHERE guild=?", (guild,)).fetchone()
    if old and old[0] >= t:
        return
    db.execute("INSERT INTO bank_money(guild, read_at, copper, read_by, uploaded) VALUES(?,?,?,?,0)"
               " ON CONFLICT(guild) DO UPDATE SET read_at=excluded.read_at, copper=excluded.copper,"
               " read_by=excluded.read_by, uploaded=0", (guild, t, int(r["copper"]), r.get("by")))
    res.money += 1


def _merge_log(db, guild, r, collector, res):
    cur = db.execute("INSERT OR IGNORE INTO bank_log(guild, id, ts_utc, stream, kind, who, item_id, count, copper, tab2,"
                     " first_collector) VALUES(?,?,?,?,?,?,?,?,?,?,?)",
                     (guild, str(r["id"]), int(r["t"]), int(r.get("k") or 0), str(r["ty"]), r.get("n"),
                      _int(r.get("item")), _int(r.get("c")), _int(r.get("g")), _int(r.get("t2")), collector))
    res.log_new += cur.rowcount


def _merge_alt(db, guild, r, collector, res):
    t, alt = int(r.get("t") or 0), str(r["alt"])
    vals = (r.get("main"), r.get("author"), t, int(bool(r.get("removed"))), int(bool(r.get("legacy"))))
    old = db.execute("SELECT main, author, ts, removed, legacy FROM alt_links WHERE guild=? AND alt=?",
                     (guild, alt)).fetchone()
    if old and (old[2] > t or tuple(old) == vals):
        return
    db.execute("INSERT INTO alt_links(guild, alt, main, author, ts, removed, legacy, uploaded) VALUES(?,?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, alt) DO UPDATE SET main=excluded.main, author=excluded.author, ts=excluded.ts,"
               " removed=excluded.removed, legacy=excluded.legacy, uploaded=0", (guild, alt, *vals))
    res.alts += 1


def _merge_signup(db, guild, r, collector, res):
    at, member = int(r["at"]), str(r["member"])
    old = db.execute("SELECT at FROM raid_signups WHERE guild=? AND member=?", (guild, member)).fetchone()
    if old and old[0] >= at:
        return
    db.execute("INSERT INTO raid_signups(guild, member, name, at, off, rec, uploaded) VALUES(?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, member) DO UPDATE SET name=excluded.name, at=excluded.at, off=excluded.off,"
               " rec=excluded.rec, uploaded=0",
               (guild, member, str(r.get("name") or member), at, int(bool(r.get("off"))),
                json.dumps(r.get("rec") or {}, sort_keys=True)))
    res.signups += 1


def _newest_answers(held, new):
    """{raid: {member: {"a", "t", ...}}} of both, the newest answer of each raider: a "no" after a "yes" counts."""
    out: dict[str, dict] = {}
    for side in (held, new):
        for raid, given in side.items():
            for who, a in given.items() if isinstance(given, dict) else ():
                mine = out.setdefault(raid, {})
                if isinstance(a, dict) and (who not in mine or float(a.get("t") or 0) > float(mine[who].get("t") or 0)):
                    mine[who] = a
    return out


def _merge_plan(db, guild, r, collector, res):
    """The newest plan, and the newest answer of each raider whichever upload brought it."""
    week, rev, at = int(r["week"]), int(r["rev"]), int(r.get("at") or 0)
    by, plan, given = r.get("by"), json.dumps(r["plan"], sort_keys=True), r.get("answers")
    given = given if isinstance(given, dict) else {}
    old = db.execute("SELECT rev, at, by, plan, answers FROM raid_plans WHERE guild=? AND week=?", (guild, week)).fetchone()
    answers = json.dumps(_newest_answers(json.loads(old[4]) if old else {}, given), sort_keys=True)
    if old and (old[0], old[1]) >= (rev, at):
        if old[4] == answers:
            return
        rev, at, by, plan = old[0], old[1], old[2], old[3]
    db.execute("INSERT INTO raid_plans(guild, week, rev, at, by, plan, answers, uploaded) VALUES(?,?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, week) DO UPDATE SET rev=excluded.rev, at=excluded.at, by=excluded.by,"
               " plan=excluded.plan, answers=excluded.answers, uploaded=0",
               (guild, week, rev, at, by, plan, answers))
    res.plans += 1


def _least(a, b):
    return min(x for x in (a, b) if x is not None) if (a, b) != (None, None) else None


def _most(a, b):
    return max(x for x in (a, b) if x is not None) if (a, b) != (None, None) else None


def _night_row(a: dict, b: dict) -> dict:
    out: dict[str, Any] = {k: _least(a.get(k), b.get(k)) for k in ("p", "f")}
    out |= {k: _most(a.get(k), b.get(k)) for k in ("q", "o", "l")}
    out |= {k: True for k in ("c", "on") if a.get(k) or b.get(k)}
    h: dict[str, str] = {}
    for t, v in [*as_dict(a.get("h")).items(), *as_dict(b.get("h")).items()]:
        if h.get(str(t)) != "n":
            h[str(t)] = str(v)
    if h:
        out["h"] = h
    said = [x for x in (a.get("x"), b.get("x")) if isinstance(x, dict)]
    if said:
        out["x"] = max(said, key=lambda x: (_int(x.get("at")) or 0, _str(x.get("by")) + _str(x.get("s"))))
    why = [y for y in (a.get("y"), b.get("y")) if isinstance(y, dict)]
    if why:
        out["y"] = max(why, key=lambda y: (_int(y.get("at")) or 0, _str(y.get("s"))))
    return {k: v for k, v in out.items() if v is not None}


def merge_night(a: dict, b: dict) -> dict:
    """Two collectors' records of one raid as one, field by field, as the hub does (OrgRecord.lua, Record.Merge); the
    archive keeps every answer."""
    new = max(a, b, key=lambda r: (_int(r.get("at")) or 0, _int(r.get("st")) or 0))
    out = {"id": a.get("id"), "w": a.get("w"), **{k: new.get(k) for k in ("size", "st", "en", "at")},
           "old": bool(a.get("old") and b.get("old")) or None, "gone": _most(a.get("gone"), b.get("gone")),
           "b": _least(a.get("b"), b.get("b")), "e": _most(a.get("e"), b.get("e"))}
    ra, rb = as_dict(a.get("r")), as_dict(b.get("r"))
    out["r"] = {k: _night_row(as_dict(ra.get(k)), as_dict(rb.get(k))) for k in {*ra, *rb}}
    return {k: v for k, v in out.items() if v is not None}


def _merge_night(db, guild, r, collector, res):
    rid, rec = str(r["id"]), as_dict(r["rec"])
    old = db.execute("SELECT rec FROM raid_nights WHERE guild=? AND id=?", (guild, rid)).fetchone()
    both = merge_night(json.loads(old[0]) if old else rec, rec)
    text = json.dumps(both, sort_keys=True)
    if old and old[0] == text:
        return
    db.execute("INSERT INTO raid_nights(guild, id, week, start, rec, uploaded) VALUES(?,?,?,?,?,0) ON CONFLICT(guild, id)"
               " DO UPDATE SET start=excluded.start, rec=excluded.rec, uploaded=0",
               (guild, rid, int(r["week"]), int(both["st"]), text))
    res.nights += 1


def _merge_stats(db, guild, r, collector, res):
    rev, at = int(r["rev"]), int(r.get("at") or 0)
    old = db.execute("SELECT rev, at FROM raid_stats WHERE guild=?", (guild,)).fetchone()
    if old and (old[0], old[1]) >= (rev, at):
        return
    db.execute("INSERT INTO raid_stats(guild, rev, at, by, stats, uploaded) VALUES(?,?,?,?,?,0)"
               " ON CONFLICT(guild) DO UPDATE SET rev=excluded.rev, at=excluded.at, by=excluded.by,"
               " stats=excluded.stats, uploaded=0", (guild, rev, at, r.get("by"), json.dumps(r["stats"], sort_keys=True)))
    res.stats += 1


def _merge_trainer(db, guild, r, collector, res):
    spell, skill, seen = int(r["spell"]), int(r["skill"]), int(r.get("seen") or 0)
    if not 0 < skill <= 1000 or spell <= 0:
        raise ValueError("bad trainer row")
    old = db.execute("SELECT skill, seen_at FROM trainer_seen WHERE guild=? AND spell=?", (guild, spell)).fetchone()
    if old and (old[0] == skill or old[1] >= seen):
        return
    db.execute("INSERT INTO trainer_seen(guild, spell, skill, seen_at, uploaded) VALUES(?,?,?,?,0)"
               " ON CONFLICT(guild, spell) DO UPDATE SET skill=excluded.skill, seen_at=excluded.seen_at, uploaded=0",
               (guild, spell, skill, seen))
    res.trainer += 1


def _merge_drop(db, guild, r, collector, res):
    t, inst, enc, npc, item = (int(r.get(k) or 0) for k in ("t", "inst", "enc", "npc", "item"))
    if not (t > 0 and inst > 0 and item > 0):
        raise ValueError("bad drop row")
    ids = [drop_id(inst, enc or npc, item, t + d) for d in (0, -300, 300)]   # worked out here, never trusted
    if db.execute("SELECT 1 FROM drops WHERE guild=? AND id IN (?,?,?)", (guild, *ids)).fetchone():
        return
    db.execute("INSERT INTO drops(guild, id, ts_utc, instance_id, instance, kind, encounter_id, encounter, npc, item_id,"
               " item_name, quality, exact, first_collector) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
               (guild, ids[0], t, inst, _str(r.get("iname")), _str(r.get("kind")), enc, _str(r.get("ename")), npc, item,
                _str(r.get("name")), _int(r.get("quality")), int(bool(r.get("exact"))), collector))
    res.drops += 1


# how far along an order or a request is: decides when two collectors' rows carry the same second
_STATE = {"open": 0, "accepted": 1, "mats": 2, "done": 3, "declined": 3, "cancelled": 3}


def _merge_doc(db, guild, kind, r, res):
    """One row of a guild list. What replaces what is the hub's own rule for that list (shared/schema.md 8)."""
    did, rev, at, gone, rec = str(r["id"]), int(r.get("rev") or 0), int(r.get("at") or 0), int(bool(r.get("gone"))), r["rec"]
    if not isinstance(rec, dict) or not did or len(did) > 80:
        raise ValueError("bad list row")
    if kind == "poll":                              # when the file with these votes was saved; 0 from companions before 0.16
        rec = {**rec, "seen": int(r.get("seen") or 0)}
    old = db.execute("SELECT rev, at, gone, rec FROM hub_docs WHERE guild=? AND kind=? AND id=?", (guild, kind, did)).fetchone()
    if old:
        was = json.loads(old["rec"])
        if old["gone"]:
            return                                  # deleted in the game: a client that missed it does not bring it back
        if kind in ("craftorder", "bankreq"):
            if (at, _STATE.get(rec.get("st"), 0)) <= (old["at"], _STATE.get(was.get("st"), 0)):
                return
        elif kind == "wish":                        # one list per character: the newer one; of the same time the longer one
            if (at, len(rec.get("w") or ())) <= (old["at"], len(was.get("w") or ())):   # (a client until 0.16.0 cuts it)
                return
        elif kind in ("bulletin", "bankneeds"):     # the whole board: the higher revision
            if rev <= old["rev"]:
                return
        elif not gone:
            new = dict(rec if rev > old["rev"] else was)
            if kind == "calevent":                  # each member's newest answer, from whoever heard it
                new["rsvps"] = dict(as_dict(was.get("rsvps")))
                for k, v in as_dict(rec.get("rsvps")).items():
                    if (_int(as_dict(v).get("ts")) or 0) > (_int(as_dict(new["rsvps"].get(k)).get("ts")) or -1):
                        new["rsvps"][k] = v
            else:                                   # a vote carries no time: the file that was saved last counts
                seen_before = int(was.get("seen") or 0)
                older, newer = (was, rec) if rec["seen"] >= seen_before else (rec, was)
                new["votes"] = {**as_dict(older.get("votes")), **as_dict(newer.get("votes"))}
                new["seen"] = max(rec["seen"], seen_before)
                new["closed"] = bool(was.get("closed") or rec.get("closed"))
            rec, rev, at = new, max(rev, old["rev"]), max(at, old["at"])
    text = json.dumps(rec, sort_keys=True)
    if old and (old["rev"], old["at"], old["gone"], old["rec"]) == (rev, at, gone, text):
        return
    db.execute("INSERT INTO hub_docs(guild, kind, id, rev, at, gone, rec, uploaded) VALUES(?,?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, kind, id) DO UPDATE SET rev=excluded.rev, at=excluded.at, gone=excluded.gone,"
               " rec=excluded.rec, uploaded=0", (guild, kind, did, rev, at, gone, text))
    res.docs += 1


