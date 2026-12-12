"""Where items drop (docs/dev/archive/database-instructions.md B3): worked out from what the archive holds. No Discord.

- `drops`: what a collector's client saw in a loot window (exact when the corpse was the boss's own).
- `loot` + `raids`: for an award nobody saw drop that way, the boss whose kill is the newest at most WINDOW seconds
  before the award in the same raid night; else the raid alone. An estimate (exact = 0).
The table `item_sources` is worked out anew each time; the archive never loses rows, so neither does it.
"""

from __future__ import annotations

import json
import sqlite3
import time
from typing import Any

from .. import catalog

WINDOW = 600            # s: a kill this long before an award gave the item
NIGHT_AFTER = 1800      # s: awards this long after a raid night's end still belong to it
SAME_DROP = 3 * 3600    # s: an award this long after a seen drop of the same item is that drop

DDL = """
CREATE TABLE IF NOT EXISTS item_sources(
  guild TEXT NOT NULL, item_id INTEGER NOT NULL, instance_id INTEGER NOT NULL, instance_name TEXT, kind TEXT,
  encounter_id INTEGER NOT NULL DEFAULT 0, encounter_name TEXT, exact INTEGER NOT NULL DEFAULT 0,
  count INTEGER NOT NULL, first_ts INTEGER NOT NULL, last_ts INTEGER NOT NULL,
  PRIMARY KEY (guild, item_id, instance_id, encounter_id));
"""


def ensure(db: sqlite3.Connection) -> None:
    db.executescript(DDL)


def _nights(db, guild) -> list[dict[str, Any]]:
    out = []
    for r in db.execute("SELECT * FROM raids WHERE guild=? ORDER BY start_ts", (guild,)):
        bosses = [b for b in json.loads(r["bosses"] or "[]") if b.get("ok") and b.get("t")]
        last = max([b["t"] for b in bosses], default=r["start_ts"])
        out.append({"id": r["instance_id"] or 0, "name": r["name"], "start": r["start_ts"],
                    "end": max(r["end_ts"] or 0, last) + NIGHT_AFTER, "kills": bosses})
    return out


def source_at(nights: list[dict[str, Any]], t: int, raid: str | None = None) -> dict[str, Any] | None:
    """The source of an item awarded at `t`: {instance_id, instance_name, encounter_id, encounter_name}, or None."""
    here = [n for n in nights if n["start"] <= t <= n["end"]]
    here = [n for n in here if raid and n["name"] == raid] or here
    if not here:
        return None
    kills = [(b["t"], i, b) for i, n in enumerate(here) for b in n["kills"] if 0 <= t - b["t"] <= WINDOW]
    if kills:
        _, i, b = max(kills, key=lambda k: k[:2])
        return {"instance_id": here[i]["id"], "instance_name": here[i]["name"], "encounter_id": int(b.get("id") or 0),
                "encounter_name": b.get("name") or ""}
    n = here[-1]
    return {"instance_id": n["id"], "instance_name": n["name"], "encounter_id": 0, "encounter_name": ""}


def _drop_for(drops: list[dict[str, Any]], t: int) -> dict[str, Any] | None:
    """The newest seen drop of an item that an award at `t` can be (each client stamps an award: 300 s either way)."""
    near = [d for d in drops if -300 <= t - d["ts_utc"] <= SAME_DROP]
    return max(near, key=lambda d: d["ts_utc"]) if near else None


def _drops(db, guild, nights) -> dict[int, list[dict[str, Any]]]:
    out: dict[int, list[dict[str, Any]]] = {}
    for d in db.execute("SELECT * FROM drops WHERE guild=? ORDER BY ts_utc", (guild,)):
        out.setdefault(d["item_id"], []).append(
            {"ts_utc": d["ts_utc"], "instance_id": d["instance_id"], "instance_name": d["instance"] or "",
             "kind": d["kind"] or "", "encounter_id": d["encounter_id"], "encounter_name": d["encounter"] or "",
             "exact": d["exact"]})
        if not d["encounter_id"] and not d["exact"]:   # the client could not tell: the time rule of the awards
            src = source_at([n for n in nights if n["id"] == d["instance_id"]], d["ts_utc"])
            if src:
                out[d["item_id"]][-1].update(encounter_id=src["encounter_id"], encounter_name=src["encounter_name"])
    return out


def award_sources(db: sqlite3.Connection, guild: str, rows) -> dict[str, dict[str, Any]]:
    """{loot row ID: source} for these awards."""
    nights = _nights(db, guild)
    drops, out = _drops(db, guild, nights), {}
    for r in rows:
        src = _drop_for(drops.get(r["item_id"], []), r["ts_utc"]) or source_at(nights, r["ts_utc"], r["raid"])
        if src:
            out[r["id"]] = src
    return out


