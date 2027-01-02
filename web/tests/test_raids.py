"""The raid week: sign-up, answers, the roster builder, publishing, reminders."""

from __future__ import annotations

import datetime as dt
import json
import sqlite3
from pathlib import Path

import pytest
from site_helpers import REPO

from amazing_web import alts, jobs, planner, solver
from amazing_web.db import now
from amazing_web.raidweek import WEEK_ORIGIN, dates_of, first_day, mkey, parse_start, raids_of, seats_of, state_on, week_of, when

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


def test_sixty_dates_are_kept_as_the_hub_keeps_them(site):
    c, me = site.client("member"), site.member_of("member")
    start = first_day(week_of(), site.cfg.tz) + dt.timedelta(days=7)
    want = {(start + dt.timedelta(days=i)).strftime("%Y%m%d"): "WCBN"[i % 4] for i in range(77) if i % 7 < 6}
    want = dict(list(want.items())[:60])
    site.post(c, "/raids/signup", {**FORM, **{f"d_{k}": v for k, v in want.items()}, "d_20261399": "W"})
    rec = site.guild.signups[me]["rec"]
    assert len(rec["d"]) == 20 and len(rec["d2"]) <= 60 and "d3" not in rec and dates_of(rec) == want    # 0.16.1 takes 20 and text of 60
    nights = {(start + dt.timedelta(days=7 * w + i)).strftime("%Y%m%d"): state_on(rec, week_of() + 1 + w, i + 1, site.cfg.tz)
              for w in range(10) for i in range(7)}
    assert {k: nights[k] for k in want} == want
    page = c.get("/raids/signup").text
    dated = page[page.index('class="dategrid'):]
    assert page.count('name="d_') >= 78 and dated[:dated.index("</section>")].count(" selected") == 60 and 'data-max="60"' in page
    lupa = pytest.importorskip("lupa.lua51")
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute("AmazingHub = { Client = { maxLevel = 60 } }")
    lua.execute((REPO / "addon/AmazingHub/Features/Raids/Org.lua").read_text(encoding="utf-8"))
    org = lua.globals().AmazingHub.Org
    d, d2, d3 = org.SplitDates(lua.table_from(want))
    assert (dict(d), d2, d3) == (rec["d"], rec["d2"], rec.get("d3"))
    site.post(c, "/raids/signup", FORM)
    assert dates_of(site.guild.signups[me]["rec"]) == {} and "d2" not in site.guild.signups[me]["rec"]


def _twin(site, who: str) -> tuple[str, str]:
    """The person's character and a second one of level 60, linked to it by an officer in the game."""
    me = site.member_of(who)
    other = next(m["member"] for m in site.guild.members if (m["level"] or 0) >= 60 and m["member"] != me
                 and site.guild.owner(m["member"]) == m["member"] and m["member"] not in site.guild.uid_by_member
                 and m["member"] not in site.guild.chars_of)
    con = sqlite3.connect(site.cfg.archive_db)
    con.execute("INSERT INTO alt_links(guild,alt,main,author,ts) VALUES(?,?,?,?,?)", (site.guild.key, f"{other}-Realm", f"{me}-Realm", "Officer", now()))
    con.commit()
    con.close()
    assert site.guild.raid_chars(me) == [other]
    return me, other


def test_one_sign_up_for_all_characters_of_a_player(site):
    me, other = _twin(site, "member")
    c = site.client("member")
    assert site.post(c, "/raids/signup", {**FORM, "p": "1", f"r1_{other}": "T", f"p_{other}": "2"}).status_code == 303
    su = site.guild.signups
    assert (su[me]["rec"]["r"], su[me]["rec"]["p"], su[other]["rec"]["r"], su[other]["rec"]["p"]) == ("HD", 1, "T", 2)
    assert su[other]["rec"]["w"] == su[me]["rec"]["w"] == "WCNBWNN" and su[other]["rec"]["l"] is True
    raw = {r["member"]: json.loads(r["rec"]) for r in site.db.w("SELECT member, rec FROM signups")}
    assert raw[me]["a1"] == f"2T {site.guild.name(other)}" and raw[other]["a1"] == f"1HD {site.guild.name(me)}", "each record names the others"
    tz = site.cfg.tz
    both = [x for x in planner.candidates(site.guild, week_of() + 1, tz, now()) if x["player"] == me]
    assert {x["alt"] for x in both} == {"first choice", f"also good, alt of {site.guild.name(me)}"}
    # a form without the characters (an older page) leaves them as they are
    site.post(c, "/raids/signup", {**FORM, "w0": "N"})
    su = site.guild.signups
    assert su[other]["rec"]["w"][0] == "N" and (su[other]["rec"]["r"], su[other]["rec"]["p"]) == ("T", 2)
    # not raiding on one, not on any, and off
    site.post(c, "/raids/signup", {**FORM, "p": "0", f"r1_{other}": "T", f"p_{other}": "1"})
    assert [x["member"] for x in planner.candidates(site.guild, week_of() + 1, tz, now()) if x["player"] == me] == [other]
    assert "Up to date" in c.get("/raids/signup").text
    site.post(c, "/raids/signup", {**FORM, "p": "0", f"p_{other}": "0"})
    assert site.guild.signups[other]["rec"]["p"] == 1, "nobody left to raid with: not saved"
    site.post(c, "/raids/signup", {"withdraw": "1"})
    assert site.guild.signups[me]["off"] and site.guild.signups[other]["off"]


