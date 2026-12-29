"""Hub data outside the game (shared/schema.md 8): every member's professions and recipes, the guild bank (tabs,
money, ledger), the officers' alt links, and the raid organisation (sign-ups, published weeks, counts; 0.9.0), read from Amazing Hub's own SavedVariables file (AmazingHub.lua) and
merged into the same SQLite file as the chat archive. Companion and bot use the same tables and merge rules, so
several collectors uploading the same data produce each row once. Same pattern as loot.py (section 7).

Nothing here is needed for chat or roster logging: a missing or unreadable AmazingHub.lua only skips this part.
"""

from __future__ import annotations

import hashlib
import json
import logging
import sqlite3
from dataclasses import dataclass
from typing import Any, Iterable

from .loot import hub_guilds, match_guild
from .svparse import as_dict, as_list

log = logging.getLogger(__name__)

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


def _str(v: Any) -> str:
    return v if isinstance(v, str) else ""


def name_of(key: str) -> str:
    """The character name of a hub member key "<Name>-<Realm>": what comes before the first hyphen (Forever
    names never hold one; the surname is separated by a space and kept)."""
    return key.split("-", 1)[0].strip()


def member_of(key: str) -> str:
    return name_of(key).lower()


def _ids(v: Any) -> list[int]:
    out = {_int(x) for x in as_list(v)} | {_int(x) for x in as_dict(v).values() if not isinstance(x, (dict, list))}
    return sorted(x for x in out if x and x > 0)


def log_id(k: int, t: int, ty: str, n: str, item: int | None, c: int | None, g: int | None, t2: int | None) -> str:
    raw = "|".join(str(x if x is not None else "") for x in (k, t, ty, n, item, c, g, t2))
    return hashlib.sha1(raw.encode("utf-8")).hexdigest()[:16]


def drop_id(inst: int, source: int, item: int, t: int) -> str:
    return f"{inst}|{source}|{item}|{t // 300}"


# ---------------------------------------------------------------------- AmazingHub.lua -> upload rows

