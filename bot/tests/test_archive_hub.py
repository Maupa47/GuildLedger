"""The archive's rules for what Amazing Hub saves (shared/schema.md 7, 8): several officers' rows become one, the newest
counts. Synthetic data only."""

import json

import pytest
from guildledger_bot.archive import hubdata, loot
from guildledger_bot.archive.store import ChatArchive
from hub_fixture import FIX, T0, hub_lua, hubdata_lua, org_lua
from officer_pc import parse, parse_file, take, take_hub

G = "100200300"


@pytest.fixture
def guild(archive):
    take(archive, parse_file(str(FIX / "basic.lua")), "Testa Collector")
    return archive


def count(a, table):
    return a.db.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]


def put(a, kind, **row):
    return hubdata.merge(a.db, G, kind, [{"rec": {}, **row}], "t").docs


def rec(a, kind, did):
    r = a.db.execute("SELECT * FROM hub_docs WHERE guild=? AND kind=? AND id=?", (G, kind, did)).fetchone()
    return r and {**dict(r), "rec": json.loads(r["rec"])}


def test_the_same_file_twice_adds_nothing_and_newer_data_replaces(guild):
    def bring(lua):
        return take_hub(guild.db, parse(lua), guild.guild_names(), "Testa Collector")[0]
    first = bring(hubdata_lua())
    assert (first.profs, first.tabs, first.money, first.log_new, first.alts) == (3, 1, 1, 2, 1)
    assert bring(hubdata_lua()).changed == 0
    # an older bank picture changes nothing; a newer skill, a new ledger line and an unlink do
    later = bring(hubdata_lua(bank_t=T0 + 50, skill=160, unlink=True, ledger_extra=True))
    assert (later.tabs, later.money, later.profs, later.log_new, later.alts) == (0, 0, 1, 1, 1)
    assert guild.db.execute("SELECT removed FROM alt_links").fetchone()[0] == 1
    assert count(guild, "hub_profs") == 3 and count(guild, "bank_log") == 3


def test_raid_signups_weeks_and_counts_are_kept_whole_and_the_newest_counts(guild):
    def bring(lua):
        return take_hub(guild.db, parse(lua), guild.guild_names(), "Testa Collector")[0]
    first = bring(org_lua(extra_field=True))
    assert (first.signups, first.plans, first.stats) == (2, 1, 1)
    kept = json.loads(guild.db.execute("SELECT rec FROM raid_signups WHERE member='alia testwood'").fetchone()[0])
    assert kept["r"] == "HD" and kept["d"] == {"20261224": "N"} and kept["zz"] == "a later field"
    assert guild.db.execute("SELECT off FROM raid_signups WHERE member='bram exampleson'").fetchone()[0] == 1
    plan = guild.db.execute("SELECT plan, answers FROM raid_plans WHERE week=1094").fetchone()
    assert '"1094-10-0"' in plan[0] and '"yes"' in plan[1]
    assert bring(org_lua(extra_field=True)).changed == 0
    older = bring(org_lua(at=T0 + 5, answers=False))
    assert (older.signups, older.plans) == (0, 0)          # an older sign-up and fewer answers change nothing
    newer = bring(org_lua(at=T0 + 99, rev=2))
    assert (newer.signups, newer.plans) == (1, 1)
    assert guild.db.execute("SELECT rev FROM raid_plans WHERE week=1094").fetchone()[0] == 2


