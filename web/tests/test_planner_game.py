"""The website's "Propose a week" against the game's Propose: the same made-up sign-ups give the same week."""

from __future__ import annotations

import datetime as dt
import random
from types import SimpleNamespace

import pytest
from site_helpers import REPO

from amazing_web import alts, planner
from amazing_web.raidweek import WEEK, WEEK_ORIGIN, mkey, raids_of, seats_of

NOW, NEXT = 1796900000, 1094      # Thursday 2026-12-10; the raid week after it
TZ = dt.timezone(dt.timedelta(hours=1))
ROLES = {"WARRIOR": ["TD", "DT", "D"], "PALADIN": ["HD", "TD", "DH"], "PRIEST": ["HD", "DH", "D"], "DRUID": ["TH", "HD", "TD", "D"],
         "SHAMAN": ["HD", "D"], "MAGE": ["D"], "ROGUE": ["D"], "HUNTER": ["D"], "WARLOCK": ["D"]}
HOURS = [None, None, "1923", "1822", "2000", "2002", "1800", "2101", "1012"]


def _guild(seed: int, n: int, twinks: int = 0):
    """The same guild twice: as the website's archive shows it, and as the hub's tables. `twinks`: so many players bring
    a second character, half of them a third."""
    rng = random.Random(seed)
    names = [f"P{i:03d}" for i in range(n)]
    hours = HOURS + ["1822"] * 9 * (seed % 2)        # every second guild likes to start early
    index, signups, recs, roster = {}, {}, {}, {}
    for name in names:
        cls = rng.choice(list(ROLES))
        level = rng.choices([60, 59, 57], (94, 4, 2))[0]
        age = rng.choice([1, 3, 10, 20, 25]) * 86400 + rng.randrange(9)
        rec = {"v": 1, "at": NOW - age, "ok": NOW - age, "r": rng.choice(ROLES[cls]), "s": rng.choice([7, 7, 7, 3, 1, 4]),
               "n": rng.choice([1, 2, 2, 3]), "w": "".join(rng.choices("WCBN", (4, 3, 1, 3), k=7)), "f": NOW - 30 * 86400 + rng.randrange(50) * 7200}
        if rng.random() < 0.12:
            rec["l"] = True
        elif rng.random() < 0.1:
            rec["e"] = True
        for key in ("b", "b2", "b3"):
            if rng.random() < 0.2:
                rec[key] = rng.choice(names + ["Nobody"])
        if rng.random() < 0.6:
            rec["m"] = rng.choice(["C", "R", "CR"])
        if h := rng.choice(hours):
            rec["h"] = h
        if rng.random() < 0.2:
            rec["d"] = {(dt.date(2026, 12, 16) + dt.timedelta(days=rng.randrange(7))).strftime("%Y%m%d"): rng.choice("WCBN")}
            if len(recs) % 2:                             # as the dates after the first 20 travel
                rec["d2"] = "".join(*rec.pop("d").items())
        recs[name], m = rec, mkey(name)
        index[m] = {"member": m, "name": name, "cls": cls, "class": cls.title(), "level": level, "in_guild": 1}
        signups[m] = {"name": name, "rec": rec, "off": 0, "src": "game", "at": rec["at"]}
        roster[f"{name}-Realm"] = {"name": name, "level": level, "class": cls, "seen": NOW}
    links = {}
    if twinks:
        free = rng.sample(names, len(names))
        for i in range(twinks):
            main, *alts_ = [free.pop() for _ in range(2 + i % 2)]
            chars = [main, *alts_]
            links.update({x: main for x in alts_})
            told = {x: (rng.choice([1, 1, 2, 3, 0]), recs[x]["r"]) for x in chars}
            for x in chars:
                rec = recs[x]
                if rng.random() < 0.7:                    # an older client's record names nobody
                    rec["p"] = told[x][0]
                    rec.update({f"a{j}": f"{told[o][0]}{told[o][1]} {o}" for j, o in enumerate([o for o in chars if o != x], 1)})
            if i % 3 == 0:                                # known only from the others' records
                gone = alts_[-1]
                del recs[gone], signups[mkey(gone)]
    owner = {mkey(k): mkey(v) for k, v in links.items()}
    sat_out = {f"{x}-Realm": {"10": "no seat in your roles"} for x in rng.sample(names, n // 5)}
    strikes = {f"{x}-Realm": rng.choice([1, 2.5, 4, 13.5]) for x in rng.sample(names, n // 5)}
    strikes = {f"{links.get(k[:-6], k[:-6])}-Realm": v for k, v in strikes.items()}      # a player's, not a character's
    by_player = {mkey(k): {"strikes": v} for k, v in strikes.items()}
    plans = {NEXT - 1: {"plan": {"raids": [], "reasons": sat_out}}}
    web = SimpleNamespace(key="g", index=index, signups=alts.merge(signups, lambda k: owner.get(k, k), lambda k: index[k]["name"], index.__contains__),
                          owner=lambda k: owner.get(k, k), plan=plans.get, name=lambda k: index[k]["name"],
                          strikes=lambda now: by_player,
                          db=SimpleNamespace(a1=lambda *a: None))
    leads = {f"{index[k]['name']}-Realm": True for k, su in web.signups.items() if su["rec"].get("l")}    # everybody who offered counts here
    game = ({f"{k}-Realm": r for k, r in recs.items()}, roster, leads,
            {k: True for k in sat_out}, NEXT, NOW, strikes, {f"{k}-Realm": f"{v}-Realm" for k, v in links.items()})
    return web, game


@pytest.fixture(scope="module")
def propose_in_game():
    lj = pytest.importorskip("lupa.luajit21")
    lua = lj.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ADDON = (REPO / "addon" / "AmazingHub").as_posix()
    run = lua.execute(f"return dofile([[{(REPO / 'addon' / 'tests' / 'hub_org_propose.lua').as_posix()}]])")

    def table(v):
        return lua.table_from({k: table(x) for k, x in v.items()}) if isinstance(v, dict) else v
    return lambda *a: run(*(table(x) for x in a))


CASES = [(s, n, 0) for s, n in enumerate([12, 14, 25, 40, 40, 60, 60, 60, 90, 90])]
CASES += [(20 + s, n, n // 5) for s, n in enumerate([14, 25, 40, 40, 60, 60, 60, 90, 90, 90])]     # players with several characters


@pytest.mark.parametrize("seed,n,twinks", CASES)
def test_the_website_proposes_the_games_week(propose_in_game, seed, n, twinks):
    assert WEEK_ORIGIN + NEXT * WEEK > NOW
    web, game = _guild(seed, n, twinks)
    ours = planner.propose(web, NEXT, TZ, NOW)
    theirs = propose_in_game(*game)

    def week(raids):
        return sorted(raids, key=lambda r: (r[0], r[1]))
    got = week([(r["size"], r["gid"], r["night"], r.get("st"), r.get("xt"), mkey(r["lead"]), [(mkey(s["k"]), s["r"]) for s in seats_of(r)])
                for r in raids_of(ours)])
    want = week([(r.size, r.gid, r.night, r.st, r.xt, mkey(r.lead), [(mkey(s.k), s.r) for s in r.seats.values()])
                 for r in theirs.raids.values()])
    assert got == want
    assert ours["reasons"] == {mkey(k): {str(size): why for size, why in v.items()} for k, v in theirs.reasons.items()}
    assert len(got) >= n // 30, "the case says something"
    if twinks:
        nights = [(web.owner(mkey(s["k"])), r["night"]) for r in raids_of(ours) for s in seats_of(r)]
        assert len(nights) == len(set(nights)), "one seat a night, whichever character it is"
    elif seed % 2 and n >= 60:
        assert any(r[3] for r in got), "a raid at its own hour"


def test_hours_and_style_change_the_week():
    web, _ = _guild(5, 60)
    fit = lambda plan: sum(abs(c - r) for c, r in (x["styles"] for x in planner.check(plan, planner.candidates(web, NEXT, TZ, NOW))["raids"].values()))  # noqa: E731
    off, strong = (planner.propose(web, NEXT, TZ, NOW, {"style": w}, tries=5) for w in (0, 20))
    assert fit(strong) > fit(off), "the slider brings players of one style together"


def test_the_start_goes_where_most_can_come():
    def look(hours, st=None):
        raid = {"seats": [{"k": f"M{i}-R", "r": "D"} for i in range(len(hours))]}
        w = planner.window(raid, {f"m{i}": h for i, h in enumerate(hours)}, 20, st)
        return w["st"], w["fit"], w["xt"]
    assert look(["", ""]) == (20, 2, 0)                      # the same cases as addon/tests/hub_org_week.lua
    assert look(["1823", "1823", "1922"]) == (19, 3, 0)
    assert look(["1802", "1802"]) == (20, 2, 3)
    assert look(["1802", ""]) == (20, 2, 0)
    assert look(["1720", "1720", ""]) == (17, 2, 0)
    assert look(["1720", "1720", ""], 20) == (20, 1, 0)


def test_a_guest_is_left_to_the_officer_and_problems_with_hours_are_named():
    web, _ = _guild(3, 40)
    web.signups["stranger"] = {"name": "Stranger", "off": 0, "src": "web", "at": NOW,
                               "rec": {"v": 1, "at": NOW, "ok": NOW, "r": "THD", "l": True, "s": 7, "n": 7, "w": "WWWWWWW", "h": "1518"}}
    plan = planner.propose(web, NEXT, TZ, NOW, tries=2)
    assert "stranger" not in {mkey(s["k"]) for r in raids_of(plan) for s in seats_of(r)}
    raid = {"id": "x", "size": 10, "gid": 0, "night": 1, "seats": [{"k": "Stranger", "r": "T"}], "lead": "Stranger"}
    seen = planner.check({"raids": [raid]}, planner.candidates(web, NEXT, TZ, NOW))
    assert "can raid 15:00 to 18:00, the raid is 20:00 to 23:00" in [i["text"] for i in seen["issues"]]
    assert (seen["raids"]["x"]["fit"], seen["raids"]["x"]["best"], seen["raids"]["x"]["best_fit"]) == (0, 15, 1)


def test_who_gave_the_seat_back_did_not_sit_out():
    last = {"plan": {"reasons": {"Put Out-R": {"10": planner.CANNOT}, "No Seat-R": {"10": "no seat in your roles"},
                                 "By Hand-R": {"10": "taken out by an officer"},
                                 "No Twenty-R": {"10": planner.CANNOT, "20": "no raid on your nights"}}},
            "answers": {"7-10-0": {"By Hand-R": {"a": "no", "t": 1}, "No Seat-R": {"a": "yes", "t": 1}}}}
    assert planner.who_sat_out(last) == {mkey("No Seat-R"), mkey("No Twenty-R")}   # as addon/tests/hub_org_week.lua
    assert planner.who_sat_out(None) == set()