def rows_from_hub(gdb: dict[str, Any]) -> dict[str, list[dict[str, Any]]]:
    """Upload rows (shared/schema.md 8) from one guild's Amazing Hub db."""
    out: dict[str, list[dict[str, Any]]] = {k: [] for k in ROW_TYPES}
    for key, rec in as_dict(gdb.get("professions")).items():
        if not isinstance(key, str) or not isinstance(rec, dict):
            continue
        seen, src = _int(rec.get("ts")) or 0, _str(rec.get("src")) or "native"
        for line, e in as_dict(rec.get("profs")).items():
            prof = _int(line)
            if not prof:
                continue
            e = e if isinstance(e, dict) else {}
            out["prof"].append({"member": member_of(key), "name": name_of(key), "prof": prof,
                                "skill": _int(e.get("rank")), "max": _int(e.get("max")), "spec": _int(e.get("spec")),
                                "recipes": _ids(e.get("recipes")), "extra": _ids(e.get("extra")), "src": src,
                                "seen": seen})
    bank = as_dict(gdb.get("guildBank"))
    tabs = bank.get("tabs")
    tab_items = list(enumerate(tabs, 1)) if isinstance(tabs, list) else list(as_dict(tabs).items())
    for idx, t in tab_items:
        tab, t = _int(idx), t if isinstance(t, dict) else None
        if not tab or not t or not _int(t.get("ts")):
            continue
        slot_items = list(enumerate(t["slots"], 1)) if isinstance(t.get("slots"), list) else list(as_dict(t.get("slots")).items())
        slots = []
        for s, v in slot_items:
            if isinstance(v, dict) and _int(v.get("id")) and _int(s):
                slots.append([_int(s), _int(v.get("id")), _int(v.get("c")) or 1])
        slots.sort()
        out["bank_tab"].append({"tab": tab, "name": _str(t.get("name")), "t": _int(t.get("ts")),
                                "by": _str(t.get("by")), "slots": slots})
    if _int(bank.get("moneyTs")) and _int(bank.get("moneyNow")) is not None:
        out["bank_money"].append({"t": _int(bank.get("moneyTs")), "copper": _int(bank.get("moneyNow")),
                                  "by": _str(bank.get("moneyBy"))})
    seen_ids: dict[str, int] = {}
    for e in as_list(bank.get("ledger")):
        if not isinstance(e, dict) or _int(e.get("t")) is None or not _str(e.get("ty")):
            continue
        k, t, ty, n = _int(e.get("k")) or 0, _int(e.get("t")), _str(e.get("ty")), _str(e.get("n"))
        item, c, g, t2 = _int(e.get("id")), _int(e.get("c")), _int(e.get("g")), _int(e.get("t2"))
        # Two equal deposits in one hour are two lines in the hub's ledger: the second gets "#2", and so on
        # (the hub syncs its ledger, so every client holds the same lines in the same order).
        lid = log_id(k, t, ty, n, item, c, g, t2)
        seen_ids[lid] = seen_ids.get(lid, 0) + 1
        if seen_ids[lid] > 1:
            lid = f"{lid}#{seen_ids[lid]}"
        out["bank_log"].append({"id": lid, "k": k, "t": t, "ty": ty, "n": n,
                                "item": item, "c": c, "g": g, "t2": t2})
    for alt, e in as_dict(as_dict(gdb.get("altSync")).get("links")).items():
        if not isinstance(alt, str) or not isinstance(e, dict):
            continue
        out["altlink"].append({"alt": alt, "main": _str(e.get("main")) or None, "author": _str(e.get("author")),
                               "t": _int(e.get("ts")) or 0, "removed": bool(e.get("removed")),
                               "legacy": bool(e.get("legacy"))})
    org = as_dict(gdb.get("org"))
    for key, e in as_dict(org.get("signups")).items():
        rec = as_dict(as_dict(e).get("rec"))
        if not isinstance(key, str) or not _int(rec.get("at")):
            continue
        out["signup"].append({"member": member_of(key), "name": name_of(key), "at": _int(rec.get("at")),
                              "off": bool(rec.get("off")), "rec": rec})
    for wk, doc in as_dict(org.get("plans")).items():
        doc = as_dict(doc)
        week, rev = _int(wk), _int(doc.get("rev"))
        if not week or not rev or not isinstance(doc.get("v"), dict):
            continue
        answers = as_dict(as_dict(org.get("answers")).get(wk)) or as_dict(as_dict(org.get("answers")).get(week))
        out["raidplan"].append({"week": week, "rev": rev, "at": _int(doc.get("at")) or 0, "by": _str(doc.get("by")),
                                "plan": doc["v"], "answers": answers})
    stats = as_dict(org.get("statsDoc"))
    if _int(stats.get("rev")) and isinstance(stats.get("v"), dict):
        out["raidstats"].append({"rev": _int(stats.get("rev")), "at": _int(stats.get("at")) or 0,
                                 "by": _str(stats.get("by")), "stats": stats["v"]})
    for rid, rec in as_dict(org.get("nights")).items():
        rec = as_dict(rec)
        if isinstance(rid, str) and rec.get("id") == rid and _int(rec.get("w")) and _int(rec.get("st")):
            out["raidnight"].append({"id": rid, "week": _int(rec.get("w")), "rec": rec})
    seen = as_dict(gdb.get("packSeen"))
    for spell, skill in as_dict(seen.get("trainer")).items():
        if _int(spell) and _int(skill):
            out["trainer"].append({"spell": _int(spell), "skill": _int(skill), "seen": _int(seen.get("trainerAt")) or 0})
    for d in as_list(seen.get("drops")):
        d = as_dict(d)
        t, inst, enc, npc = (_int(d.get(k)) or 0 for k in ("t", "i", "e", "c"))
        if not t or not inst:
            continue
        for it in as_list(d.get("items")):
            it = as_list(it)
            item = _int(it[0]) if it else None
            if item:
                out["drop"].append({"id": drop_id(inst, enc or npc, item, t), "t": t, "inst": inst,
                                    "iname": _str(d.get("n")), "kind": _str(d.get("k")), "enc": enc,
                                    "ename": _str(d.get("b")), "npc": npc, "item": item,
                                    "quality": _int(it[1]) if len(it) > 1 else None,
                                    "name": _str(it[2]) if len(it) > 2 else "", "exact": int(_int(d.get("x")) == 1)})
    _lists_from_hub(gdb, out)
    return out


def _pick(d: dict[str, Any], *keys: str) -> dict[str, Any]:
    """The plain values of `keys` that are there (no tables)."""
    return {k: d[k] for k in keys if isinstance(d.get(k), (str, int, float, bool))}


