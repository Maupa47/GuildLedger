"""Loot outside the game (shared/schema.md 7): Amazing Hub's points (DKP/EPGP), loot history, wishlists and raid
attendance, merged into the same SQLite file as the chat archive. Several officers uploading the same data produce each
row once. companion/companion.py makes the rows ("loot_rows").
"""

from __future__ import annotations

import json
import sqlite3
from dataclasses import dataclass
from typing import Any, Iterable

ROW_TYPES = ("points", "standing", "loot", "wishlist", "raid")
LOOT_DUP_WINDOW = 300  # s: the same item to the same player within this is one award (each officer stamps it)
RAID_SAME_WINDOW = 2 * 3600  # s: sessions of the same raid starting this close are one raid night
DDL = """
CREATE TABLE IF NOT EXISTS points(
  guild TEXT NOT NULL, id TEXT NOT NULL, ts_utc INTEGER NOT NULL, pool TEXT NOT NULL, member TEXT NOT NULL,
  name TEXT NOT NULL, delta REAL NOT NULL, kind TEXT, reason TEXT, author TEXT, first_collector TEXT,
  uploaded INTEGER NOT NULL DEFAULT 0, posted INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, id));
CREATE INDEX IF NOT EXISTS points_ts ON points(guild, ts_utc);
CREATE TABLE IF NOT EXISTS standings(
  guild TEXT NOT NULL, pool TEXT NOT NULL, member TEXT NOT NULL, name TEXT NOT NULL, class TEXT,
  current REAL NOT NULL DEFAULT 0, earned REAL NOT NULL DEFAULT 0, spent REAL NOT NULL DEFAULT 0, mode TEXT,
  seen_at INTEGER NOT NULL, uploaded INTEGER NOT NULL DEFAULT 0, alts TEXT,
  PRIMARY KEY (guild, pool, member));
CREATE TABLE IF NOT EXISTS loot(
  guild TEXT NOT NULL, id TEXT NOT NULL, ts_utc INTEGER NOT NULL, member TEXT NOT NULL, name TEXT NOT NULL,
  item_id INTEGER, item_name TEXT, item_link TEXT, quality INTEGER, raid TEXT, first_collector TEXT,
  uploaded INTEGER NOT NULL DEFAULT 0, posted INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, id));
CREATE INDEX IF NOT EXISTS loot_ts ON loot(guild, ts_utc);
CREATE TABLE IF NOT EXISTS wishlists(
  guild TEXT NOT NULL, member TEXT NOT NULL, name TEXT NOT NULL, class TEXT, items TEXT NOT NULL,
  seen_at INTEGER NOT NULL, uploaded INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, member));
CREATE TABLE IF NOT EXISTS wishes(
  guild TEXT NOT NULL, member TEXT NOT NULL, name TEXT NOT NULL, item_id INTEGER NOT NULL, item_name TEXT,
  offspec INTEGER NOT NULL DEFAULT 0, added_by INTEGER, added_at INTEGER NOT NULL,
  PRIMARY KEY (guild, member, item_id));
CREATE TABLE IF NOT EXISTS raids(
  guild TEXT NOT NULL, id TEXT NOT NULL, instance_id INTEGER, name TEXT NOT NULL, start_ts INTEGER NOT NULL,
  end_ts INTEGER, size INTEGER, guild_raid INTEGER, bosses TEXT NOT NULL DEFAULT '[]',
  players TEXT NOT NULL DEFAULT '[]', first_collector TEXT, uploaded INTEGER NOT NULL DEFAULT 0,
  posted INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, id));
CREATE INDEX IF NOT EXISTS raids_start ON raids(guild, start_ts);
"""


def ensure(db: sqlite3.Connection) -> None:
    db.row_factory = sqlite3.Row
    db.executescript(DDL)
    if "alts" not in {r["name"] for r in db.execute("PRAGMA table_info(standings)")}:  # since 0.9.4 (points per player)
        with db:
            db.execute("ALTER TABLE standings ADD COLUMN alts TEXT")