def rebuild(db: sqlite3.Connection, guild: str) -> int:
    ensure(db)
    nights = _nights(db, guild)
    drops = _drops(db, guild, nights)
    seen = [(item, d["ts_utc"], d) for item, ds in drops.items() for d in ds]
    for r in db.execute("SELECT * FROM loot WHERE guild=? AND item_id IS NOT NULL", (guild,)):
        if _drop_for(drops.get(r["item_id"], []), r["ts_utc"]):
            continue
        src = source_at(nights, r["ts_utc"], r["raid"])
        if src and src["instance_id"]:
            seen.append((r["item_id"], r["ts_utc"], {**src, "kind": "raid", "exact": 0}))
    rows: dict[tuple, dict[str, Any]] = {}
    for item, t, d in sorted(seen, key=lambda s: s[:2]):
        row = rows.setdefault((item, d["instance_id"], d["encounter_id"]), {"d": d, "exact": 0, "count": 0, "first": t})
        row["count"] += 1
        row["last"], row["exact"] = t, max(row["exact"], d["exact"])
    with db:
        db.execute("DELETE FROM item_sources WHERE guild=?", (guild,))
        for (item, inst, enc), r in rows.items():
            d = r["d"]
            db.execute("INSERT INTO item_sources VALUES(?,?,?,?,?,?,?,?,?,?,?)",
                       (guild, item, inst, d["instance_name"], d.get("kind") or "", enc, d["encounter_name"], r["exact"],
                        r["count"], r["first"], r["last"]))
    return len(rows)


def for_item(db: sqlite3.Connection, guild: str, item: int) -> list[sqlite3.Row]:
    """An item's sources, the one seen most often first."""
    rebuild(db, guild)
    return db.execute("SELECT * FROM item_sources WHERE guild=? AND item_id=?"
                      " ORDER BY count DESC, exact DESC, last_ts DESC", (guild, item)).fetchall()


def unknown_items(db: sqlite3.Connection, guild: str) -> list[dict[str, Any]]:
    """Items the guild saw or awarded that the game files do not have."""
    files, out = catalog.names(), {}
    if not files:
        return []
    for sql in ("SELECT item_id, item_name, quality FROM loot WHERE guild=? AND item_id IS NOT NULL",
                "SELECT item_id, item_name, quality FROM drops WHERE guild=?"):
        for r in db.execute(sql, (guild,)):
            if r["item_id"] not in files and (r["item_id"] not in out or not out[r["item_id"]]["name"]):
                out[r["item_id"]] = {"id": r["item_id"], "name": r["item_name"] or "", "quality": r["quality"]}
    return [out[k] for k in sorted(out)]


def export(db: sqlite3.Connection, guild: str, now: int | None = None) -> dict[str, Any]:
    """seen.json (shared/schema.md 8): everything the guild saw, for tools/build-catalog.py --seen."""
    rebuild(db, guild)
    out: dict[str, Any] = {"version": 1, "exported": int(now if now is not None else time.time()), "trainer": {},
                           "instances": {}, "encounters": {}, "sources": [], "items": unknown_items(db, guild)}
    for r in db.execute("SELECT spell, skill FROM trainer_seen WHERE guild=? ORDER BY spell", (guild,)):
        out["trainer"][str(r["spell"])] = r["skill"]
    for r in db.execute("SELECT * FROM item_sources WHERE guild=? ORDER BY item_id, instance_id, encounter_id", (guild,)):
        out["instances"][str(r["instance_id"])] = {"name": r["instance_name"], "kind": r["kind"]}
        if r["encounter_id"]:
            out["encounters"][str(r["encounter_id"])] = {"name": r["encounter_name"], "instance": r["instance_id"]}
        out["sources"].append({"item": r["item_id"], "instance": r["instance_id"], "encounter": r["encounter_id"],
                               "count": r["count"], "first": r["first_ts"], "last": r["last_ts"], "exact": r["exact"]})
    return out


def status(db: sqlite3.Connection, guild: str) -> dict[str, Any]:
    n = rebuild(db, guild)

    def one(sql: str):
        return db.execute(sql, (guild,)).fetchone()[0]
    return {"build": catalog.meta().get("build"), "made": catalog.meta().get("made"), "items": len(catalog.items()),
            "recipes": len(catalog.recipes()), "sources": n,
            "bosses": one("SELECT COUNT(*) FROM item_sources WHERE guild=? AND encounter_id>0"),
            "trainer": one("SELECT COUNT(*) FROM trainer_seen WHERE guild=?"),
            "newest": one("SELECT MAX(start_ts) FROM raids WHERE guild=?"), "unknown": unknown_items(db, guild)}


def place(s) -> str:
    """"Hyjal Summit, Boss" of a source (a row or a dict); "" when nothing is known."""
    inst = s["instance_name"] or (catalog.instances().get(s["instance_id"]) or {}).get("name") or ""
    return ", ".join(x for x in (inst, s["encounter_name"]) if x)