def _lists_from_hub(gdb: dict[str, Any], out: dict[str, list[dict[str, Any]]]) -> None:
    """The guild's lists (shared/schema.md 8, "Guild lists"). Only the named fields leave the PC."""
    revs = as_dict(as_dict(gdb.get("sync")).get("rev"))

    def rev(domain: str, key: str) -> int:
        return _int(as_dict(revs.get(domain)).get(key)) or 0

    cal = as_dict(gdb.get("calendar"))
    gone = as_dict(cal.get("deleted"))
    for eid, e in as_dict(cal.get("events")).items():
        if not isinstance(eid, str) or eid in gone or not isinstance(e, dict) or not _int(e.get("when")):
            continue
        rec = _pick(e, "title", "when", "size", "note", "kind", "author", "createdAt", "canceled")
        rec["rsvps"] = {k: _pick(v, "name", "status", "role", "ts") for k, v in as_dict(e.get("rsvps")).items()
                        if isinstance(k, str) and isinstance(v, dict) and not v.get("ally")}
        out["calevent"].append({"id": eid, "rev": rev("event", eid), "at": _int(e.get("createdAt")) or 0, "rec": rec})
    for eid, ts in gone.items():
        if isinstance(eid, str):
            out["calevent"].append({"id": eid, "rev": rev("event", eid), "at": _int(ts) or 0, "gone": True, "rec": {}})
    for oid, o in as_dict(gdb.get("craftOrders")).items():
        if isinstance(oid, str) and isinstance(o, dict) and _int(o.get("item")) and _str(o.get("who")):
            out["craftorder"].append({"id": oid, "at": _int(o.get("at")) or 0, "rec": _pick(
                o, "who", "item", "n", "mode", "tip", "note", "to", "st", "cr", "ts", "at")})
    bank = as_dict(gdb.get("guildBank"))
    for rid, q in as_dict(bank.get("requests")).items():
        if isinstance(rid, str) and isinstance(q, dict) and _int(q.get("item")) and _str(q.get("who")):
            out["bankreq"].append({"id": rid, "at": _int(q.get("at")) or 0,
                                   "rec": _pick(q, "who", "item", "n", "note", "st", "by", "ts", "at")})
    for key, r in as_dict(as_dict(gdb.get("wishBook")).get("lists")).items():
        if isinstance(key, str) and _int(as_dict(r).get("at")):
            rec = {k: [i for i in map(_int, as_list(r.get(k))) if i] for k in ("w", "r")}   # r: item, since when, ... (soft reserves)
            out["wish"].append({"id": member_of(key), "at": _int(r["at"]), "rec": rec if rec["r"] else {"w": rec["w"]}})
    raw = bank.get("needs")
    needs = {str(_int(i)): _pick(v, "n", "note", "by", "ts")
             for i, v in (enumerate(raw, 1) if isinstance(raw, list) else as_dict(raw).items())
             if _int(i) and isinstance(v, dict) and _int(v.get("n"))}
    if needs or rev("gbankneed", "needs"):
        out["bankneeds"].append({"id": "needs", "rev": rev("gbankneed", "needs"), "rec": {"needs": needs}})
    for pid, p in as_dict(as_dict(gdb.get("polls")).get("list")).items():
        options = [x for x in as_list(as_dict(p).get("options")) if isinstance(x, str)]
        if not isinstance(pid, str) or not _str(as_dict(p).get("question")) or len(options) < 2:
            continue
        rec = {**_pick(p, "question", "author", "ts", "closed"), "options": options}
        rec["votes"] = {k: _int(v) for k, v in as_dict(p.get("votes")).items() if isinstance(k, str) and _int(v)}
        out["poll"].append({"id": pid, "rev": rev("poll", pid), "at": _int(p.get("ts")) or 0, "rec": rec})
    notes = [_pick(m, "id", "text", "author", "ts", "exp") for m in as_list(as_dict(gdb.get("bulletin")).get("messages"))
             if isinstance(m, dict) and _str(m.get("text"))]
    if notes or rev("bulletin", "board"):
        out["bulletin"].append({"id": "board", "rev": rev("bulletin", "board"), "rec": {"messages": notes}})


# ---------------------------------------------------------------------- merge (companion and bot)

def merge(db: sqlite3.Connection, guild: str, kind: str, rows: Iterable[dict[str, Any]],
          collector: str | None) -> HubResult:
    res = HubResult()
    fn = {"prof": _merge_prof, "bank_tab": _merge_tab, "bank_money": _merge_money, "bank_log": _merge_log,
          "altlink": _merge_alt, "signup": _merge_signup, "raidplan": _merge_plan, "raidstats": _merge_stats,
          "trainer": _merge_trainer, "drop": _merge_drop,
          "raidnight": _merge_night}.get(kind)
    if fn is None and kind in DOC_TYPES:
        def fn(db, guild, r, collector, res):
            _merge_doc(db, guild, kind, r, res)
    if fn is None:
        return res
    with db:
        for r in rows:
            try:
                fn(db, guild, r, collector, res)
            except (KeyError, TypeError, ValueError):
                res.skipped += 1
    return res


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


