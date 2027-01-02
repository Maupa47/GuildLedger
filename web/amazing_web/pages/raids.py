"""Raids: the published weeks, the sign-up, the history and the roster builder."""

from __future__ import annotations

import datetime as dt
import json

from .. import alts, catalog, planner
from ..core import GUEST, LEAD, OFFICER, VERIFIED, Ctx, loads, local, now, page
from ..raidweek import DAYS, MAX_DATES, RAIDS, clean_rec, dates_of, first_day, mkey, numbers, raids_of, seats_of, short, title, week_of
from .common import my_keys, signup_state, usual, week_view

SIGNUP_WEEKS = 12     # the calendar of the sign-up, as in the hub


def _week(c: Ctx) -> int:
    wk = week_of()
    w = c.qi("week", wk) if c.request.method == "GET" else c.fi("week", wk)
    return w if wk - 520 <= w <= wk + 8 else wk


@page("/raids", level=GUEST)
def raids(c: Ctx):
    wk, week = week_of(), _week(c)
    view = week_view(c, week)
    weeks = [(w, first_day(w, c.cfg.tz), bool(c.guild.plan(w))) for w in (wk - 1, wk, wk + 1, wk + 2)]
    draft = c.db.w1("SELECT at, by FROM plans WHERE week=? AND state='draft'", (week,)) if c.level >= LEAD else None
    return c.render("raids.html", title="Raids", view=view, week=week, this_week=wk, weeks=weeks, signup=signup_state(c),
                    first=first_day(week, c.cfg.tz), draft=draft, now_ts=now())


@page("/raids/answer", level=GUEST, methods=("POST",))
def answer(c: Ctx):
    week, raid, a = _week(c), c.f("raid", limit=40), c.f("a")
    p = c.guild.plan(week)
    mine = my_keys(c)
    seat = next((s for r in raids_of((p or {}).get("plan")) if r["id"] == raid for s in seats_of(r) if mkey(s["k"]) in mine), None)
    if not seat or a not in ("yes", "no"):
        return c.redirect("/raids", "You have no seat in that raid.", "warn")
    c.db.x("INSERT INTO answers(week, raid, member, a, at) VALUES(?,?,?,?,?) ON CONFLICT(week, raid, member)"
           " DO UPDATE SET a=excluded.a, at=excluded.at", (week, raid, mkey(seat["k"]), a, now()))
    if a == "no":
        r = next(r for r in raids_of(p["plan"]) if r["id"] == raid)
        lead_uid = c.guild.uid_by_member.get(c.guild.owner(mkey(r.get("lead")))) if r.get("lead") else None
        if lead_uid:
            c.db.notify(lead_uid, "seat", f"{c.name} can't make it", title(r, numbers(raids_of(p["plan"]), usual(c))), f"/raids?week={week}")
    back = local(c.f("back"), "/raids")
    return c.redirect(back, "Thanks, the raid lead sees your answer." if a == "yes" else "Noted. Your raid lead is told.")


# ---------------------------------------------------------------------- the sign-up

