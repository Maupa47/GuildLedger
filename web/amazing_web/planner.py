"""The roster builder's logic: sign-ups -> a proposed raid week in the hub's plan format, and the checks on a plan.

The proposal uses the planner of tools/roster-sim (`solver.py`, copied unchanged; web/tests/test_raids.py holds the
two files equal), which follows the hub's Propose: the same sign-ups give the same week, seats and raid hours, with the
hub's default settings (web/tests/test_planner_game.py compares them). What the archive does not hold and the hub
uses: the officers' own planner settings, who is approved as a lead (here everybody who offered counts), pins, closed
nights, who was not online for two weeks. A player's characters share one sign-up and one seat a night (`alts.py`). Both write the same plan format (shared/schema.md 8).
"""

from __future__ import annotations

import datetime as dt
from collections import Counter
from typing import Any

from . import alts, solver
from .archive import Guild
from .raidweek import DAYS, RAIDS, SIZE_BITS, as_list, hours_of, mkey, raids_of, seats_of, state_on, when

STALE_DAYS = 21
MIN_LEVEL = 58       # below it a sign-up does not count (the hub's minLevel)
RAID_HOURS = 3       # how long a raid lasts
EXTRA_MAX = 3        # and how much longer it may run, at most
USUAL = (20, 0)
CANNOT = "said they cannot make it"   # the reason of a seat given back (the hub's OrgPlan.lua, Plan.CANNOT)
SLIDERS = [  # key, label, min, max, what it does
    ("want", "Wants the night", 0, 20, "How much a seat on a night marked Want counts."),
    ("can", "Can come", 0, 20, "How much a seat on a night marked Can counts."),
    ("satout", "Sat out last week", 0, 20, "Players without a seat last week are placed first."),
    ("reliable", "Reliable", 0, 50, "What ten strikes take off (declines and no-shows, Officers > Data), less for fewer. 0 = off."),
    ("buddy", "Raids with a friend", 0, 20, "The players named under \"I'd like to raid with\" are in the same group."),
    ("class_missing", "Missing class (10)", 0, 40, "A class the ten does not have yet, while it has fewer than five."),
    ("style", "Same style", 0, 20, "Players who like it competitive sit together, and so do relaxed ones. 0 = off."),
    ("scarce", "Save tanks and healers", 0, 20, "Avoid using a possible tank or healer as damage while those are short."),
    ("tank_missing", "Empty tank seat", 0, 60, "What an unfilled tank seat costs a group."),
    ("seat_missing", "Empty healer seat", 0, 60, "What an unfilled healer seat costs a group."),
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
    out, by = [], guild.strikes(now)
    for member, su in guild.signups.items():
        rec = su["rec"]
        if su["off"] or rec.get("off") or rec.get("p") == 0:      # 0: not raiding on this one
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
            "reserve": rec.get("e") is True and not rec.get("l"), "level": (m or {}).get("level"), "member_of": m is not None,
            "sizes": sorted(size for size, bit in SIZE_BITS.items() if s & bit) or [10, 20, 40],
            "n": rec.get("n") if isinstance(rec.get("n"), int) else 2,
            "avail": "".join(state_on(rec, week, n, tz) for n in range(1, 8)),
            "buddies": [mkey(rec[k]) for k in ("b", "b2", "b3") if rec.get(k)],
            "stale": bool(ok and now - ok > STALE_DAYS * 86400), "style": rec.get("m") or "", "hours": rec.get("h") or "",
            "strikes": by.get(guild.owner(member), {}).get("strikes", 0),
            "player": guild.owner(member), "prio": rec.get("p") or 1,
            "src": su["src"], "at": su["at"], "signed": rec.get("f") or rec.get("at") or su["at"],
        })
    several = Counter(c["player"] for c in out)
    for c in out:
        c["alt"] = (alts.NAMES[c["prio"]].lower() + (f", alt of {guild.name(c['player'])}" if c["player"] != c["member"] else "")
                    if several[c["player"]] > 1 else "")
    return sorted(out, key=lambda c: c["name"].lower())


def who_sat_out(last: dict | None) -> set[str]:
    """Who asked for a raid last week and got none (the plan's reasons), as in the hub (OrgPlan.lua, Plan.SatOut):
    whoever had a seat of that size and gave it back did not sit out."""
    gave_back = set()
    for rid, by_key in as_dict((last or {}).get("answers")).items():
        part = str(rid).split("-")
        for k, a in as_dict(by_key).items():
            if len(part) > 2 and as_dict(a).get("a") == "no":
                gave_back.add((mkey(k), part[1]))
    return {mkey(k) for k, by_size in as_dict(as_dict((last or {}).get("plan")).get("reasons")).items()
            for size, why in as_dict(by_size).items() if why != CANNOT and (mkey(k), str(size)) not in gave_back}