def _merge_plan(db, guild, r, collector, res):
    week, rev, at = int(r["week"]), int(r["rev"]), int(r.get("at") or 0)
    answers = json.dumps(r.get("answers") or {}, sort_keys=True)
    old = db.execute("SELECT rev, at, answers FROM raid_plans WHERE guild=? AND week=?", (guild, week)).fetchone()
    if old and (old[0], old[1]) > (rev, at):
        return
    if old and (old[0], old[1]) == (rev, at) and len(old[2]) >= len(answers):
        return   # the same week, no answers more than held
    db.execute("INSERT INTO raid_plans(guild, week, rev, at, by, plan, answers, uploaded) VALUES(?,?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, week) DO UPDATE SET rev=excluded.rev, at=excluded.at, by=excluded.by,"
               " plan=excluded.plan, answers=excluded.answers, uploaded=0",
               (guild, week, rev, at, r.get("by"), json.dumps(r["plan"], sort_keys=True), answers))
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
    old = db.execute("SELECT rev, at, gone, rec FROM hub_docs WHERE guild=? AND kind=? AND id=?", (guild, kind, did)).fetchone()
    if old:
        was = json.loads(old["rec"])
        if old["gone"]:
            return                                  # deleted in the game: a client that missed it does not bring it back
        if kind in ("craftorder", "bankreq"):
            if (at, _STATE.get(rec.get("st"), 0)) <= (old["at"], _STATE.get(was.get("st"), 0)):
                return
        elif kind == "wish":                        # one list per character: the newer one
            if at <= old["at"]:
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
            else:                                   # a vote carries no time: the row that came last counts
                new["votes"] = {**as_dict(was.get("votes")), **as_dict(rec.get("votes"))}
                new["closed"] = bool(was.get("closed") or rec.get("closed"))
            rec, rev, at = new, max(rev, old["rev"]), max(at, old["at"])
    text = json.dumps(rec, sort_keys=True)
    if old and (old["rev"], old["at"], old["gone"], old["rec"]) == (rev, at, gone, text):
        return
    db.execute("INSERT INTO hub_docs(guild, kind, id, rev, at, gone, rec, uploaded) VALUES(?,?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, kind, id) DO UPDATE SET rev=excluded.rev, at=excluded.at, gone=excluded.gone,"
               " rec=excluded.rec, uploaded=0", (guild, kind, did, rev, at, gone, text))
    res.docs += 1


def import_hub(db: sqlite3.Connection, data: dict[str, Any], guild_names: dict[str, str], collector: str) -> HubResult:
    """Companion: a parsed AmazingHub.lua into the spool."""
    total = HubResult()
    for key, gdb in hub_guilds(data).items():
        guild = match_guild(key, guild_names)
        if guild is None:
            continue
        for kind, rows in rows_from_hub(gdb).items():
            total.add(merge(db, guild, kind, rows, collector))
    return total


# ---------------------------------------------------------------------- upload side (companion)