def test_the_newest_answer_of_each_raider_counts(archive):
    """2027-01-01: a "no" after a "yes" was lost, because the texts' lengths were compared."""
    def bring(rev, **answers):
        row = {"week": 9, "rev": rev, "at": T0 + rev, "by": f"O{rev}", "plan": {"rev": rev},
               "answers": {"9-10-0": {k: {"a": a, "t": t} for k, (a, t) in answers.items()}}}
        return hubdata.merge(archive.db, G, "raidplan", [row], "t").plans

    def held():
        rev, by, answers = archive.db.execute("SELECT rev, by, answers FROM raid_plans").fetchone()
        return rev, by, {k: v["a"] for k, v in json.loads(answers)["9-10-0"].items()}
    assert bring(1, Ann=("yes", 10), Bob=("yes", 10)) == 1
    assert bring(1, Ann=("no", 20), Bob=("yes", 10)) == 1 and held() == (1, "O1", {"Ann": "no", "Bob": "yes"})
    assert bring(1, Ann=("yes", 10), Bob=("yes", 10)) == 0, "another officer's older file"
    assert bring(2, Cid=("yes", 30)) == 1 and held() == (2, "O2", {"Ann": "no", "Bob": "yes", "Cid": "yes"})
    assert bring(1, Bob=("no", 40)) == 1 and held() == (2, "O2", {"Ann": "no", "Bob": "no", "Cid": "yes"})
    assert json.loads(archive.db.execute("SELECT plan FROM raid_plans").fetchone()[0]) == {"rev": 2}


def test_raid_nights_of_two_collectors_become_one():
    key, seat = "Alia Testwood-Forever", {"p": T0, "q": T0}
    base = {"id": "1094-10-0", "w": 1094, "size": 10, "st": T0 + 90000, "en": T0 + 100800, "at": T0}
    one = {**base, "r": {key: {**seat, "h": {str(T0 + 60): "n"}}}}
    two = {**base, "b": T0 + 90000, "e": T0 + 99000, "r": {
        key: {**seat, "h": {str(T0 + 90): "y"}, "y": {"s": "s", "at": T0 + 60}, "c": True, "f": T0 + 90000},
        "Bram Exampleson-Forever": {"c": True, "f": T0 + 90100}}}
    kept = []
    for order in ((one, two), (two, one), (one, two, one)):
        with ChatArchive(":memory:") as a:
            for night in order:
                hubdata.merge(a.db, G, "raidnight", [{"id": night["id"], "week": 1094, "rec": night}], "Testa Collector")
            assert hubdata.merge(a.db, G, "raidnight", [{"id": one["id"], "week": 1094, "rec": one}], None).nights == 0
            kept.append(a.db.execute("SELECT rec FROM raid_nights").fetchone()[0])
    assert kept[0] == kept[1] == kept[2]
    row = json.loads(kept[0])["r"][key]
    assert row["y"]["s"] == "s" and row["c"] and row["h"] == {str(T0 + 60): "n", str(T0 + 90): "y"}


def test_points_loot_wishlists_and_raids_once(guild):
    def bring(lua, at):
        return take_hub(guild.db, parse(lua), guild.guild_names(), "Testa Collector", at)[1]
    first = bring(hub_lua(), T0 + 5000)
    assert (first.points_new, first.loot_new, first.raids_new, first.wishlists, first.standings) == (3, 1, 1, 1, 3)
    assert bring(hub_lua(), T0 + 6000).changed == 0          # a later /reload
    changed = bring(hub_lua(alia_points=75, wish=(19019,)), T0 + 7000)
    assert (changed.standings, changed.wishlists) == (1, 1)


def test_an_older_companion_does_not_say_which_characters_share_points(archive):
    row = {"pool": "", "member": "main man", "name": "Main Man", "class": "", "cur": 70, "earned": 0, "spent": 0, "mode": "dkp"}

    def merge(**more):
        return loot.merge(archive.db, G, "standing", [row | more], None).standings
    assert merge(alts=["Alt One", "Alt Two"], seen=T0) == 1
    assert merge(seen=T0 + 1) == 0                            # it sent no "alts": they stay
    assert merge(alts=[], seen=T0 + 2) == 1                   # separated again


def test_a_standings_table_from_before_gets_the_column(tmp_path):
    import sqlite3
    db = sqlite3.connect(tmp_path / "old.db")
    db.execute("CREATE TABLE standings(guild TEXT, pool TEXT, member TEXT, name TEXT, class TEXT, current REAL, earned REAL,"
               " spent REAL, mode TEXT, seen_at INTEGER, uploaded INTEGER DEFAULT 0, PRIMARY KEY(guild, pool, member))")
    db.execute("INSERT INTO standings VALUES('1','','a','A','',5,0,0,'dkp',1,1)")
    loot.ensure(db)
    loot.ensure(db)
    assert db.execute("SELECT current, alts FROM standings").fetchone()[:] == (5, None)


