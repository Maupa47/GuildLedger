"""Declines and no-shows: what the archive's raid nights mean, and the strikes they cost.

The same calculation as the hub's (addon/AmazingHub/Features/Raids/OrgRecord.lua `Record.Result`, OrgStrikes.lua); both
pass the cases in addon/tests/strikes_cases.json. Row format: shared/schema.md 8 "Raid nights".
"""

from __future__ import annotations

import csv
import io
import math
from collections.abc import Callable, Iterable
from typing import Any

DAY, HOUR = 86400, 3600
WEEKS, NOSHOW, HIGH, LOW = 8, 4, 3, 1
EARLY, END, STEP, MOST, CAME = DAY, 12 * HOUR, 0.5, 3, 1
LATE = LEFT = 900
WHY = {"u": "something came up", "s": "the sign-up was wrong", "o": "another reason"}


def _d(v: Any) -> dict:
    return v if isinstance(v, dict) else {}


def result(rec: dict, row: dict, now: int) -> tuple[str | None, dict]:
    """What a row means: came, declined, noshow, excused, moved, extra, pending, unknown; None = nothing to say."""
    said = _d(row.get("x"))
    if said.get("s") and said["s"] != "auto":
        return said["s"], {"by": said.get("by")}
    st, p = rec["st"], row.get("p")
    if row.get("c"):
        if not p:
            return "extra", {}
        begin, end = max(st, rec.get("b") or 0), rec.get("e")
        return "came", {"late": bool(row.get("f") and row["f"] > begin + LATE),
                        "left": bool(row.get("l") and end and row["l"] < end - LEFT)}
    if not p or p > st:
        return None, {}
    answers = sorted((int(t), a) for t, a in _d(row.get("h")).items() if int(t) <= st)
    if answers and answers[-1][1] == "n":
        since = answers[-1][0]
        for t, a in reversed(answers):       # the first "no" of the last run of them
            if a != "n":
                break
            since = t
        return "declined", {"at": since, "after": None if rec.get("old") else max(0, since - p)}
    if row.get("o") and row["o"] > (row.get("q") or 0) and row["o"] <= st:
        return "moved", {}
    if rec.get("gone") and rec["at"] < rec["gone"] <= st:
        return "moved", {}
    if now <= rec["en"]:
        return "pending", {}
    if not rec.get("b"):
        return "unknown", {}
    return "noshow", {"online": bool(row.get("on"))}


def decline_cost(rec: dict, d: dict) -> float:
    cost, after, at = float(LOW), d.get("after"), d.get("at")
    if after is not None and after < EARLY:
        cost = HIGH - (HIGH - LOW) * after / EARLY
    if at is not None and rec["st"] - at <= END:
        cost = HIGH
    return cost


def strikes(recs: Iterable[dict], now: int, owner: Callable[[str], str] = lambda k: k) -> dict[str, dict]:
    """player -> {key, seats, came, late, left, declined, noshow, excused, strikes, last, list}, as Strikes.Of."""
    out: dict[str, dict] = {}
    for rec in sorted(recs, key=lambda r: (r["st"], r["id"])):
        for key, row in sorted(_d(rec.get("r")).items()):
            what, d = result(rec, _d(row), now)
            if not what:
                continue
            who = owner(key)
            p = out.setdefault(who, {"key": who, "seats": 0, "came": 0, "late": 0, "left": 0, "declined": 0, "noshow": 0,
                                     "excused": 0, "strikes": 0.0, "hits": [], "last": None, "list": []})
            e = {"rec": rec, "row": row, "key": key, "what": what, "d": d, "cost": None}
            p["list"].append(e)
            if what in ("came", "declined", "noshow", "excused"):
                p[what] += 1
                p["seats"] += 1
                p["last"] = rec["st"]
            p["late"] += bool(d.get("late"))
            p["left"] += bool(d.get("left"))
            # a no-show counts for ever, until raids attended since have taken it away (admin, 2026-12-28); a decline WEEKS
            if what == "declined" and rec["st"] <= now - WEEKS * 7 * DAY:
                continue
            cost = NOSHOW if what == "noshow" else decline_cost(rec, d) if what == "declined" else None
            if cost:
                before = sum(at > rec["st"] - WEEKS * 7 * DAY for at in p["hits"])
                e["cost"] = cost * min(MOST, 1 + STEP * before)
                p["hits"].append(rec["st"])
                p["strikes"] += e["cost"]
            elif what in ("came", "extra"):
                off = min(p["strikes"], CAME)
                e["cost"] = -off if off > 0 else None
                p["strikes"] -= off
    for p in out.values():
        p["strikes"] = math.floor(p["strikes"] * 10 + 0.5) / 10
    return out


def _span(s: int) -> str:
    if s < HOUR:
        return f"{max(1, s // 60)} min"
    return f"{s // HOUR} h" if s < 2 * DAY else f"{s // DAY} days"


def words(e: dict) -> str:
    d, rec, what = e["d"], e["rec"], e["what"]
    by = f" ({d['by']})" if d.get("by") else ""
    if what == "came":
        return "Came" + (", late" if d.get("late") else "") + (", left early" if d.get("left") else "")
    if what == "declined":
        t = "Declined"
        if d.get("after") is not None:
            t += f" {_span(d['after'])} after publishing"
        if d.get("at") is not None and rec["st"] - d["at"] <= END:
            t += f", {_span(max(60, rec['st'] - d['at']))} before the raid"
        why = WHY.get(_d(e["row"].get("y")).get("s"))
        return t + (f" ({why})" if why else "") + by
    if what == "noshow":
        return "No-show" + (", was online" if d.get("online") else "") + by
    if what == "excused":
        return f"Excused by {d.get('by')}"
    return {"moved": "Seat taken back by an officer", "extra": "Came without a seat", "pending": "Not over yet",
            "unknown": "Raid not recorded"}.get(what, what)


def valid(rec: Any) -> bool:
    return (isinstance(rec, dict) and bool(rec.get("id")) and isinstance(rec.get("r"), dict)
            and all(isinstance(rec.get(k), int) for k in ("st", "en", "at", "size")))


def sheet(head: list[str], rows: Iterable[Iterable[Any]]) -> str:
    """A spreadsheet file (CSV): semicolons and a byte-order mark, as Excel reads it here; no cell becomes a formula."""
    buf = io.StringIO()
    out = csv.writer(buf, delimiter=";", lineterminator="\r\n")
    out.writerow(head)
    for row in rows:
        cells = ["" if v is None else v for v in row]
        out.writerow(["'" + v if isinstance(v, str) and v[:1] in ("=", "+", "-", "@", "\t", "\r") else v for v in cells])
    return "\ufeff" + buf.getvalue()