def pending(db: sqlite3.Connection, guild: str) -> list[tuple[str, dict[str, Any]]]:
    out: list[tuple[str, dict[str, Any]]] = []
    for r in db.execute("SELECT * FROM hub_profs WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("prof", {"member": r["member"], "name": r["name"], "prof": r["prof"], "skill": r["skill"],
                             "max": r["max"], "spec": r["spec"], "recipes": json.loads(r["recipes"]),
                             "extra": json.loads(r["extra"]), "src": r["src"], "seen": r["seen_at"]}))
    for r in db.execute("SELECT * FROM bank_tabs WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("bank_tab", {"tab": r["tab"], "name": r["name"], "t": r["read_at"], "by": r["read_by"],
                                 "slots": json.loads(r["slots"])}))
    for r in db.execute("SELECT * FROM bank_money WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("bank_money", {"t": r["read_at"], "copper": r["copper"], "by": r["read_by"]}))
    for r in db.execute("SELECT * FROM bank_log WHERE guild=? AND uploaded=0 ORDER BY ts_utc", (guild,)):
        out.append(("bank_log", {"id": r["id"], "k": r["stream"], "t": r["ts_utc"], "ty": r["kind"], "n": r["who"],
                                 "item": r["item_id"], "c": r["count"], "g": r["copper"], "t2": r["tab2"]}))
    for r in db.execute("SELECT * FROM alt_links WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("altlink", {"alt": r["alt"], "main": r["main"], "author": r["author"], "t": r["ts"],
                                "removed": bool(r["removed"]), "legacy": bool(r["legacy"])}))
    for r in db.execute("SELECT * FROM raid_signups WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("signup", {"member": r["member"], "name": r["name"], "at": r["at"], "off": bool(r["off"]),
                               "rec": json.loads(r["rec"])}))
    for r in db.execute("SELECT * FROM raid_plans WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("raidplan", {"week": r["week"], "rev": r["rev"], "at": r["at"], "by": r["by"],
                                 "plan": json.loads(r["plan"]), "answers": json.loads(r["answers"])}))
    for r in db.execute("SELECT * FROM raid_stats WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("raidstats", {"rev": r["rev"], "at": r["at"], "by": r["by"], "stats": json.loads(r["stats"])}))
    for r in db.execute("SELECT * FROM raid_nights WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("raidnight", {"id": r["id"], "week": r["week"], "rec": json.loads(r["rec"])}))
    for r in db.execute("SELECT * FROM trainer_seen WHERE guild=? AND uploaded=0", (guild,)):
        out.append(("trainer", {"spell": r["spell"], "skill": r["skill"], "seen": r["seen_at"]}))
    for r in db.execute("SELECT * FROM drops WHERE guild=? AND uploaded=0 ORDER BY ts_utc", (guild,)):
        out.append(("drop", {"id": r["id"], "t": r["ts_utc"], "inst": r["instance_id"], "iname": r["instance"],
                             "kind": r["kind"], "enc": r["encounter_id"], "ename": r["encounter"], "npc": r["npc"],
                             "item": r["item_id"], "name": r["item_name"], "quality": r["quality"], "exact": r["exact"]}))
    for r in db.execute("SELECT * FROM hub_docs WHERE guild=? AND uploaded=0", (guild,)):
        out.append((r["kind"], {"id": r["id"], "rev": r["rev"], "at": r["at"], "gone": bool(r["gone"]),
                                "rec": json.loads(r["rec"])}))
    return out


def mark_uploaded(db: sqlite3.Connection, guild: str, rows: list[tuple[str, dict[str, Any]]]) -> None:
    with db:
        for kind, r in rows:
            if kind == "prof":
                db.execute("UPDATE hub_profs SET uploaded=1 WHERE guild=? AND member=? AND prof=? AND seen_at=?",
                           (guild, r["member"], r["prof"], r["seen"]))
            elif kind == "bank_tab":
                db.execute("UPDATE bank_tabs SET uploaded=1 WHERE guild=? AND tab=? AND read_at=?",
                           (guild, r["tab"], r["t"]))
            elif kind == "bank_money":
                db.execute("UPDATE bank_money SET uploaded=1 WHERE guild=? AND read_at=?", (guild, r["t"]))
            elif kind == "bank_log":
                db.execute("UPDATE bank_log SET uploaded=1 WHERE guild=? AND id=?", (guild, r["id"]))
            elif kind == "altlink":
                db.execute("UPDATE alt_links SET uploaded=1 WHERE guild=? AND alt=? AND ts=?", (guild, r["alt"], r["t"]))
            elif kind == "signup":
                db.execute("UPDATE raid_signups SET uploaded=1 WHERE guild=? AND member=? AND at=?",
                           (guild, r["member"], r["at"]))
            elif kind == "raidplan":
                db.execute("UPDATE raid_plans SET uploaded=1 WHERE guild=? AND week=? AND rev=? AND at=?",
                           (guild, r["week"], r["rev"], r["at"]))
            elif kind == "raidstats":
                db.execute("UPDATE raid_stats SET uploaded=1 WHERE guild=? AND rev=? AND at=?", (guild, r["rev"], r["at"]))
            elif kind == "raidnight":
                db.execute("UPDATE raid_nights SET uploaded=1 WHERE guild=? AND id=? AND rec=?",
                           (guild, r["id"], json.dumps(r["rec"], sort_keys=True)))
            elif kind == "trainer":
                db.execute("UPDATE trainer_seen SET uploaded=1 WHERE guild=? AND spell=? AND skill=?",
                           (guild, r["spell"], r["skill"]))
            elif kind == "drop":
                db.execute("UPDATE drops SET uploaded=1 WHERE guild=? AND id=?", (guild, r["id"]))
            elif kind in DOC_TYPES:
                db.execute("UPDATE hub_docs SET uploaded=1 WHERE guild=? AND kind=? AND id=? AND rec=? AND gone=?",
                           (guild, kind, r["id"], json.dumps(r["rec"], sort_keys=True), int(bool(r["gone"]))))
