"""The raid week: sign-up, answers, the roster builder, publishing, reminders."""

from __future__ import annotations

from pathlib import Path

from site_helpers import REPO

from amazing_web import jobs, planner, solver
from amazing_web.raidweek import WEEK_ORIGIN, first_day, mkey, parse_start, raids_of, seats_of, week_of, when

FORM = {"r1": "H", "r2": "D", "r3": "", "l": "1", "s20": "1", "s40": "1", "n": "3", "w0": "W", "w1": "C", "w2": "N", "w3": "B",
        "w4": "W", "w5": "N", "w6": "N", "b": "Altchar", "mC": "C", "h1": "19", "h2": "23"}


def test_the_raid_week_starts_on_wednesday_like_in_the_game_and_the_bot():
    from guildledger_bot.community import raidpost
    assert WEEK_ORIGIN == raidpost.WEEK_ORIGIN
    assert week_of(WEEK_ORIGIN) == 0 and week_of(WEEK_ORIGIN + 7 * 86400 - 1) == 0 and week_of(WEEK_ORIGIN + 7 * 86400) == 1
    import zoneinfo
    tz = zoneinfo.ZoneInfo("Europe/Paris")
    assert first_day(week_of(), tz).weekday() == 2
    assert parse_start("20:30") == (20, 30) and parse_start("nonsense") == (20, 0)


def test_a_member_saves_changes_and_withdraws_the_sign_up(site):
    c = site.client("member")
    me = site.member_of("member")
    assert site.post(c, "/raids/signup", FORM).status_code == 303
    su = site.guild.signups[me]
    rec = su["rec"]
    assert su["src"] == "web" and not su["off"]
    assert rec["r"] == "HD" and rec["l"] is True and "e" not in rec and rec["s"] == 2 + 4 and rec["n"] == 3
    assert rec["w"] == "WCNBWNN" and rec["b"] == "Altchar" and rec["m"] == "C" and rec["h"] == "1923" and rec["v"] == 1
    assert "saved" in c.get("/raids/signup").text
    # nonsense is dropped, not stored
    site.post(c, "/raids/signup", {**FORM, "r1": "X", "r2": "", "n": "99", "w0": "<b>", "h1": "77", "b": "x" * 90, "mC": ""})
    rec = site.guild.signups[me]["rec"]
    assert rec["r"] == "D" and rec["n"] == 7 and rec["w"][0] == "N" and "h" not in rec and "b" not in rec and "m" not in rec
    site.post(c, "/raids/signup", {"withdraw": "1"})
    assert site.guild.signups[me]["off"]


def test_an_officer_may_enter_a_sign_up_for_somebody_a_member_may_not(site):
    other = next(m for m in site.guild.members if (m["level"] or 0) >= 60 and m["member"] != site.member_of("member"))
    r = site.post(site.client("member"), "/raids/signup", {**FORM, "for": other["name"]})
    assert r.status_code == 403
    officer = site.client("officer")
    assert site.post(officer, "/raids/signup", {**FORM, "for": other["name"]}).status_code == 303
    su = site.guild.signups[other["member"]]
    assert su["src"] == "web" and su["rec"]["x"] and su["rec"]["r"] == "HD"


def _my_seat(site, who):
    me, week = site.member_of(who), week_of()
    for wk in (week, week + 1):
        plan = site.guild.plan(wk)
        for r in raids_of((plan or {}).get("plan")):
            for s in seats_of(r):
                if mkey(s["k"]) == me:
                    return wk, r, s
    raise AssertionError("the synthetic guild seats this member")


def test_a_seat_is_answered_and_a_no_reaches_the_raid_lead(site):
    week, raid, seat = _my_seat(site, "member")
    c = site.client("member")
    assert site.post(c, "/raids/answer", {"week": week, "raid": raid["id"], "a": "no"}).status_code == 303
    assert site.guild.plan(week)["answers"][raid["id"]][seat["k"]]["a"] == "no"
    site.post(c, "/raids/answer", {"week": week, "raid": raid["id"], "a": "yes"})
    assert site.guild.plan(week)["answers"][raid["id"]][seat["k"]]["a"] == "yes"
    # no seat, no answer
    other = next(r for r in raids_of(site.guild.plan(week)["plan"]) if site.member_of("member") not in {mkey(s["k"]) for s in seats_of(r)})
    site.post(c, "/raids/answer", {"week": week, "raid": other["id"], "a": "yes"})
    assert other["id"] not in {a["raid"] for a in site.db.w("SELECT raid FROM answers WHERE member=?", (site.member_of("member"),))}


def test_the_planner_fills_a_week_from_the_sign_ups(site):
    week = week_of() + 1
    plan = planner.propose(site.guild, week, site.cfg.tz, int(__import__("time").time()), {}, tries=5, by="test")
    plan = planner.clean_plan(plan, week)
    assert plan["week"] == week and plan["raids"]
    for r in plan["raids"]:
        seats = seats_of(r)
        assert 0 < len(seats) <= r["size"] and 1 <= r["night"] <= 7
        assert len({mkey(s["k"]) for s in seats}) == len(seats), "nobody sits twice in one raid"
        assert all(s["r"] in ("T", "H", "D") for s in seats)
    by_night: dict = {}
    for r in plan["raids"]:
        for s in seats_of(r):
            owner = site.guild.owner(mkey(s["k"]))
            assert (r["night"], owner) not in by_night, "one player, one raid a night"
            by_night[(r["night"], owner)] = r["id"]
    signed = {m for m, su in site.guild.signups.items() if not su["off"]}
    assert {site.guild.owner(mkey(s["k"])) for r in plan["raids"] for s in seats_of(r)} <= {site.guild.owner(m) for m in signed}