def test_two_characters_of_a_player_on_one_night_are_named(site):
    me, other = _twin(site, "member")
    site.post(site.client("member"), "/raids/signup", {**FORM, "s10": "1", "p": "1", f"r1_{other}": "H", f"p_{other}": "3"})
    g = site.guild
    raid = lambda i, size, night, k: {"id": i, "size": size, "gid": 0, "night": night, "seats": [{"k": k, "r": "H"}], "lead": None}  # noqa: E731
    cands = planner.candidates(g, week_of() + 1, site.cfg.tz, now())
    text = [f"{i['who']} {i['text']}" for i in planner.check({"raids": [raid("a", 10, 1, me), raid("b", 20, 1, other)]}, cands)["issues"]]
    assert f"{g.name(me)} (also as {g.name(other)}) sits in two raids on Wednesday" in text
    seen = planner.check({"raids": [raid("a", 10, 1, me), raid("b", 10, 5, other)]}, cands)
    assert seen["seated"] == 1 and not [i for i in seen["issues"] if "two raids" in i["text"]], "a second seat on another night is fine"


def test_a_records_words_on_other_characters_are_read_like_in_the_hub():
    assert alts.read("2HD Ann Tester") == ("Ann Tester", "HD", 2) and alts.read("0 Ann Tester") == ("Ann Tester", "", 0)
    for bad in ("2 Ann", "4T Ann", "2TT Ann", "2T ", "Ann", "2T A|nn", 5, None):        # as addon/tests/hub_org_alts.lua
        assert alts.read(bad) is None, bad
    rec = {"v": 1, "at": 100, "ok": 100, "r": "HD", "w": "WCNNNNN", "p": 1, "a1": "2T Alto", "a2": "1D Stranger"}
    row = lambda k, r: {"member": k, "name": k.title(), "at": r["at"], "off": bool(r.get("off")), "rec": r, "src": "game"}  # noqa: E731
    own = lambda k: {"alto": "kia"}.get(k, k)  # noqa: E731
    out = alts.merge({"kia": row("kia", rec)}, own, str.title, {"kia", "alto", "stranger"}.__contains__)
    assert set(out) == {"kia", "alto"} and out["alto"]["rec"]["p"] == 2 and out["alto"]["rec"]["w"] == "WCNNNNN", "nobody signs up a stranger's character"
    old = {"v": 1, "at": 110, "ok": 110, "r": "TD", "w": "NNWNNNN"}
    out = alts.merge({"kia": row("kia", rec), "alto": row("alto", old)}, own, str.title, {"kia", "alto"}.__contains__)
    assert out["kia"]["rec"]["w"] == "NNWNNNN" and out["kia"]["rec"]["r"] == "HD" and out["alto"]["rec"]["p"] == 2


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


def test_one_count_for_the_week_like_the_hub_and_the_bot():
    """Admin, 2026-12-28: the first raid of the week is raid 1, whatever its size; the same rule in all three places."""
    from amazing_web.raidweek import numbers, title
    raids = [{"id": "10-0", "size": 10, "gid": 0, "night": 5}, {"id": "10-1", "size": 10, "gid": 1, "night": 1, "st": 21},
             {"id": "20-0", "size": 20, "gid": 0, "night": 1, "st": 21}, {"id": "10-2", "size": 10, "gid": 2, "night": 1, "st": 1},
             {"id": "10-1-2", "size": 10, "gid": 1, "night": 3, "second": True, "of": "10-1"}]
    nos = numbers(raids, (20, 0))
    assert nos == {"20-0": 1, "10-1": 2, "10-2": 3, "10-0": 4, "10-1-2": 2}
    assert title(raids[4], nos).endswith("raid 2, second night")


def test_officers_get_the_week_as_a_picture_for_discord(site):
    """Admin, 2026-12-28: "another page for officers that is nice to look at to take a picutre from and post in on discord"."""
    for who in ("member", "lead"):
        assert site.client(who).get("/raids/picture").status_code == 403
        assert "/raids/picture" not in site.client(who).get("/raids").text
    c = site.client("officer")
    week = week_of()
    assert f"/raids/picture?week={week}" in c.get("/raids").text
    text = c.get("/raids/picture").text
    data = json.loads(text.split('id="picture-data">')[1].split("</script>")[0])
    plan = site.guild.plan(week)["plan"]
    assert len(data["raids"]) == len(raids_of(plan)) and [r["no"] for r in data["raids"] if not r["second"]][0] == 1
    names = {s["name"].lower() for r in data["raids"] for x in r["roles"] for s in x["names"]}
    assert names == {mkey(s["k"]) for r in raids_of(plan) for s in seats_of(r)}
    assert data["file"].endswith(".png") and "Save picture" in text
    assert "Nothing published" in c.get(f"/raids/picture?week={week + 2}").text
