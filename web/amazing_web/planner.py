"""The roster builder's logic: sign-ups -> a proposed raid week in the hub's plan format, and the checks on a plan.

The proposal uses the planner prototype of tools/roster-sim (`solver.py`, copied unchanged; web/tests/test_planner.py
holds the two files equal). The hub's own Propose (Lua) knows more (hours, style, second nights): a week proposed
here and one proposed in game can differ. Both write the same plan format (shared/schema.md 8).
"""

from __future__ import annotations

import datetime as dt
from typing import Any

from . import solver
from .archive import Guild
from .raidweek import DAYS, RAIDS, SIZE_BITS, as_list, mkey, raids_of, seats_of, state_on, when

STALE_DAYS = 21
SLIDERS = [  # key, label, min, max, what it does
    ("want", "Wants the night", 0, 20, "How much a seat on a night marked Want counts."),
    ("can", "Can come", 0, 20, "How much a seat on a night marked Can counts."),
    ("satout", "Sat out last week", 0, 20, "Players without a seat last week are placed first."),
    ("buddy", "Raids with a friend", 0, 20, "The player named under \"I'd like to raid with\" is in the same group."),
    ("class_missing", "Missing class (10)", 0, 40, "A class the ten does not have yet, while it has fewer than six."),
    ("scarce", "Save tanks and healers", 0, 20, "Avoid using a possible tank or healer as damage while those are short."),
    ("seat_missing", "Empty tank or healer seat", 0, 40, "What an unfilled tank or healer seat costs a group."),
]


def weights(custom: dict | None = None) -> dict:
    w = dict(solver.WEIGHTS)
    for key, _, lo, hi, _ in SLIDERS:
        try:
            w[key] = max(lo, min(hi, int((custom or {}).get(key, w[key]))))
        except (TypeError, ValueError):
            pass
    return w


def realm_of(guild: Guild) -> str:
    """The realm part of the game's keys ("Name-Realm"), from what the archive holds; "" when nothing shows it."""
    r = guild.db.a1("SELECT plan FROM raid_plans WHERE guild=? ORDER BY at DESC", (guild.key,))
    if r:
        import json
        try:
            for raid in raids_of(json.loads(r["plan"])):
                for s in seats_of(raid):
                    if "-" in s["k"]:
                        return s["k"].split("-", 1)[1]
        except ValueError:
            pass
    return ""


def candidates(guild: Guild, week: int, tz: dt.tzinfo, now: int) -> list[dict]:
    """Everyone whose sign-up counts for this week, with their seven states."""
    out = []
    for member, su in guild.signups.items():
        rec = su["rec"]
        if su["off"] or rec.get("off"):
            continue
        m = guild.index.get(member)
        if m is not None and not m["in_guild"]:
            continue
        ok = rec.get("ok") or rec.get("at") or su["at"]
        roles = [r for r in dict.fromkeys(str(rec.get("r") or "D")) if r in "THD"] or ["D"]
        s = rec.get("s") if isinstance(rec.get("s"), int) else 7
        out.append({
            "member": member, "name": su["name"] or guild.name(member), "cls": (m or {}).get("cls", ""),
            "cls_name": (m or {}).get("class") or "", "roles": roles, "lead": bool(rec.get("l")),
            "sizes": sorted(size for size, bit in SIZE_BITS.items() if s & bit) or [10, 20, 40],
            "n": rec.get("n") if isinstance(rec.get("n"), int) else 2,
            "avail": "".join(state_on(rec, week, n, tz) for n in range(1, 8)),
            "buddies": [mkey(rec[k]) for k in ("b", "b2", "b3") if rec.get(k)],
            "stale": bool(ok and now - ok > STALE_DAYS * 86400), "style": rec.get("m") or "", "hours": rec.get("h") or "",
            "src": su["src"], "at": su["at"],
        })
    return sorted(out, key=lambda c: c["name"].lower())


def propose(guild: Guild, week: int, tz: dt.tzinfo, now: int, custom: dict | None = None, tries: int = 30,
            by: str = "") -> dict:
    cands = [c for c in candidates(guild, week, tz, now) if not c["stale"]]
    last = guild.plan(week - 1)
    seated_last = {mkey(s["k"]) for r in raids_of((last or {}).get("plan")) for s in seats_of(r)}
    ids = {c["member"]: i for i, c in enumerate(cands)}
    players = []
    for i, c in enumerate(cands):
        players.append(solver.Player(
            id=i, name=c["name"], cls=c["cls"] or "?", roles=c["roles"], lead=c["lead"], sizes=set(c["sizes"]),
            max_nights=c["n"], avail=list(c["avail"]), ilvl=0.0,
            satout=bool(last) and c["member"] not in seated_last,
            buddy=next((ids[b] for b in c["buddies"] if b in ids), None)))
    w = weights(custom)
    solver._rng.seed(week)           # the same sign-ups and weights give the same week
    result = solver.solve_best_of(players, tries=max(0, min(60, tries)), W=w) if players else {}
    realm = realm_of(guild)
    raids, reasons = [], {}
    for size in (40, 20, 10):
        rosters = result.get(size, [])
        for r in rosters:
            lead = next((p for p, _ in r.members if p.lead), None)
            raids.append({
                "id": f"w{week}-{size}-{r.gid}", "size": size, "gid": r.gid, "night": r.night + 1,
                "lead": _key(lead.name, realm) if lead else None,
                "seats": [{"k": _key(p.name, realm), "r": role} for p, role in r.members]})
        for p in players:
            if size in p.sizes and size not in p.placed:
                reasons.setdefault(mkey(p.name), {})[str(size)] = solver.why_not(p, size, rosters)
    return {"week": week, "mode": "web", "raids": raids, "reasons": reasons, "by": by}