def test_the_planner_is_the_repos_planner():
    """amazing_web/solver.py is a copy of tools/roster-sim/solver.py: change the tool, then copy it."""
    assert Path(solver.__file__).read_text("utf-8") == (REPO / "tools" / "roster-sim" / "solver.py").read_text("utf-8")


def test_builder_propose_edit_publish(site):
    week = week_of() + 1
    lead = site.client("lead")
    assert site.post_json(site.client("member"), "/raids/builder/propose", {"week": week}).status_code == 403
    r = site.post_json(lead, "/raids/builder/propose", {"week": week, "tries": 4})
    assert r.status_code == 200
    plan = r.json()["plan"]
    assert plan["raids"] and "check" in r.json()
    # members see nothing before it is published
    assert site.guild.plan(week) is None or site.guild.plan(week)["src"] != "web"
    before = site.guild.plan(week)
    # the lead takes one player off and saves
    raid = plan["raids"][0]
    gone = raid["seats"].pop()
    assert site.post_json(lead, "/raids/builder/save", {"week": week, "plan": plan}).status_code == 200
    r = site.post_json(lead, "/raids/builder/publish", {"week": week})
    assert r.json()["ok"] and r.json()["rev"] == (before["rev"] if before else 0) + 1
    now_plan = site.guild.plan(week)
    assert now_plan["src"] == "web"
    seated = {mkey(s["k"]) for s in seats_of(next(x for x in raids_of(now_plan["plan"]) if x["id"] == raid["id"]))}
    assert mkey(gone["k"]) not in seated
    assert not site.db.w1("SELECT 1 FROM plans WHERE week=? AND state='draft'", (week,))
    assert site.db.w1("SELECT action FROM audit ORDER BY id DESC")["action"] == "publish"
    assert site.db.w1("SELECT COUNT(*) n FROM notifications WHERE kind IN ('roster', 'seat') AND url LIKE ?", (f"%week={week}%",))["n"] > 0
    assert site.db.w1("SELECT COUNT(*) n FROM outbox")["n"] == 0
    # publishing twice without a draft is refused
    assert site.post_json(lead, "/raids/builder/publish", {"week": week}).status_code == 400


def test_a_change_by_hand_keeps_the_start_and_who_sat_out(site):
    week, lead = week_of() + 1, site.client("lead")
    plan = site.post_json(lead, "/raids/builder/propose", {"week": week, "tries": 2}).json()["plan"]
    raid = plan["raids"][0]
    raid.update(st=18, xt=3)
    who = mkey(raid["seats"][-1]["k"])
    plan["reasons"] = {who: {str(raid["size"]): "no seat in your roles"}, "somebody": {"10": "no free night left"}}
    a = site.post_json(lead, "/raids/builder/save", {"week": week, "plan": plan}).json()
    got = next(r for r in a["plan"]["raids"] if r["id"] == raid["id"])
    ck = a["check"]["raids"][raid["id"]]
    assert got["st"] == ck["start"] == 18 and got.get("xt", 0) == ck["xt"]
    assert 0 <= ck["fit"] <= ck["best_fit"] <= ck["total"]
    assert a["plan"]["reasons"] == {"somebody": {"10": "no free night left"}}, "who has a seat did not sit out"


def test_a_broken_plan_from_the_browser_is_cleaned(site):
    week = week_of() + 1
    lead = site.client("lead")
    bad = {"week": 1, "raids": [{"id": "<x>", "size": 9999, "night": 12, "seats": [{"k": "A" * 400, "r": "Q"}, "junk", {"r": "T"}]}, "junk"],
           "evil": "<script>"}
    r = site.post_json(lead, "/raids/builder/save", {"week": week, "plan": bad})
    assert r.status_code == 200
    plan = r.json()["plan"]
    assert plan["week"] == week and "evil" not in plan
    for raid in plan["raids"]:
        assert raid["size"] in (10, 20, 40) and 1 <= raid["night"] <= 7
        assert all(len(s["k"]) <= 64 and s["r"] in ("T", "H", "D") for s in raid["seats"])
    assert "<script>" not in site.client("lead").get(f"/raids/builder?week={week}").text.split("<body", 1)[1].replace("<script src", "")


def test_a_seat_without_an_answer_is_reminded_once_a_day_before(site):
    week, raid, seat = _my_seat(site, "member")
    usual = parse_start(site.cfg.raid_start)
    start = when(week, raid["night"], raid.get("st"), usual, site.cfg.tz)
    site.db.x("DELETE FROM answers")
    url = f"/raids?week={week}#r-{raid['id']}"

    def notices(at):                                                            # other raids have their own days
        jobs.remind(site.db, site.cfg, at=at)
        return site.db.w1("SELECT COUNT(*) n FROM notifications WHERE url=?", (url,))["n"]
    assert notices(start - 30 * 3600) == 0                                      # too early
    told = notices(start - 12 * 3600)
    mine = [n for n in site.bell("member", "answer") if n["url"] == url]
    had = site.guild.plan(week)["answers"].get(raid["id"], {}).get(seat["k"])
    assert told > 0 and (len(mine) == 1 or had), "told unless the game already has the answer"
    assert notices(start - 11 * 3600) == told                                   # once
    site.db.x("DELETE FROM notifications WHERE url=? AND user_id=?", (url, site.uid("member")))
    assert notices(start + 60) == told - len(mine)                              # not after the start


def test_who_switched_a_kind_of_notice_off_gets_none(site):
    c = site.client("member")
    site.post(c, "/me", {"act": "notify", "n_roster": "1"})          # everything else off
    site.db.notify(site.uid("member"), "seat", "x")
    site.db.notify(site.uid("member"), "roster", "y")
    assert [n["kind"] for n in site.bell("member") if n["title"] in ("x", "y")] == ["roster"]
