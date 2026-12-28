"""Published raids in Discord (community/raidpost.py, raidpost_ui.py): synthetic plans and fake channels."""

import asyncio
import datetime as dt
import json
from pathlib import Path
from types import SimpleNamespace

import pytest

dpy = pytest.importorskip("discord")

from guildledger_bot.community import raidpost, raidpost_ui  # noqa: E402
from guildledger_bot.community.raidpost import Board, parse_start, when  # noqa: E402
from guildledger_bot.store import Archive  # noqa: E402
from test_community_ui import FakeBot, FakeThread  # noqa: E402

HUB = Path(__file__).resolve().parents[2] / "addon" / "AmazingHub"
WEEK = (1797000000 - raidpost.WEEK_ORIGIN) // 604800          # December 2026, winter time
NOW = raidpost.WEEK_ORIGIN + WEEK * 604800 + 3600             # the reset day, early
USUAL, TZ = (20, 0), dt.timezone(dt.timedelta(hours=1))


def raid(size, night, seats, gid=0, **kw):
    return {"id": f"{WEEK}-{size}-{gid}", "size": size, "gid": gid, "night": night, "lead": "Lea Der-Forever",
            "seats": [{"k": f"{n}-Forever", "r": r} for n, r in seats], **kw}


def publish(a, raids, rev=1, answers=None, week=WEEK):
    with a.db:
        a.db.execute("INSERT OR REPLACE INTO raid_plans(guild, week, rev, at, by, plan, answers, uploaded)"
                     " VALUES('g', ?, ?, ?, 'Offi Cer-Forever', ?, ?, 0)",
                     (week, rev, NOW + rev, json.dumps({"week": week, "raids": raids}), json.dumps(answers or {})))


@pytest.fixture
def board(tmp_path):
    a = Archive(tmp_path / "bot.db")
    b = Board(a, TZ, now=lambda: NOW)
    b.archive = a
    return b


def test_dates_are_the_hubs_own():
    lj = pytest.importorskip("lupa.luajit21")
    L = lj.LuaRuntime(unpack_returned_tuples=True)
    L.execute(f"""
        function GetServerTime() return {NOW} end
        AmazingHub = {{ db = {{ profile = {{}}, members = {{}} }}, UI = {{ GetFeature = function() end }},
          Compat = {{ RealmOffset = function() return 3600 end, After = function() end }},
          SyncService = {{ OFFICER_DOMAINS = {{}}, MEMBER_ACTIONS = {{}}, On = function() end, Publish = function() end }} }}
        function AmazingHub.Compat.EpochOfRealm(t)   -- the realm's clock, winter time
          local y, m = t.year, t.month
          if m <= 2 then y, m = y - 1, m + 12 end
          local days = 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400)
            + math.floor((153 * (m - 3) + 2) / 5) + t.day - 719469
          return days * 86400 + t.hour * 3600 + t.minute * 60 - 3600
        end
        function AmazingHub:IsOfficer() return true end
    """)
    for f in ("Org", "OrgPool", "OrgPlan"):
        L.execute(f"dofile([[{(HUB / 'Features/Raids' / (f + '.lua')).as_posix()}]])")
    lua_when = L.eval("function(w, n, h, m, st) return AmazingHub.OrgPlan.When(w, n, { slotHour = h, slotMinute = m }, { st = st }) end")
    origin, start, raids = L.eval("AmazingHub.Org.WEEK_ORIGIN, AmazingHub.Org.DAY_START, AmazingHub.Org.RAIDS")
    assert origin == raidpost.WEEK_ORIGIN and start == raidpost.DAY_START
    assert {r.size: r.name for r in raids.values()} == raidpost.RAIDS
    for week in (WEEK, WEEK + 1, WEEK + 3):
        for night in (1, 3, 7):
            for usual in ((20, 0), (19, 30), (9, 0), (2, 0)):
                for st in (None, 0, 5, 9, 10, 23):
                    assert when(week, night, st, usual, TZ) == lua_when(week, night, *usual, st), (week, night, usual, st)


def test_start_time_text():
    assert parse_start("20:00") == (20, 0) and parse_start(" 9.30 ") == (9, 30) and parse_start("21") == (21, 0)
    assert parse_start("25:00") is None and parse_start("20:75") is None and parse_start("eight") is None
    assert parse_start(None) is None


def test_the_weeks_message(board):
    a = board.archive
    publish(a, [raid(20, 3, [("Ann Brook", "T"), ("Bob Dale", "H"), ("Cid Elm", "D"), ("No Show", "D")]),
                raid(10, 1, [("Dot_Fay", "D")], st=0)],
            answers={f"{WEEK}-20-0": {"No Show-Forever": {"a": "no"}, "Ann Brook-Forever": {"a": "yes"}}})
    [(row, w, news)] = board.plan(5, USUAL, True)
    text = "\n".join(w.messages)
    assert w.action == "create" and news == []
    assert text.index("Barrow Deeps (10), raid 1") < text.index("Hyjal Summit (20), raid 2")     # by date
    assert f"<t:{when(WEEK, 1, 0, USUAL, TZ)}:F>" in text and f"<t:{when(WEEK, 3, None, USUAL, TZ)}:F>" in text
    assert "Lead: Lea Der" in text and "Tanks (1): Ann Brook" in text and "17 seats open" in text
    assert "No Show" not in text and "-Forever" not in text and "Dot\\_Fay" in text
    board.done(5, row, w, [11])
    assert board.plan(5, USUAL, True) == []                     # once
    assert len(board.plan(6, USUAL)) == 1                 # another channel starts fresh