def propose(guild: Guild, week: int, tz: dt.tzinfo, now: int, custom: dict | None = None, tries: int = 30,
            by: str = "", usual: tuple[int, int] = USUAL) -> dict:
    # players of other guilds are seated by hand: members come first, and the archive does not say who is accepted
    everybody = candidates(guild, week, tz, now)
    cands = sorted((c for c in everybody if not c["stale"] and c["member_of"] and (c["level"] or 60) >= MIN_LEVEL),
                   key=lambda c: c["name"])
    sat_out = {guild.owner(k) for k in who_sat_out(guild.plan(week - 1))}      # by player
    known = {c["member"] for c in cands}
    w = weights(custom)
    players = []
    for c in cands:
        players.append(solver.Player(
            id=c["member"], name=c["name"], cls=c["cls"] or "?", roles=c["roles"], lead=c["lead"], sizes=set(c["sizes"]),
            max_nights=c["n"], avail=list(c["avail"]), ilvl=0.0,
            satout=c["player"] in sat_out, strikes=c["strikes"] if w["reliable"] else 0, buddies=[b for b in c["buddies"] if b in guild.index],
            reserve=c["reserve"], style=c["style"] if c["style"] in ("C", "R") else None, signed=c["signed"],
            level=c["level"], player=c["player"], prio=c["prio"]))
    solver.seed_rng(week)            # the same sign-ups and weights give the same week
    result = solver.solve_best_of(players, tries=max(0, min(60, tries)), W=w) if players else {}
    realm = realm_of(guild)
    raids, reasons = [], {}
    # why not: once per player, for the character they like best, and only for a raid none of theirs is in
    face: dict = {}
    for p in players:
        f, low = face.get(p.player), (p.level or 60) < solver.SEAT_LEVEL
        if f is None or (low, p.prio) < ((f.level or 60) < solver.SEAT_LEVEL, f.prio):
            face[p.player] = p
    for size in (40, 20, 10):
        rosters = result.get(size, [])
        for r in rosters:
            lead = next((p for p, _ in r.members if p.lead), None) or next((p for p, _ in r.members if p.reserve), None)
            raids.append({
                "id": f"w{week}-{size}-{r.gid}", "size": size, "gid": r.gid, "night": r.night + 1,
                "lead": _key(lead.name, realm) if lead else None,
                "seats": [{"k": _key(p.name, realm), "r": role} for p, role in r.members]})
        for p in players:
            if face[p.player] is p and size in p.sizes and size not in p.placed and size not in p.me.placed:
                reasons.setdefault(mkey(p.name), {})[str(size)] = solver.why_not(p, size, rosters)
    plan = {"week": week, "mode": "web", "raids": raids, "reasons": reasons, "by": by}
    hours = {c["member"]: c["hours"] for c in everybody}
    for raid in raids:
        w = window(raid, hours, usual[0])
        if w["st"] != usual[0]:          # the guild's own time needs no field
            raid["st"] = w["st"]
        if w["xt"]:
            raid["xt"] = w["xt"]
    return plan


def as_dict(v: Any) -> dict:
    return v if isinstance(v, dict) else {}


def can_raid(hours: str, st: int, length: int, usual: int) -> bool:
    """Do a sign-up's hours cover a raid from `st` on? Without hours only the guild's usual time does."""
    span = hours_of(hours)
    if span is None:
        return st == usual and length <= RAID_HOURS
    return (st - span[0]) % 24 + length <= span[1]


def window(raid: dict, hours: dict[str, str], usual: int, st: int | None = None) -> dict:
    """The start at which most of a raid's members can come (the hub's Plan.Window; the hours never decide who is seated).
    Ties go to the start nearest the usual one. `st` = look at this start instead. Returns the start, how many can
    come, and by how many hours it could run longer with all of them."""
    all_hours = [hours.get(mkey(s["k"]), "") for s in seats_of(raid)]

    def count(start: int, length: int) -> int:
        return sum(can_raid(h, start, length, usual) for h in all_hours)

    def away(h: int) -> int:
        return min((h - usual) % 24, (usual - h) % 24)

    if st is None:
        st = min(range(24), key=lambda h: (-count(h, RAID_HOURS), away(h), h))
    fit, xt = count(st, RAID_HOURS), 0
    while fit and xt < EXTRA_MAX and count(st, RAID_HOURS + xt + 1) == fit:
        xt += 1
    return {"st": st, "fit": fit, "xt": xt}