def test_events_the_higher_revision_every_answer_and_a_deletion_is_final(archive):
    put(archive, "calevent", id="E", rev=2, rec={"title": "New", "rsvps": {"a": {"status": "yes", "ts": 10}}})
    put(archive, "calevent", id="E", rev=1, rec={"title": "Old", "rsvps": {"a": {"status": "no", "ts": 5}, "b": {"status": "no", "ts": 7}}})
    r = rec(archive, "calevent", "E")
    assert r["rec"]["title"] == "New" and r["rev"] == 2 and r["rec"]["rsvps"]["a"]["status"] == "yes" and "b" in r["rec"]["rsvps"]
    put(archive, "calevent", id="E", rev=3, gone=True)
    assert rec(archive, "calevent", "E")["gone"] == 1
    assert put(archive, "calevent", id="E", rev=9, rec={"title": "Back"}) == 0 and rec(archive, "calevent", "E")["gone"] == 1


def test_orders_and_requests_the_newest_state(archive):
    put(archive, "craftorder", id="O", at=10, rec={"st": "accepted"})
    assert put(archive, "craftorder", id="O", at=9, rec={"st": "cancelled"}) == 0
    assert put(archive, "craftorder", id="O", at=10, rec={"st": "open"}) == 0
    assert put(archive, "craftorder", id="O", at=10, rec={"st": "done"}) == 1
    assert put(archive, "craftorder", id="O", at=11, rec={"st": "open"}) == 1      # given back: open again, but later


def test_votes_of_two_collectors_are_put_together_and_closed_stays(archive):
    put(archive, "poll", id="P", rev=1, rec={"question": "Q", "votes": {"a": 1}, "closed": True})
    put(archive, "poll", id="P", rev=1, rec={"question": "Q", "votes": {"b": 2}, "closed": False})
    r = rec(archive, "poll", "P")["rec"]
    assert r["votes"] == {"a": 1, "b": 2} and r["closed"] is True


def test_a_vote_from_an_older_file_does_not_replace_a_newer_one(archive):
    poll = {"question": "Q", "votes": {"a": 2}}
    put(archive, "poll", id="P", rev=1, seen=T0 + 100, rec=poll)
    put(archive, "poll", id="P", rev=1, seen=T0, rec={"question": "Q", "votes": {"a": 1, "b": 1}})
    assert rec(archive, "poll", "P")["rec"]["votes"] == {"a": 2, "b": 1}
    put(archive, "poll", id="P", rev=1, seen=T0 + 200, rec={"question": "Q", "votes": {"a": 1}})
    assert rec(archive, "poll", "P")["rec"]["votes"] == {"a": 1, "b": 1}


def test_the_board_goes_by_its_revision_and_can_be_emptied(archive):
    put(archive, "bulletin", id="board", rev=2, rec={"messages": [{"text": "x"}]})
    assert put(archive, "bulletin", id="board", rev=1, rec={"messages": []}) == 0
    assert put(archive, "bulletin", id="board", rev=3, rec={"messages": []}) == 1 and rec(archive, "bulletin", "board")["rec"]["messages"] == []


def test_a_bad_row_is_skipped_not_fatal(archive):
    res = hubdata.merge(archive.db, G, "poll", [{"id": "x", "rec": "no"}, {"rec": {}}, {"id": "ok", "rec": {}}], "t")
    assert (res.skipped, res.docs) == (2, 1)


def test_the_newer_wishlist_of_a_character_counts(archive):
    assert put(archive, "wish", id="alia", at=T0, rec={"w": [5]}) == 1
    assert put(archive, "wish", id="alia", at=T0, rec={"w": [6]}) == 0 and put(archive, "wish", id="alia", at=T0 - 1, rec={"w": []}) == 0
    assert put(archive, "wish", id="alia", at=T0 + 1, rec={"w": []}) == 1 and rec(archive, "wish", "alia")["rec"] == {"w": []}
