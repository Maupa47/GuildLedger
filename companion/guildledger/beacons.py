"""Addon error reports from members (shared/schema.md 9; GuildLedger's Beacon.lua, message kind E).

A collector's GuildLedger keeps the reports it heard in `GuildLedgerDB.guilds[clubId].beacons`: signature, feature,
pack version, a hash of the reporting member's addon list, up to three other addons named in the error, and a hash
of the sender (members are counted, never named). The companion copies them into its spool and uploads them like
hub rows (same file shape, row type "beacon"); the bot merges them into the same table and counts them in its daily
#gl-ops report. Several collectors hearing the same report produce one row (the id is sig|sender|day).
"""

from __future__ import annotations

import re
import sqlite3
from typing import Any, Iterable

from .svparse import as_dict, as_list

ROW_TYPES = ("beacon",)

DDL = """
CREATE TABLE IF NOT EXISTS beacons(
  guild TEXT NOT NULL, id TEXT NOT NULL, ts_utc INTEGER NOT NULL, sig TEXT NOT NULL, feature TEXT NOT NULL,
  version TEXT, addon_set TEXT, others TEXT NOT NULL DEFAULT '', sender TEXT NOT NULL, first_collector TEXT,
  uploaded INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (guild, id));
CREATE INDEX IF NOT EXISTS beacons_day ON beacons(guild, ts_utc);
"""

HEX8 = re.compile(r"^[0-9a-f]{8}$")
WORD = re.compile(r"^[\w.\-!]{1,32}$")


def ensure(db: sqlite3.Connection) -> None:
    db.executescript(DDL)


def clean(r: Any) -> dict[str, Any] | None:
    """One report as the addon or an upload writes it, or None when it does not look like one."""
    if not isinstance(r, dict):
        return None
    sig, who, t = r.get("sig"), r.get("w"), r.get("t")
    feature = r.get("f")
    if not (isinstance(sig, str) and HEX8.match(sig) and isinstance(who, str) and HEX8.match(who)):
        return None
    if not isinstance(t, (int, float)) or not isinstance(feature, str) or not WORD.match(feature):
        return None
    others = [x for x in str(r.get("x") or "").split(",") if WORD.match(x)][:3]
    setid = r.get("s") if isinstance(r.get("s"), str) and HEX8.match(r.get("s")) else None
    ver = r.get("v") if isinstance(r.get("v"), str) and len(r.get("v")) <= 16 else None
    return {"id": f"{sig}|{who}|{int(t) // 86400}", "t": int(t), "sig": sig, "f": feature, "v": ver, "s": setid,
            "x": ",".join(others), "w": who}


def merge(db: sqlite3.Connection, guild: str, kind: str, rows: Iterable[Any], collector: str) -> int:
    """Insert if absent (companion and bot). Returns the rows that were new."""
    new = 0
    with db:
        for raw in rows:
            r = clean(raw)
            if r is None:
                continue
            cur = db.execute(
                "INSERT OR IGNORE INTO beacons(guild, id, ts_utc, sig, feature, version, addon_set, others, sender,"
                " first_collector) VALUES(?,?,?,?,?,?,?,?,?,?)",
                (guild, r["id"], r["t"], r["sig"], r["f"], r["v"], r["s"], r["x"], r["w"], collector))
            new += cur.rowcount
    return new


def import_sv(db: sqlite3.Connection, root: dict[str, Any], collector: str) -> int:
    """Companion: the reports in a parsed GuildLedger.lua (the dict under GuildLedgerDB)."""
    new = 0
    for club_id, g in as_dict(root.get("guilds")).items():
        if isinstance(g, dict):
            new += merge(db, str(club_id), "beacon", as_list(g.get("beacons")), collector)
    return new


def pending(db: sqlite3.Connection, guild: str) -> list[tuple[str, dict[str, Any]]]:
    out = []
    for r in db.execute("SELECT * FROM beacons WHERE guild=? AND uploaded=0 ORDER BY ts_utc", (guild,)):
        out.append(("beacon", {"t": r["ts_utc"], "sig": r["sig"], "f": r["feature"], "v": r["version"],
                               "s": r["addon_set"], "x": r["others"], "w": r["sender"]}))
    return out


def mark_uploaded(db: sqlite3.Connection, guild: str, rows: list[tuple[str, dict[str, Any]]]) -> None:
    with db:
        for _, r in rows:
            db.execute("UPDATE beacons SET uploaded=1 WHERE guild=? AND id=?",
                       (guild, f"{r['sig']}|{r['w']}|{int(r['t']) // 86400}"))


def report_lines(db: sqlite3.Connection, guild: str, start: int, end: int, limit: int = 8) -> list[str]:
    """Bot: the day's reports, one line per error: members, feature, the other addons most of them had."""
    rows = db.execute("SELECT sig, feature, version, others, sender FROM beacons WHERE guild=? AND ts_utc >= ?"
                      " AND ts_utc < ?", (guild, start, end)).fetchall()
    if not rows:
        return []
    by: dict[str, dict[str, Any]] = {}
    for r in rows:
        e = by.setdefault(r["sig"], {"members": set(), "feature": r["feature"], "versions": set(), "others": {}})
        e["members"].add(r["sender"])
        if r["version"]:
            e["versions"].add(r["version"])
        for o in filter(None, (r["others"] or "").split(",")):
            e["others"].setdefault(o, set()).add(r["sender"])
    out = []
    for sig, e in sorted(by.items(), key=lambda kv: -len(kv[1]["members"]))[:limit]:
        n = len(e["members"])
        top = sorted(e["others"].items(), key=lambda kv: -len(kv[1]))[:2]
        with_ = "; ".join(f"{len(who)} of them with {name}" for name, who in top)
        out.append(f"`{sig}` {e['feature']}: **{n}** member{'s' if n != 1 else ''}"
                   + (f", {with_}" if with_ else "") + (f" (pack {', '.join(sorted(e['versions']))})" if e["versions"] else ""))
    return out