@page("/raids/signup", level=GUEST, methods=("GET", "POST"), switch="signup_web")
def signup(c: Ctx):
    g = c.guild
    target, other = c.member, None
    who = mkey(c.q("for") if c.request.method == "GET" else c.f("for"))
    if who and who != c.member:
        if c.level < OFFICER:
            return c.deny(OFFICER)
        target, other = who, g.name(who)
    if not target and c.looking:
        return c.deny(VERIFIED)
    if not target:
        return c.render("error.html", 403, title="No character yet",
                        text="The website does not know your character yet, so it cannot keep a sign-up for you. Ask an officer.")
    su = g.signup_of(target)
    rec = dict((su or {}).get("rec") or {})
    live = bool(su and not su["off"])
    chars = _chars(g, target, su)
    back = "/raids/signup" + (f"?for={target}" if other else "")
    if c.request.method == "POST":
        if c.f("withdraw"):
            rec.update(at=now(), off=True)
            rec.pop("x", None)             # an earlier officer's change is not who withdraws now
            if other:
                rec["x"] = c.name
            for member, one in alts.take_off(rec, target, [x["member"] for x in chars[1:]], g.name).items():
                _save_signup(c, member, g.name(member) if member != target else other or c.name, one, off=True)
            return c.redirect(back, "The sign-up is withdrawn.")
        for i, x in enumerate(chars):
            tail = f"_{x['member']}" if i else ""
            picked = "".join(r for r in dict.fromkeys(c.f(k + tail) for k in ("r1", "r2", "r3")) if r in ("T", "H", "D"))
            if c.f("p" + tail) in ("0", "1", "2", "3"):          # without an answer the character stays as it was
                x["p"], x["r"] = int(c.f("p" + tail)), picked
            elif not i:
                x["r"] = picked
            if x["p"] and not x["r"]:
                x["r"] = "D"
        if not any(x["p"] for x in chars):
            return c.redirect(back, "Pick at least one character to raid with, or withdraw the sign-up.", "warn")
        form = {"r": chars[0]["r"], "l": c.f("lead") == "yes" or c.f("l"), "e": c.f("lead") == "res" or c.f("e"), "s10": c.f("s10"), "s20": c.f("s20"), "s40": c.f("s40"),
                "n": c.f("n"), "w": "".join(c.f(f"w{i}") or "N" for i in range(7)), "b": c.f("b"), "b2": c.f("b2"),
                "b3": c.f("b3"), "m": c.f("mC") + c.f("mR"),
                "h": (c.f("h1").zfill(2) + c.f("h2").zfill(2)) if c.f("h1") and c.f("h2") else "",
                "d": {k[2:]: v for k, v in c.form.items() if k.startswith("d_") and isinstance(v, str) and v}}
        new = clean_rec(form, rec if live else None, now())
        new["p"] = chars[0]["p"]
        if other:
            new["x"] = c.name
        for member, one in alts.spread(new, target, chars[1:], g.name).items():
            _save_signup(c, member, g.name(member) if member != target else other or (su or {}).get("name") or c.name, one, off=False)
        return c.redirect(back, "Your sign-up is saved." if not other else f"{other}'s sign-up is saved.")
    today = dt.datetime.now(c.cfg.tz).date()
    first = first_day(week_of(), c.cfg.tz)
    dates = [(first + dt.timedelta(days=i)) for i in range(SIGNUP_WEEKS * 7)]
    return c.render("signup.html", title="Raid sign-up", su=su, rec=rec if live else {}, live=live, other=other, target=target, su_chars=chars,
                    prios=[(p, alts.NAMES[p]) for p in (1, 2, 3, 0)], today=today, max_dates=MAX_DATES, own=dates_of(rec) if live else {},
                    state=signup_state(c) if not other else None, days=DAYS, dates=dates, raid_names=RAIDS,
                    names=sorted(m["name"] for m in g.members if (m["level"] or 0) >= 58), start=usual(c))


def _chars(g, target: str, su: dict | None) -> list[dict]:
    """The player's characters in the form, this one first: {member, name, cls, level, r, p}. One nobody named is not raiding."""
    live = bool(su and not su["off"])
    out = []
    for member in [target, *g.raid_chars(target)]:
        s, m = su if member == target else g.signups.get(member), g.index.get(member) or {}
        on = bool(s and not s["off"])
        rec = s["rec"] if on else {}
        out.append({"member": member, "name": g.name(member), "cls": m.get("cls", ""), "cls_name": m.get("class") or "", "level": m.get("level"),
                    "r": rec.get("r") or "", "p": rec.get("p", 1) if on else (1 if member == target and not live else 0)})
    return out


def _save_signup(c: Ctx, member: str, name: str, rec: dict, off: bool) -> None:
    c.db.x("INSERT INTO signups(member, name, user_id, at, off, rec) VALUES(?,?,?,?,?,?) ON CONFLICT(member) DO UPDATE SET"
           " name=excluded.name, user_id=excluded.user_id, at=excluded.at, off=excluded.off, rec=excluded.rec",
           (member, name, c.user["id"], rec["at"], int(off), json.dumps(rec, separators=(",", ":"))))


# ---------------------------------------------------------------------- raids that happened