def settle(plan: dict, cands: list[dict], usual: int) -> None:
    """After a change by hand: the start is the raid lead's, how much longer it could run follows from the seats; and who
    has a seat now keeps no "why not" for that size (it decides who sat out next week)."""
    for raid in raids_of(plan):
        seated = {mkey(s["k"]) for s in seats_of(raid)}
        for k, by_size in as_dict(plan.get("reasons")).items():
            if mkey(k) in seated and isinstance(by_size, dict):
                by_size.pop(str(raid["size"]), None)
    plan["reasons"] = {k: v for k, v in as_dict(plan.get("reasons")).items() if v}
    hours = {c["member"]: c["hours"] for c in cands}
    for raid in raids_of(plan):
        raid.pop("xt", None)
        xt = window(raid, hours, usual, raid.get("st", usual))["xt"]
        if xt:
            raid["xt"] = xt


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


def check(plan: dict, cands: list[dict], usual: int = USUAL[0]) -> dict:
    """What to tell the officer about a plan: per raid counts and open seats, and the problems."""
    by = {c["member"]: c for c in cands}
    hours = {c["member"]: c["hours"] for c in cands}
    issues, nights, sizes = [], {}, {}       # nights by player, sizes by character: a second character may fill an open seat
    player = lambda k: by[k]["player"] if k in by else k                                                          # noqa: E731
    seated_as: dict[str, list[str]] = {}
    out_raids = {}
    for raid in raids_of(plan):
        t = solver.TEMPLATES[raid["size"]]
        count = {"T": 0, "H": 0, "D": 0}
        classes = set()
        start = raid.get("st", usual)
        for s in seats_of(raid):
            k = mkey(s["k"])
            count[s["r"]] += 1
            c = by.get(k)
            who = c["name"] if c else s["k"].split("-")[0]
            nights.setdefault(player(k), []).append(raid["night"])
            if who not in seated_as.setdefault(player(k), []):
                seated_as[player(k)].append(who)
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
            if hours_of(c["hours"]) and not can_raid(c["hours"], start, RAID_HOURS, usual):
                issues.append({"raid": raid["id"], "who": who, "level": "warn",
                               "text": f"can raid {c['hours'][:2]}:00 to {c['hours'][2:]}:00, the raid is {start:02d}:00 to {(start + RAID_HOURS) % 24:02d}:00"})
            if (c["level"] or 60) < solver.SEAT_LEVEL:
                issues.append({"raid": raid["id"], "who": who, "level": "warn", "text": f"is level {c['level']}"})
            if raid["size"] not in c["sizes"]:
                issues.append({"raid": raid["id"], "who": who, "level": "warn", "text": f"did not ask for the {raid['size']}"})
        total = sum(count.values())
        if not raid.get("lead"):
            issues.append({"raid": raid["id"], "who": "", "level": "bad", "text": "has no raid lead"})
        if count["T"] < t["tmin"]:
            issues.append({"raid": raid["id"], "who": "", "level": "warn", "text": f"needs {t['tmin'] - count['T']} more tank(s)"})
        if count["H"] < t["heal"]:
            issues.append({"raid": raid["id"], "who": "", "level": "warn", "text": f"needs {t['heal'] - count['H']} more healer(s)"})
        best = window(raid, hours, usual)
        out_raids[raid["id"]] = {"start": start, "fit": window(raid, hours, usual, start)["fit"], "best": best["st"], "best_fit": best["fit"],
                                 "xt": raid.get("xt", 0), "styles": [sum(by.get(mkey(s["k"]), {}).get("style") == k for s in seats_of(raid)) for k in "CR"],
                                 "count": count, "total": total, "open": raid["size"] - total, "classes": len(classes),
                                 "need": {"T": t["tmin"], "H": t["heal"]}}
    for k, ns in nights.items():
        c = by.get(k) or next((c for c in cands if c["player"] == k), None)
        who = seated_as[k][0] + (f" (also as {', '.join(seated_as[k][1:])})" if len(seated_as[k]) > 1 else "")
        for n in {n for n in ns if ns.count(n) > 1}:
            issues.append({"raid": "", "who": who, "level": "bad", "text": f"sits in two raids on {DAYS[n - 1]}"})
        if c and len(set(ns)) > c["n"]:
            issues.append({"raid": "", "who": who, "level": "warn", "text": f"has {len(set(ns))} nights, asked for at most {c['n']}"})
    for k, of in sizes.items():
        for size in {s for s in of if of.count(s) > 1}:
            issues.append({"raid": "", "who": by[k]["name"] if k in by else k.title(), "level": "warn", "text": f"sits in two raids of size {size}"})
    seated = set(nights)
    bench = {c["player"] for c in cands if c["player"] not in seated and not c["stale"]}
    return {"raids": out_raids, "issues": issues, "seated": len(seated), "bench": len(bench)}


def starts(plan: dict, week: int, usual: tuple[int, int], tz: dt.tzinfo) -> dict[str, int]:
    return {r["id"]: when(week, r["night"], r.get("st"), usual, tz) for r in raids_of(plan)}