def test_published_again_says_what_changed(board):
    a = board.archive
    old = [raid(20, 3, [("Ann", "T"), ("Bob", "H"), ("Cid", "D")]), raid(10, 5, [("Dot", "D"), ("Eve", "T")]),
           raid(40, 6, [("Fay", "D")])]
    publish(a, old)
    [(row, w, _)] = board.plan(5, USUAL, True)
    board.done(5, row, w, [11])
    publish(a, old, answers={f"{WEEK}-20-0": {"Bob-Forever": {"a": "no"}}})
    [(row, w, news)] = board.plan(5, USUAL, True)
    assert w.action == "edit" and w.message_ids == [11] and news == []      # an answer: the message only
    board.done(5, row, w, [11])
    publish(a, [raid(20, 3, [("Ann", "T"), ("Dot", "D")], st=22), raid(10, 5, [("Eve", "T"), ("Bob", "H"), ("Gil", "D")]),
                raid(10, 6, [("Hal", "D")], gid=1)], rev=2)
    [(row, w, news)] = board.plan(5, USUAL, True)
    text = "\n".join(news)
    assert "New raid: Barrow Deeps (10), raid 3" in text and "Cancelled: Onyxia's Lair (40), raid 3" in text
    assert f"Hyjal Summit (20), raid 1: now <t:{when(WEEK, 3, 22, USUAL, TZ)}:f>" in text
    assert "Dot: Hyjal Summit (20), raid 1" in text and "instead of Barrow Deeps (10), raid 2" in text
    assert "Bob: Barrow Deeps (10), raid 2" in text and "Gil: added to" in text and "Cid: no longer in Hyjal" in text
    assert "Ann" not in text and "Eve" not in text and "Hal" not in text and "Fay" not in text
    board.done(5, row, w, [11])
    publish(a, [], rev=3)                                                    # the week is taken back
    [(_, w, _)] = board.plan(5, USUAL, True)
    assert "No raids this week." in "\n".join(w.messages)


def test_without_names_unless_switched_on(board):
    """In the hub a published raid's roster shows only to those seated in it (admin, 2026-12-09)."""
    a = board.archive
    publish(a, [raid(20, 3, [("Ann", "T"), ("Bob", "H")])])
    [(row, w, _)] = board.plan(5, USUAL)
    text = "\n".join(w.messages)
    assert "Ann" not in text and "Bob" not in text and "2 seated, 18 seats open" in text and "Lead: Lea Der" in text
    board.done(5, row, w, [11])
    publish(a, [raid(20, 3, [("Cid", "T"), ("Bob", "H")])], rev=2)
    [(row, w, news)] = board.plan(5, USUAL)
    assert news == []                                                        # only seats changed: no message
    board.done(5, row, w, [11])
    publish(a, [raid(20, 4, [("Cid", "T"), ("Bob", "H")])], rev=3)
    [(_, _, news)] = board.plan(5, USUAL)
    assert "now <t:" in news[0] and "Cid" not in news[0]


def test_old_weeks_and_empty_ones_are_not_posted_and_begun_raids_are_no_news(board):
    a = board.archive
    publish(a, [raid(10, 1, [("Ann", "T")])], week=WEEK - 1)
    publish(a, [], week=WEEK + 1)
    assert board.plan(5, USUAL, True) == []
    publish(a, [raid(10, 1, [("Ann", "T")])])
    [(row, w, _)] = board.plan(5, USUAL, True)
    board.done(5, row, w, [11])
    board.now = lambda: when(WEEK, 1, None, USUAL, TZ) + 60                  # the raid runs
    publish(a, [raid(10, 1, [("Bob", "T")])], rev=2)
    [(_, w, news)] = board.plan(5, USUAL, True)
    assert w.action == "edit" and news == []


def test_a_full_week_fits_discords_limit(board):
    names = [f"Longname{i:03d} Surnameson" for i in range(200)]
    publish(board.archive, [raid(40, n, [(x, "D") for x in names[:40]], gid=n) for n in range(1, 8)])
    [(_, w, _)] = board.plan(5, USUAL, True)
    assert len(w.messages) > 1 and all(len(m) <= 2000 for m in w.messages)


