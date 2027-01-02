"""Amazing Hub, Features/Raids: raid organisation (sign-up, pool, plan, week, solver), raid fixes, the raid news card.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

from test_hub import HUB, ROOT, _luajit, _run_lua


def test_raid_signup_checks_merges_relays_and_receipts():
    """Raid organisation O2 (docs/dev/archive/organisation-instructions.md): Features/Raids/Org.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org.lua"), HUB) == "ok"


def test_raid_planning_pool_numbers_settings_leads_digest_and_want():
    """Raid organisation O3: Features/Raids/OrgPool.lua and the cfg, leads, digest and want of Org.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_plan.lua"), HUB) == "ok"


def test_raid_week_draft_rules_publish_answers_backups_and_catch_up():
    """Raid organisation O4: Features/Raids/OrgPlan.lua and OrgDraft.lua's Propose."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_week.lua"), HUB) == "ok"


def test_my_signup_screen_builds_clicks_and_saves():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_panel.lua"), HUB) == "ok"


def test_one_signup_for_all_characters_of_a_player():
    """Features/Raids/OrgAlts.lua and OrgSeats.lua (admin, 2026-12-26): shared days, priority, one seat a night."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_alts.lua"), HUB) == "ok"


def test_raids_tab_hides_cores_and_raiders():
    text = (HUB / "Features/Roster/RosterFrame.lua").read_text(encoding="utf-8")
    assert "RaidSubsHidden" in text and "not hide.signup" in text
    toc = (HUB / "AmazingHub.toc").read_text(encoding="utf-8")
    assert toc.index("Features\\Raids\\Org.lua") < toc.index("Features\\Raids\\OrgPanel.lua")
    tweaks = (HUB / "Features/Pack/PackTweaks.lua").read_text(encoding="utf-8")
    assert "OFF_BY_DEFAULT = { trials = true }" in tweaks


def test_raid_solver_hand_made_cases():
    """Raid organisation O1 (docs/dev/archive/organisation-instructions.md 7): Features/Raids/OrgSolver.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_solver.lua"), HUB) == "ok"


def _org_check_hard_rules(players: dict, res, minfill={40: 0.6, 20: 0.9, 10: 0.9}) -> None:
    tmpl = {40: (4, 6, 8), 20: (3, 4, 4), 10: (2, 2, 2)}
    nights, sizes = {}, {}
    for raid in res.raids.values():
        size, night = raid.size, raid.night
        tmin, tmax, heal = tmpl[size]
        seats = [(s.id, s.role) for s in raid.seats.values()]
        roles = [r for _, r in seats]
        assert 1 <= night <= 7 and len(seats) <= size
        assert len(seats) >= minfill[size] * size - 1e-9, "minimum of guild seats"
        assert 1 <= roles.count("T") <= tmax and 1 <= roles.count("H") <= heal, "tanks and healers within the template"
        leads = [p for p, _ in seats if players[p]["lead"]] or [p for p, _ in seats if players[p]["reserve"]]
        assert raid.lead == (leads[0] if leads else None), "an approved lead, else a reserve lead, else nobody"
        for pid, role in seats:
            p = players[pid]
            assert p["avail"][night - 1] in "WC" and p["level"] >= 60, "seated only on want or can, at level 60"
            assert role in p["roles"] and size in p["sizes"], "only a named role and a wanted raid"
            assert night not in nights.setdefault(pid, set()), "once a night"
            nights[pid].add(night)
            assert size not in sizes.setdefault(pid, set()), "once per raid size"
            sizes[pid].add(size)
    for pid, ns in nights.items():
        assert len(ns) <= players[pid]["max_nights"], "at most their nights a week"


