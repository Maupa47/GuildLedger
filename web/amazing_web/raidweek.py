"""Raid weeks and raid times, worked out as the hub and the bot do
(addon/AmazingHub/Features/Raids/Org.lua, bot/guildledger_bot/community/raidpost.py)."""

from __future__ import annotations

import datetime as dt
import re
import time
from typing import Any

WEEK_ORIGIN = 1135742400      # 2005-12-28 04:00 UTC, the EU reset
WEEK = 604800
DAY_START = 10                # a raid's day runs from 10:00 to 09:59
RAIDS = {10: "Barrow Deeps", 20: "Hyjal Summit", 40: "Onyxia's Lair"}
DAYS = ["Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "Monday", "Tuesday"]
ROLES = (("T", "Tanks"), ("H", "Healers"), ("D", "Damage"))
STATES = {"W": "Want", "C": "Can", "B": "Backup", "N": "No"}
MAX_DATES = 60                # single dates in a sign-up (the hub's Org.MAX_DATES)
NEAR_DATES, LATER_DAYS = 20, 52   # as the hub keeps them: the nearest in `d`, later ones as text in `d2`, `d3` (Org.SplitDates)
SIZE_BITS = {10: 1, 20: 2, 40: 4}


def week_of(ts: float | None = None) -> int:
    return int(((ts if ts is not None else time.time()) - WEEK_ORIGIN) // WEEK)


def first_day(week: int, tz: dt.tzinfo) -> dt.date:
    return dt.datetime.fromtimestamp(WEEK_ORIGIN + week * WEEK + 43200, tz).date()


def parse_start(text: str | None) -> tuple[int, int]:
    m = re.fullmatch(r"\s*(\d{1,2})(?:[:.](\d{2}))?\s*", text or "")
    if m and int(m[1]) < 24 and int(m[2] or 0) < 60:
        return int(m[1]), int(m[2] or 0)
    return 20, 0


def when(week: int, night: int, st: Any, usual: tuple[int, int], tz: dt.tzinfo) -> int:
    """A raid's start in UTC seconds: `st` = its own start hour, else the guild's usual one."""
    hour = st if isinstance(st, int) and not isinstance(st, bool) and 0 <= st <= 23 else usual[0]
    day = first_day(week, tz) + dt.timedelta(days=night - 1)
    if hour < DAY_START <= usual[0]:
        day += dt.timedelta(days=1)
    return int(dt.datetime(day.year, day.month, day.day, hour, usual[1], tzinfo=tz).timestamp())


def hours_of(h: Any) -> tuple[int, int] | None:
    """A sign-up's hours "FFTT" -> (from, how many hours); None when there are none or they are odd (the hub's HoursOf)."""
    if not isinstance(h, str) or not re.fullmatch(r"[0-9]{4}", h):
        return None
    start, end = int(h[:2]), int(h[2:])
    return None if start > 23 or end > 23 or start == end else (start, (end - start) % 24)


def mkey(key: Any) -> str:
    """"Name-Realm" or a name -> the member key: the name before the hyphen, in lower case."""
    return str(key or "").split("-", 1)[0].strip().lower()


def short(key: Any) -> str:
    return str(key or "?").split("-", 1)[0]


def as_list(v: Any) -> list:
    return v if isinstance(v, list) else list(v.values()) if isinstance(v, dict) else []


def raids_of(plan: dict | None) -> list[dict]:
    return [r for r in as_list((plan or {}).get("raids"))
            if isinstance(r, dict) and r.get("id") and isinstance(r.get("night"), int)]


def seats_of(raid: dict) -> list[dict]:
    return [s for s in as_list(raid.get("seats")) if isinstance(s, dict) and s.get("k")]


def root_of(raid: dict) -> str:
    """The raid a second night belongs to (its own id for any other raid)."""
    return (raid.get("of") or str(raid["id"]).removesuffix("-2")) if raid.get("second") else raid["id"]


def numbers(raids: list[dict], usual: tuple[int, int]) -> dict[str, int]:
    """{raid id: the number shown} as the hub counts (OrgPlan.lua, Plan.Numbers; admin, 2026-12-28): one count for the
    whole week by start, the bigger raid first at the same time; a second night shares its first night's number."""
    def key(r):
        st = r.get("st")
        hour = st if isinstance(st, int) and not isinstance(st, bool) and 0 <= st <= 23 else usual[0]
        return (r["night"] * 24 + hour + (24 if hour < DAY_START <= usual[0] else 0),
                -int(r.get("size") or 0), int(r.get("gid") or 0), str(r["id"]))
    first: dict[str, int] = {}
    for r in sorted(raids, key=key):
        first.setdefault(root_of(r), len(first) + 1)
    return {r["id"]: first[root_of(r)] for r in raids}


def title(raid: dict, nos: dict[str, int]) -> str:
    size = raid.get("size")
    return (f"{RAIDS.get(size, 'Raid')} ({size}), raid {nos.get(raid['id'], 1)}"
            + (", second night" if raid.get("second") else ""))


def split_dates(dates: dict[str, str]) -> dict[str, Any]:
    """{"20270210": "W", ...} -> `d`, `d2`, `d3` of a record (shared/schema.md 8); the same text as the hub's Org.SplitDates."""
    keys, later = sorted(dates), []
    for k in keys[NEAR_DATES:]:
        day = dt.date(int(k[:4]), int(k[4:6]), int(k[6:]))
        if not later or (day - later[-1][0]).days >= LATER_DAYS:
            later.append([day, k])
        row = later[-1]
        row[1] += "-" * ((day - row[0]).days - (len(row[1]) - 8)) + dates[k]
    return {"d": {k: dates[k] for k in keys[:NEAR_DATES]}, **{f: row[1] for f, row in zip(("d2", "d3"), later)}}


def dates_of(rec: dict) -> dict[str, str]:
    """All single dates of a sign-up, those in `d2` and `d3` too."""
    out = {}
    for f in ("d2", "d3"):
        t = rec.get(f)
        if isinstance(t, str) and re.fullmatch(r"\d{8}[WCBN-]{1,%d}" % LATER_DAYS, t, re.ASCII) and (first := real_date(t[:8])):
            out |= {(first + dt.timedelta(days=i)).strftime("%Y%m%d"): s for i, s in enumerate(t[8:]) if s != "-"}
    return out | (rec["d"] if isinstance(rec.get("d"), dict) else {})


def real_date(key: str) -> dt.date | None:
    try:
        return dt.date(int(key[:4]), int(key[4:6]), int(key[6:8]))
    except ValueError:
        return None


def clean_rec(form: dict, old: dict | None, now: int) -> dict:
    """A sign-up record in the hub's format (shared/schema.md 8) from a form; odd values are dropped."""
    old = dict(old or {})
    rec: dict[str, Any] = {k: v for k, v in old.items() if k not in ("x", "off", "d2", "d3")}
    roles = "".join(c for c in dict.fromkeys(str(form.get("r", "")).upper()) if c in "THD")
    rec.update(v=1, at=now, ok=now, r=roles or "D")
    rec["f"] = old.get("f") if old.get("f") and not old.get("off") else now
    for flag in ("l", "e"):
        if form.get(flag):
            rec[flag] = True
        else:
            rec.pop(flag, None)
    s = sum(bit for size, bit in SIZE_BITS.items() if form.get(f"s{size}"))
    rec["s"] = s or 7
    try:
        rec["n"] = max(1, min(7, int(form.get("n", 2))))
    except (TypeError, ValueError):
        rec["n"] = 2
    w = "".join(c if c in "WCBN" else "N" for c in str(form.get("w", "")).upper())
    rec["w"] = (w + "NNNNNNN")[:7]
    dates = {}
    for k, v in (form.get("d") or {}).items():
        if re.fullmatch(r"\d{8}", str(k), re.ASCII) and real_date(str(k)) and v in ("W", "C", "B", "N") and len(dates) < MAX_DATES:
            dates[str(k)] = v
    rec.update(split_dates(dates))
    for key in ("b", "b2", "b3"):
        name = str(form.get(key, "")).strip()
        if 2 <= len(name.encode()) <= 48 and not re.search(r"[\x00-\x1f\x7f|]", name):
            rec[key] = name
        else:
            rec.pop(key, None)
    h = str(form.get("h", "")).strip()
    if re.fullmatch(r"\d{4}", h) and int(h[:2]) < 24 and int(h[2:]) <= 24 and int(h[:2]) != int(h[2:]) % 24:
        rec["h"] = h[:2] + "00" if h[2:] == "24" else h      # the hub writes midnight as 00
    else:
        rec.pop("h", None)
    m = "".join(c for c in "CR" if c in str(form.get("m", "")).upper())
    if m:
        rec["m"] = m
    else:
        rec.pop("m", None)
    return rec


def state_on(rec: dict, week: int, night: int, tz: dt.tzinfo) -> str:
    """What a sign-up says for one night (1 = the reset day): a single date beats the weekly pattern."""
    day = first_day(week, tz) + dt.timedelta(days=night - 1)
    one = dates_of(rec).get(day.strftime("%Y%m%d"))
    if one in STATES:
        return one
    w = str(rec.get("w") or "")
    return w[night - 1] if len(w) >= night and w[night - 1] in STATES else "N"