@page("/raids/history", level=VERIFIED)
def history(c: Ctx):
    rows = c.guild.raids(limit=120)
    inst = c.qi("instance")
    names = sorted({(r["instance_id"], r["name"]) for r in rows}, key=lambda x: x[1])
    if inst:
        rows = [r for r in rows if r["instance_id"] == inst]
    mine = my_keys(c)
    for r in rows:
        r["was_there"] = any(mkey(p) in mine for p in r["players"])
    return c.render("raid_history.html", title="Raid history", rows=rows, names=names, inst=inst, progress=c.guild.progress)


@page("/raids/builder", level=LEAD, switch="builder")
def builder(c: Ctx):
    week = _week(c)
    g = c.guild
    draft = c.db.w1("SELECT * FROM plans WHERE week=? AND state='draft'", (week,))
    pub = g.plan(week)
    plan = loads(draft["plan"], None) if draft else (pub["plan"] if pub else {"week": week, "raids": []})
    plan = planner.clean_plan(plan, week)
    cands = planner.candidates(g, week, c.cfg.tz, now())
    w = planner.weights(loads(draft["weights"], {}) if draft else {})
    first = first_day(week, c.cfg.tz)
    data = {"week": week, "plan": plan, "cands": cands, "weights": w, "check": planner.check(plan, cands, usual(c)[0]),
            "starts": planner.starts(plan, week, usual(c), c.cfg.tz), "usual": usual(c)[0], "raidNames": RAIDS,
            "days": [{"n": i + 1, "name": DAYS[i], "date": (first + dt.timedelta(days=i)).strftime("%d.%m.")} for i in range(7)],
            "sliders": [{"key": k, "label": lab, "min": lo, "max": hi, "help": h} for k, lab, lo, hi, h in planner.SLIDERS],
            "templates": {str(k): v for k, v in planner.solver.TEMPLATES.items()},
            "state": "draft" if draft else ("published" if pub else "empty"), "realm": planner.realm_of(g)}
    return c.render("builder.html", title="Roster builder", data=data, week=week, this_week=week_of(), first=first,
                    pub=pub, draft=draft)


@page("/raids/builder/propose", level=LEAD, methods=("POST",), switch="builder")
def builder_propose(c: Ctx):
    week = _week(c)
    custom = c.form.get("weights") if isinstance(c.form.get("weights"), dict) else {}
    plan = planner.propose(c.guild, week, c.cfg.tz, now(), custom, tries=c.fi("tries", 30, 0, 60), by=c.name, usual=usual(c))
    return _store_draft(c, week, plan, custom)


@page("/raids/builder/save", level=LEAD, methods=("POST",), switch="builder")
def builder_save(c: Ctx):
    week = _week(c)
    plan = planner.clean_plan(c.form.get("plan"), week)
    return _store_draft(c, week, plan, c.form.get("weights") if isinstance(c.form.get("weights"), dict) else {})


def _store_draft(c: Ctx, week: int, plan: dict, custom: dict):
    plan = planner.clean_plan(plan, week)
    cands = planner.candidates(c.guild, week, c.cfg.tz, now())
    planner.settle(plan, cands, usual(c)[0])
    c.db.x("INSERT INTO plans(week, state, rev, at, by, plan, weights) VALUES(?, 'draft', 0, ?, ?, ?, ?) ON CONFLICT(week, state)"
           " DO UPDATE SET at=excluded.at, by=excluded.by, plan=excluded.plan, weights=excluded.weights",
           (week, now(), c.name, json.dumps(plan, separators=(",", ":")), json.dumps(planner.weights(custom))))
    return c.json({"plan": plan, "check": planner.check(plan, cands, usual(c)[0]), "starts": planner.starts(plan, week, usual(c), c.cfg.tz)})