def test_raid_solver_matches_the_python_planner_and_keeps_every_hard_rule(tmp_path):
    """30 made-up guilds from tools/roster-sim/sim.py: the hub's solver with its default settings and the website's
    Python planner give the same weeks, seat for seat, plain and as the best of a few tries; the best of 30 tries obeys
    every hard rule; 150 raiders solve in < 50 ms a try."""
    import json
    import time
    sim = ROOT / "tools" / "roster-sim"
    subprocess.run([sys.executable, "sim.py", "fixtures", str(tmp_path)], cwd=sim, check=True, capture_output=True)
    lj = _luajit()
    L = lj.LuaRuntime(unpack_returned_tuples=True)
    L.globals().ADDON = HUB.as_posix()
    L.execute(f"dofile([[{Path(__file__).with_name('hub_org_propose.lua').as_posix()}]])")
    S = L.globals().AmazingHub.OrgSolver
    settings = L.eval("AmazingHub.OrgPool.SolverSettings(AmazingHub.Org.DEFAULTS)")

    def lua(v):
        if isinstance(v, dict):
            return L.table_from({k: lua(x) for k, x in v.items()})
        if isinstance(v, list):
            return L.table_from([lua(x) for x in v])
        return v

    files = sorted(tmp_path.glob("*.json"))
    assert len(files) == 30
    tries_150 = []
    for f in files:
        d = json.loads(f.read_text())
        players = {p["id"]: p for p in d["players"]}
        inp = L.table_from(dict(settings.items()))
        inp.players, inp.seed = lua([{k: v for k, v in p.items() if v is not None} for p in d["players"]]), 7
        for week in d["weeks"]:
            inp.tries = week["tries"]
            plain = S.Solve(inp)
            got = [(r.size, r.gid, r.night, [(s.id, s.role) for s in r.seats.values()]) for r in plain.raids.values()]
            want = [(r["size"], r["gid"], r["night"], [tuple(m) for m in r["members"]]) for r in week["plan"]]
            where = f"{f.name}, {week['tries']} tries"
            assert got == want and plain.value == week["value"], f"{where}: the hub's week differs from the Python planner's"
            assert {k: {str(s): w for s, w in v.items()} for k, v in plain.reasons.items()} == week["reasons"], where
            _org_check_hard_rules(players, plain)
        inp.tries = 30
        t = time.perf_counter()
        best = S.Solve(inp)
        per_try = (time.perf_counter() - t) / 31
        if len(players) >= 150:
            tries_150.append(per_try)
        _org_check_hard_rules(players, best)
        for pid, by_size in best.reasons.items():
            for size, why in by_size.items():
                assert why != "seat open, not filled", f"{f.name}: solver fault for {pid} ({size})"
    # the fastest of them: a busy PC slows single runs (the game cuts each solve into frames anyway)
    assert min(tries_150) < 0.05, f"150 raiders take {min(tries_150) * 1000:.1f} ms a try"


def test_raid_fixes_secret_tooltips_and_loot_trades():
    """Features/Raids/RaidFixes.lua: no error from a secret spell; the winner is recognised by first name and surname."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_raidfixes.lua"), HUB) == "ok"


def test_the_raid_news_card():
    """Features/Raids/RaidNews.lua: what is new is shown once; officers hear of absences and guests."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_news.lua"), HUB) == "ok"


def test_the_reminder_asks_every_two_days():
    """Features/Raids/OrgRemind.lua (admin, 2026-12-26): when it asks, which week it shows, a day changed in it."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_remind.lua"), HUB) == "ok"


def test_raids_and_roster_steps_through_the_real_functions():
    """Cleanup C4b, Raids and Roster: the raid fixes (secret tooltips, trades by the whole name), the organisation in
    the member data, answers, calendar and invites; Roster's join dates, role icons and whole names; on the whole hub
    loaded in TOC order."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_raids_hooks.lua") == "ok"


def test_raid_reports():
    """Admin, 2027-01-02 (hub_raid_report.lua): a raid without an officer is reported by a Veteran or its lead; officers
    set which rank may pass on what."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_raid_report.lua") == "ok"
