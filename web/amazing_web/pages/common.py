"""Pieces several pages share: the player's characters, a published week as the page shows it."""

from __future__ import annotations

from ..core import LEAD, Ctx, now
from ..raidweek import ROLES, mkey, numbers, parse_start, raids_of, seats_of, short, title, week_of, when


def usual(c: Ctx) -> tuple[int, int]:
    return parse_start(c.text("raid_start", c.cfg.raid_start))


def my_keys(c: Ctx) -> set[str]:
    """Every character of the player, as member keys."""
    keys = {ch["member"] for ch in c.chars}
    if c.member:
        keys.add(c.member)
        keys.update(c.guild.chars_of.get(c.member, []))
    return keys


def week_view(c: Ctx, week: int) -> dict | None:
    """The published week for this visitor: rosters only for those seated in the raid, raid leads and officers."""
    p = c.guild.plan(week)
    if not p:
        return None
    mine, raids = my_keys(c), []
    nos = numbers(raids_of(p["plan"]), usual(c))
    for r in raids_of(p["plan"]):
        said = p["answers"].get(r["id"], {})
        seats = []
        for s in seats_of(r):
            k = mkey(s["k"])
            m = c.guild.index.get(k) or {}
            a = said.get(s["k"]) if isinstance(said.get(s["k"]), dict) else None
            seats.append({"k": s["k"], "member": k, "name": m.get("name") or short(s["k"]), "cls": m.get("cls", ""),
                          "r": s.get("r") or "D", "a": (a or {}).get("a"), "mine": k in mine})
        held = [s for s in seats if s["a"] != "no"]
        me = next((s for s in seats if s["mine"]), None)
        raids.append({
            "id": r["id"], "title": title(r, nos), "nr": nos[r["id"]], "second": bool(r.get("second")), "size": r.get("size") or 0, "night": r["night"],
            "start": when(week, r["night"], r.get("st"), usual(c), c.cfg.tz), "lead": short(r["lead"]) if r.get("lead") else None,
            "seats": seats, "by_role": [(code, label, [s for s in seats if s["r"] == code]) for code, label in ROLES],
            "seated": len(held), "open": max(0, (r.get("size") or 0) - len(held)), "me": me,
            "names": bool(me) or c.level >= LEAD, "yes": sum(1 for s in seats if s["a"] == "yes"),
            "no": sum(1 for s in seats if s["a"] == "no")})
    raids.sort(key=lambda r: (r["start"], -r["size"]))
    return {"week": week, "rev": p["rev"], "at": p["at"], "by": p["by"], "src": p["src"], "raids": raids}


def my_raids(c: Ctx, ahead: int = 2) -> list[dict]:
    """The player's coming seats, soonest first (a raid counts until three hours after its start)."""
    out, wk = [], week_of()
    for week in range(wk, wk + ahead):
        v = week_view(c, week)
        for r in (v or {}).get("raids", []):
            if r["me"] and r["start"] + 3 * 3600 > now():
                out.append({**r, "week": week})
    return sorted(out, key=lambda r: r["start"])


def signup_state(c: Ctx) -> dict:
    su = c.guild.signup_of(c.member) if c.member else None
    if not su or su["off"]:
        return {"state": "none", "su": su}
    ok = su["rec"].get("ok") or su["at"]
    age = (now() - ok) // 86400
    return {"state": "stale" if age > 21 else "aging" if age > 14 else "fresh", "su": su, "age": age}