def test_round_writes_to_the_chosen_channel_only(tmp_path):
    a = Archive(tmp_path / "bot.db")
    bot = FakeBot(a)
    bot._raids = Board(a, TZ, now=lambda: NOW)
    publish(a, [raid(10, 1, [("Ann", "T"), ("Bob", "H")])])
    assert asyncio.run(raidpost_ui.raids_round(bot)) == 0                    # off until a channel is chosen
    ch = FakeThread(7, "raids", [])
    bot.channels[7] = ch
    bot._settings.set("raids.channel", 7)
    bot._settings.set("raids.names", True)
    assert asyncio.run(raidpost_ui.raids_round(bot)) == 1 and len(ch.sent) == 1
    assert asyncio.run(raidpost_ui.raids_round(bot)) == 0
    publish(a, [raid(10, 1, [("Ann", "T")])], rev=2)
    assert asyncio.run(raidpost_ui.raids_round(bot)) == 2                    # edited, and the news
    assert ch.edits[0]["message"] == 701 and "Bob: no longer in" in ch.sent[1]


def test_setup_raids_saves_and_warns(tmp_path, monkeypatch):
    from guildledger_bot.community import setup
    bot, tree, said = FakeBot(Archive(tmp_path / "bot.db")), {}, []
    bot.tree = SimpleNamespace(add_command=lambda g: tree.setdefault(g.name, g))

    async def reply(inter, text, **kw):
        said.append(text)
    monkeypatch.setattr(setup, "reply", reply)
    setup.register_setup(bot)
    cmd = tree["setup"].get_command("raids").callback
    may = SimpleNamespace(view_channel=True, send_messages=False, read_message_history=True)
    ch = SimpleNamespace(id=7, mention="<#7>", permissions_for=lambda me: may)
    inter = SimpleNamespace(guild=SimpleNamespace(me=object()))
    asyncio.run(cmd(inter, channel=ch, usual_start="soon"))
    assert "needs a time" in said[-1] and not bot._settings.get("raids.channel")
    asyncio.run(cmd(inter, channel=ch, usual_start="19.30"))
    assert bot._settings.get("raids.channel") == 7 and bot._settings.get("raids.start") == "19:30"
    assert "cannot write there" in said[-1] and "start at 19:30" in said[-1]
    may.send_messages = True
    asyncio.run(cmd(inter, channel=ch))
    assert "Without names" in said[-1] and bot._settings.get("raids.names") is False
    asyncio.run(cmd(inter, channel=ch, rosters=True))
    assert "everyone who sees the channel" in said[-1] and bot._settings.get("raids.names") is True
    assert "Warning" not in said[-1] and bot._settings.get("raids.start") == "20:00"
    asyncio.run(cmd(inter))
    assert "off" in said[-1] and not bot._settings.get("raids.channel")


def test_a_plan_as_the_addon_saves_it_reaches_the_post(tmp_path):
    """The whole way: the saved file, the collector's spool, the upload rows, the bot's archive, the message."""
    import sys
    sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "companion" / "tests"))
    from hub_fixture import FIX
    from test_hubdata import org_lua

    from guildledger import hubdata
    from guildledger.svparse import parse, parse_file
    lua = org_lua().replace('["night"] = 1,', '["night"] = 2, ["st"] = 1, ["lead"] = "Offi Cer-Forever",')
    spool = Archive(tmp_path / "spool.db")
    spool.import_sv(parse_file(str(FIX / "basic.lua")), "Testa Collector")
    hubdata.import_hub(spool.db, parse(lua), spool.guild_names(), "Testa Collector")
    g = next(iter(spool.guild_names()))
    rows = [json.loads(json.dumps(r)) for k, r in hubdata.pending(spool.db, g) if k == "raidplan"]
    a = Archive(tmp_path / "bot.db")
    hubdata.merge(a.db, g, "raidplan", rows, "Testa Collector")
    b = Board(a, TZ, now=lambda: raidpost.WEEK_ORIGIN + 1094 * 604800)
    [(row, w, _)] = b.plan(5, USUAL, True)
    text = "\n".join(w.messages)
    assert "Barrow Deeps (10), raid 1" in text and f"<t:{when(1094, 2, 1, USUAL, TZ)}:F>" in text
    assert "Lead: Offi Cer" in text and "Healers (1): Alia Testwood" in text and "1 seated, 9 seats open" in text


def test_one_count_for_the_week_like_the_hub_and_the_website():
    """Admin, 2026-12-28: the first raid of the week is raid 1, whatever its size; the same rule in all three places."""
    from guildledger_bot.community.raidpost import numbers
    raids = [{"id": "10-0", "size": 10, "gid": 0, "night": 5}, {"id": "10-1", "size": 10, "gid": 1, "night": 1, "st": 21},
             {"id": "20-0", "size": 20, "gid": 0, "night": 1, "st": 21}, {"id": "10-2", "size": 10, "gid": 2, "night": 1, "st": 1},
             {"id": "10-1-2", "size": 10, "gid": 1, "night": 3, "second": True, "of": "10-1"}]
    assert numbers(raids, USUAL) == {"20-0": 1, "10-1": 2, "10-2": 3, "10-0": 4, "10-1-2": 2}
    assert numbers(raids[-1:], USUAL) == {"10-1-2": 1}