@dataclass
class LootResult:
    points_new: int = 0
    standings: int = 0
    loot_new: int = 0
    loot_dup: int = 0
    wishlists: int = 0
    raids_new: int = 0
    raids_merged: int = 0
    skipped: int = 0

    @property
    def changed(self) -> int:
        return self.points_new + self.standings + self.loot_new + self.wishlists + self.raids_new + self.raids_merged

    def add(self, other: "LootResult") -> None:
        for k in self.__dataclass_fields__:
            setattr(self, k, getattr(self, k) + getattr(other, k))

    def summary(self) -> str:
        return (f"loot: points +{self.points_new}, standings {self.standings}, items +{self.loot_new},"
                f" wishlists {self.wishlists}, raids +{self.raids_new} (merged {self.raids_merged})")


# ---------------------------------------------------------------------- helpers

def _num(v: Any, default: float | None = None) -> float | None:
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def _int(v: Any) -> int | None:
    n = _num(v)
    return int(n) if n is not None else None


def _str(v: Any) -> str:
    return v if isinstance(v, str) else ""


def member_key(name: str) -> str:
    """The key a character is stored under: its name in lower case. Forever names may have a surname; the
    whole name is kept (never split on '-' or a space)."""
    return name.strip().lower()


# ---------------------------------------------------------------------- merge

def merge(db: sqlite3.Connection, guild: str, kind: str, rows: Iterable[dict[str, Any]], collector: str | None) -> LootResult:
    """Insert or update rows of one type."""
    res = LootResult()
    fn = {"points": _merge_points, "standing": _merge_standing, "loot": _merge_loot, "wishlist": _merge_wishlist,
          "raid": _merge_raid}.get(kind)
    if fn is None:
        return res
    with db:
        for r in rows:
            try:
                fn(db, guild, r, collector, res)
            except (KeyError, TypeError, ValueError):
                res.skipped += 1
    return res


def _merge_points(db, guild, r, collector, res):
    cur = db.execute("INSERT OR IGNORE INTO points(guild, id, ts_utc, pool, member, name, delta, kind, reason,"
                     " author, first_collector) VALUES(?,?,?,?,?,?,?,?,?,?,?)",
                     (guild, str(r["id"]), int(r["t"]), str(r.get("pool") or ""), str(r["member"]), str(r["name"]),
                      float(r["delta"]), r.get("kind"), r.get("reason"), r.get("by"), collector))
    res.points_new += cur.rowcount


def _merge_standing(db, guild, r, collector, res):
    seen = int(r["seen"])
    key = (guild, str(r.get("pool") or ""), str(r["member"]))
    old = db.execute("SELECT seen_at, current, earned, spent, mode, alts FROM standings WHERE guild=? AND pool=? AND member=?",
                     key).fetchone()
    if old and old[0] >= seen:
        return
    if "alts" in r:
        alts = json.dumps(sorted(str(a) for a in r["alts"] or []), ensure_ascii=False) if r["alts"] else None
    else:  # a companion from before 0.9.4 does not say
        alts = old["alts"] if old else None
    vals = (float(r.get("cur") or 0), float(r.get("earned") or 0), float(r.get("spent") or 0), r.get("mode"), alts)
    if old and tuple(old)[1:] == vals:  # unchanged, newer sighting
        db.execute("UPDATE standings SET seen_at=? WHERE guild=? AND pool=? AND member=?", (seen, *key))
        return
    db.execute("INSERT INTO standings(guild, pool, member, name, class, current, earned, spent, mode, alts, seen_at, uploaded)"
               " VALUES(?,?,?,?,?,?,?,?,?,?,?,0) ON CONFLICT(guild, pool, member) DO UPDATE SET name=excluded.name,"
               " class=excluded.class, current=excluded.current, earned=excluded.earned, spent=excluded.spent,"
               " mode=excluded.mode, alts=excluded.alts, seen_at=excluded.seen_at, uploaded=0",
               (guild, str(r.get("pool") or ""), str(r["member"]), str(r["name"]), r.get("class"), *vals, seen))
    res.standings += 1