@page("/raids/builder/publish", level=LEAD, methods=("POST",), switch="builder")
def builder_publish(c: Ctx):
    week = _week(c)
    g = c.guild
    draft = c.db.w1("SELECT * FROM plans WHERE week=? AND state='draft'", (week,))
    if not draft:
        return c.json({"ok": False, "error": "There is no draft for this week."}, 400)
    plan = planner.clean_plan(loads(draft["plan"], {}), week)
    old = g.plan(week)
    rev = (old["rev"] if old else 0) + 1
    c.db.x("INSERT INTO plans(week, state, rev, at, by, plan) VALUES(?, 'published', ?, ?, ?, ?) ON CONFLICT(week, state)"
           " DO UPDATE SET rev=excluded.rev, at=excluded.at, by=excluded.by, plan=excluded.plan",
           (week, rev, now(), c.name, json.dumps(plan, separators=(",", ":"))))
    c.db.x("DELETE FROM plans WHERE week=? AND state='draft'", (week,))
    # tell everybody whose seats changed
    def seats(p):
        out: dict[str, set] = {}
        for r in raids_of(p):
            for s in seats_of(r):
                out.setdefault(g.owner(mkey(s["k"])), set()).add((r["id"], r["night"], r.get("st")))
        return out
    was, new = seats((old or {}).get("plan")), seats(plan)
    told = 0
    for member in set(was) | set(new):
        uid = g.uid_by_member.get(member)
        if not uid or was.get(member) == new.get(member):
            continue
        if member not in was:
            c.db.notify(uid, "roster", "The raid week is published: you have a seat", "Open it and tell us if you can come.", f"/raids?week={week}")
        elif member not in new:
            c.db.notify(uid, "seat", "Your raid seat was taken off", "The raid week changed.", f"/raids?week={week}")
        else:
            c.db.notify(uid, "seat", "Your raid seat changed", "Another raid, day or time: please look.", f"/raids?week={week}")
        told += 1
    c.db.audit(c.user, "publish", f"week {week} rev {rev}, {len(plan['raids'])} raids, {told} told")
    return c.json({"ok": True, "rev": rev, "told": told})


@page("/raids/builder/discard", level=LEAD, methods=("POST",), switch="builder")
def builder_discard(c: Ctx):
    c.db.x("DELETE FROM plans WHERE week=? AND state='draft'", (_week(c),))
    return c.json({"ok": True})


@page("/raids/picture", level=OFFICER)
def picture(c: Ctx):
    """The published week as one picture for Discord (admin, 2026-12-28); static/js/picture.js draws it. Who said no is not on it."""
    wk, week = week_of(), _week(c)
    first = first_day(week, c.cfg.tz)
    last = first + dt.timedelta(days=6)
    out = []
    for r in (week_view(c, week) or {}).get("raids", []):
        at = dt.datetime.fromtimestamp(r["start"], c.cfg.tz)
        roles = [{"code": code, "label": label, "names": [{"name": s["name"], "cls": s["cls"]} for s in seats if s["a"] != "no"]}
                 for code, label, seats in r["by_role"]]
        out.append({"id": r["id"], "no": r["nr"], "second": r["second"], "name": RAIDS.get(r["size"], "Raid"), "size": r["size"],
                    "seated": r["seated"], "open": r["open"], "day": f"{at:%A} {at.day} {at:%B}, {at:%H:%M}",
                    "lead": r["lead"], "lead_cls": (c.guild.index.get(mkey(r["lead"])) or {}).get("cls", "") if r["lead"] else "",
                    "roles": [x for x in roles if x["names"]]})
    data = {"guild": c.cfg.guild_name, "raids": out, "file": f"raids-{first:%Y-%m-%d}.png",
            "week": f"Raid week {first.day} {first:%B} to {last.day} {last:%B}"}
    return c.render("raid_picture.html", title="Picture of the week", data=data, week=week, this_week=wk, first=first,
                    weeks=[(w, first_day(w, c.cfg.tz)) for w in (wk - 1, wk, wk + 1, wk + 2)])


@page("/raids/{rid:path}", level=VERIFIED)
def raid(c: Ctx):
    r = c.guild.raid(c.request.path_params["rid"])
    if not r:
        return c.not_found("raid")
    g = c.guild
    players = []
    for p in r["players"]:
        m = g.index.get(mkey(p)) or {}
        players.append({"name": m.get("name") or short(p), "cls": m.get("cls", ""), "class": m.get("class") or "", "known": bool(m)})
    by_class: dict[str, list] = {}
    for p in players:
        by_class.setdefault(p["class"] or "Guests and others", []).append(p)
    inst = catalog.instances().get(r["instance_id"] or 0)
    guide = c.db.w1("SELECT slug FROM guides WHERE instance_id=? AND published=1", (r["instance_id"],))
    return c.render("raid.html", title=r["name"], r=r, by_class=sorted(by_class.items()), n=len(players), inst=inst, guide=guide)