def _key(name: str, realm: str) -> str:
    return f"{name}-{realm}" if realm and "-" not in name else name


def clean_plan(raw: Any, week: int) -> dict:
    """A plan from the browser, cut down to the fields of the plan format; odd values are dropped."""
    raids = []
    for r in as_list((raw or {}).get("raids") if isinstance(raw, dict) else None)[:12]:
        if not isinstance(r, dict) or r.get("size") not in RAIDS or not isinstance(r.get("night"), int):
            continue
        if not 1 <= r["night"] <= 7:
            continue
        seats, seen = [], set()
        for s in as_list(r.get("seats"))[:r["size"]]:
            if isinstance(s, dict) and isinstance(s.get("k"), str) and 1 < len(s["k"]) < 64 and s.get("r") in ("T", "H", "D"):
                if mkey(s["k"]) not in seen:
                    seen.add(mkey(s["k"]))
                    seats.append({"k": s["k"], "r": s["r"]})
        raid = {"id": str(r.get("id") or f"w{week}-{r['size']}-{len(raids)}")[:40], "size": r["size"],
                "gid": int(r.get("gid") or 0), "night": r["night"], "seats": seats,
                "lead": r["lead"] if isinstance(r.get("lead"), str) and mkey(r["lead"]) in seen else None}
        if isinstance(r.get("st"), int) and not isinstance(r.get("st"), bool) and 0 <= r["st"] <= 23:
            raid["st"] = r["st"]
        if r.get("hand"):
            raid["hand"] = True
        # what the hub wrote and the builder does not show: kept, or publishing here would drop it in the game
        if r.get("second") is True:
            raid["second"] = True
        if isinstance(r.get("of"), str):
            raid["of"] = r["of"][:40]
        if isinstance(r.get("xt"), int) and not isinstance(r.get("xt"), bool) and 1 <= r["xt"] <= 3:
            raid["xt"] = r["xt"]
        raids.append(raid)
    reasons = raw.get("reasons") if isinstance(raw, dict) and isinstance(raw.get("reasons"), dict) else {}
    return {"week": week, "mode": "web", "raids": raids, "reasons": reasons}


def check(plan: dict, cands: list[dict]) -> dict:
    """What to tell the officer about a plan: per raid counts and open seats, and the problems."""
    by = {c["member"]: c for c in cands}
    issues, nights, sizes = [], {}, {}
    out_raids = {}
    for raid in raids_of(plan):
        t = solver.TEMPLATES[raid["size"]]
        count = {"T": 0, "H": 0, "D": 0}
        classes = set()
        for s in seats_of(raid):
            k = mkey(s["k"])
            count[s["r"]] += 1
            c = by.get(k)
            who = c["name"] if c else s["k"].split("-")[0]
            nights.setdefault(k, []).append(raid["night"])
            sizes.setdefault(k, []).append(raid["size"])
            if c is None:
                issues.append({"raid": raid["id"], "who": who, "level": "warn", "text": "has no sign-up"})
                continue
            classes.add(c["cls"])
            st = c["avail"][raid["night"] - 1]
            if st in "BN":
                issues.append({"raid": raid["id"], "who": who, "level": "bad" if st == "N" else "warn",
                               "text": f"said {'No' if st == 'N' else 'Backup only'} for {DAYS[raid['night'] - 1]}"})
            if s["r"] not in c["roles"]:
                issues.append({"raid": raid["id"], "who": who, "level": "warn", "text": f"did not offer {dict(T='tank', H='healer', D='damage')[s['r']]}"})
            if raid["size"] not in c["sizes"]:
                issues.append({"raid": raid["id"], "who": who, "level": "warn", "text": f"did not ask for the {raid['size']}"})
        total = sum(count.values())
        if not raid.get("lead"):
            issues.append({"raid": raid["id"], "who": "", "level": "bad", "text": "has no raid lead"})
        if count["T"] < t["tmin"]:
            issues.append({"raid": raid["id"], "who": "", "level": "warn", "text": f"needs {t['tmin'] - count['T']} more tank(s)"})
        if count["H"] < t["heal"]:
            issues.append({"raid": raid["id"], "who": "", "level": "warn", "text": f"needs {t['heal'] - count['H']} more healer(s)"})
        out_raids[raid["id"]] = {"count": count, "total": total, "open": raid["size"] - total, "classes": len(classes),
                                 "need": {"T": t["tmin"], "H": t["heal"]}}
    for k, ns in nights.items():
        c = by.get(k)
        who = c["name"] if c else k.title()
        for n in {n for n in ns if ns.count(n) > 1}:
            issues.append({"raid": "", "who": who, "level": "bad", "text": f"sits in two raids on {DAYS[n - 1]}"})
        if c and len(set(ns)) > c["n"]:
            issues.append({"raid": "", "who": who, "level": "warn", "text": f"has {len(set(ns))} nights, asked for at most {c['n']}"})
        for size in {s for s in sizes[k] if sizes[k].count(s) > 1}:
            issues.append({"raid": "", "who": who, "level": "warn", "text": f"sits in two raids of size {size}"})
    seated = set(nights)
    bench = [c for c in cands if c["member"] not in seated and not c["stale"]]
    return {"raids": out_raids, "issues": issues, "seated": len(seated), "bench": len(bench)}


def starts(plan: dict, week: int, usual: tuple[int, int], tz: dt.tzinfo) -> dict[str, int]:
    return {r["id"]: when(week, r["night"], r.get("st"), usual, tz) for r in raids_of(plan)}