def _merge_loot(db, guild, r, collector, res):
    ts, member, item = int(r["t"]), str(r["member"]), _int(r.get("item"))
    if db.execute("SELECT 1 FROM loot WHERE guild=? AND (id=? OR (member=? AND item_id IS ? AND ts_utc BETWEEN ? AND ?))",
                  (guild, str(r["id"]), member, item, ts - LOOT_DUP_WINDOW, ts + LOOT_DUP_WINDOW)).fetchone():
        res.loot_dup += 1
        return
    db.execute("INSERT INTO loot(guild, id, ts_utc, member, name, item_id, item_name, item_link, quality, raid,"
               " first_collector) VALUES(?,?,?,?,?,?,?,?,?,?,?)",
               (guild, str(r["id"]), ts, member, str(r["name"]), item, r.get("item_name"), r.get("link"),
                _int(r.get("q")), r.get("raid"), collector))
    res.loot_new += 1


def _merge_wishlist(db, guild, r, collector, res):
    seen = int(r["seen"])
    old = db.execute("SELECT seen_at, items FROM wishlists WHERE guild=? AND member=?",
                     (guild, str(r["member"]))).fetchone()
    items = json.dumps(r.get("items") or [], ensure_ascii=False, sort_keys=True)
    if old and old[0] >= seen:
        return
    if old and old[1] == items:  # unchanged list, newer sighting
        db.execute("UPDATE wishlists SET seen_at=? WHERE guild=? AND member=?", (seen, guild, str(r["member"])))
        return
    db.execute("INSERT INTO wishlists(guild, member, name, class, items, seen_at, uploaded) VALUES(?,?,?,?,?,?,0)"
               " ON CONFLICT(guild, member) DO UPDATE SET name=excluded.name, class=excluded.class,"
               " items=excluded.items, seen_at=excluded.seen_at, uploaded=0",
               (guild, str(r["member"]), str(r["name"]), r.get("class"), items, seen))
    res.wishlists += 1


def _merge_raid(db, guild, r, collector, res):
    start, inst = int(r["start"]), _int(r.get("inst"))
    row = db.execute("SELECT * FROM raids WHERE guild=? AND (id=? OR ((instance_id IS ? AND name=?) AND"
                     " start_ts BETWEEN ? AND ?)) ORDER BY start_ts LIMIT 1",
                     (guild, str(r["id"]), inst, str(r.get("name") or "Raid"), start - RAID_SAME_WINDOW,
                      start + RAID_SAME_WINDOW)).fetchone()
    bosses_in = [b for b in (r.get("bosses") or []) if isinstance(b, dict)]
    players_in = [str(p) for p in (r.get("players") or [])]
    end = _int(r.get("end"))
    if row is None:
        db.execute("INSERT INTO raids(guild, id, instance_id, name, start_ts, end_ts, size, guild_raid, bosses, players,"
                   " first_collector) VALUES(?,?,?,?,?,?,?,?,?,?,?)",
                   (guild, str(r["id"]), inst, str(r.get("name") or "Raid"), start, end, _int(r.get("size")),
                    None if r.get("guild_raid") is None else int(bool(r["guild_raid"])),
                    json.dumps(bosses_in, ensure_ascii=False), json.dumps(sorted(set(players_in)), ensure_ascii=False),
                    collector))
        res.raids_new += 1
        return
    bosses = json.loads(row["bosses"])
    names = {(b.get("name"), b.get("ok")) for b in bosses}
    for b in bosses_in:
        if (b.get("name"), b.get("ok")) not in names:
            bosses.append(b)
            names.add((b.get("name"), b.get("ok")))
    players = sorted(set(json.loads(row["players"])) | set(players_in))
    new_end = max(x for x in (row["end_ts"], end) if x is not None) if (row["end_ts"] or end) else None
    changed = (json.dumps(bosses, ensure_ascii=False) != row["bosses"]
               or json.dumps(players, ensure_ascii=False) != row["players"] or new_end != row["end_ts"])
    if not changed:
        return
    db.execute("UPDATE raids SET bosses=?, players=?, end_ts=?, uploaded=0 WHERE guild=? AND id=?",
               (json.dumps(bosses, ensure_ascii=False), json.dumps(players, ensure_ascii=False), new_end, guild,
                row["id"]))
    res.raids_merged += 1


