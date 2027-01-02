"""Members' companions (collection/members.py): believed about their own characters only, whatever the file holds."""

import json
import sqlite3

import companion
import pytest
from guildledger_bot.collection import members
from guildledger_bot.community.link import Links
from guildledger_bot.store import Archive

G, NOW = "9", 1_800_000_000
ME, OTHER, ALT = 77, 88, 99
SIGNUP = {"v": 1, "at": NOW - 50, "ok": NOW - 50, "r": "HD", "s": 1, "n": 2, "w": "WCNBWNN", "d": {"20270120": "N"}}


@pytest.fixture
def a(tmp_path):
    a = Archive(tmp_path / "archive.db")
    Links(a)
    with a.db:
        a.import_roster(G, NOW - 999, [{"g": f"P-{n}", "n": name, "r": 5} for n, name in enumerate(("Mem Ber", "Vic Tim", "Oth Er"))])
        a.db.executemany("INSERT INTO links(guild, guid, name, discord_user_id, linked_at) VALUES(?,?,?,?,1)",
                         [(G, "P-0", "Mem Ber", ME), (G, "P-2", "Oth Er", OTHER)])
    yield a
    a.close()


def rows(a, sql, *args):
    return [tuple(r) for r in a.db.execute(sql, args)]


def send(a, *what, user=ME, guild=G, now=NOW):
    return members.take(a.db, user, companion.pack([(guild, k, r) for k, r in what], None, "x")[1], now)


def officer(a, *what, mid=[1]):
    mid[0] += 1
    assert a.process_upload(mid[0], "Offi Cer", *companion.pack([(G, k, r) for k, r in what], "Guild", "Offi Cer")).status == "ok"


def signup(name, **changes):
    rec = {**SIGNUP, **changes}
    return "signup", {"member": name.lower(), "name": name, "at": rec["at"], "off": bool(rec.get("off")), "rec": rec}


def chat(rid="1", m="hello", a="Vic Tim", **more):
    return "chat", {"id": rid, "t": NOW - 60, "s": "g", "a": a, "g": "P-1", "m": m, "src": "live", **more}


def test_own_data_counts_at_once_and_only_own_data(a):
    prof = {"prof": 197, "skill": 150, "max": 225, "spec": None, "recipes": [2387, "x", -4], "extra": [], "src": "addon", "seen": NOW - 9}
    wish = {"at": NOW - 9, "rec": {"w": [19019, -18832, "no"], "r": [19019, NOW - 9, 5, NOW]}}
    said = send(a, signup("Mem Ber"), signup("Vic Tim"), ("prof", {**prof, "member": "mem ber", "name": "<b>Fake"}),
                ("prof", {**prof, "member": "vic tim"}), ("wish", {**wish, "id": "mem ber"}), ("wish", {**wish, "id": "vic tim"}))
    assert said == "own 3, unconfirmed 0, dropped 3"
    assert rows(a, "SELECT member, name FROM raid_signups") == [("mem ber", "Mem Ber")]
    assert rows(a, "SELECT member, name, recipes FROM hub_profs") == [("mem ber", "Mem Ber", "[2387]")]
    assert [(i, json.loads(r)) for i, r in rows(a, "SELECT id, rec FROM hub_docs")] == [
        ("mem ber", {"w": [19019, 18832], "r": [19019, NOW - 9]})]


def test_a_tampered_file_changes_nothing_that_belongs_to_officers(a):
    points = {"id": "p", "pool": "", "t": NOW, "member": "mem ber", "name": "Mem Ber", "delta": 90, "kind": "adjust", "reason": "", "by": "x"}
    before = {t: rows(a, f"SELECT * FROM {t}") for (t,) in rows(a, "SELECT name FROM sqlite_master WHERE type='table'")}
    send(a, ("points", points), ("standing", {"pool": "", "member": "mem ber", "name": "Mem Ber", "cur": 90, "seen": NOW}),
         ("loot", {"id": "l", "t": NOW, "member": "mem ber", "name": "Mem Ber", "item": 1}),
         ("roster", {"at": NOW, "members": [{"g": "P-0", "n": "Mem Ber", "r": 0}]}),
         ("event", {"id": "e", "t": NOW, "k": "kick", "n": "Vic Tim", "src": "sys"}),
         ("link", {"id": "k", "t": NOW, "k": "key", "code": "made up", "tag": "t", "n": "Vic Tim"}),
         ("altlink", {"alt": "Vic Tim-R", "main": "Mem Ber-R", "t": NOW}),
         ("raidplan", {"week": 1, "rev": 99, "at": NOW, "plan": {}, "answers": {}}), ("raidnight", {"id": "n", "week": 1, "rec": {"st": 1}}),
         ("poll", {"id": "p", "gone": True, "rec": {}}), ("wish", {"id": "mem ber", "at": NOW, "gone": True}),
         ("bankreq", {"id": "b", "at": NOW, "rec": {"who": "x", "item": 1}}),
         chat(s="o"), chat(m=" !LINK ABC123"), chat(m=None), signup("Mem Ber", x="Offi Cer"))
    assert before == {t: rows(a, f"SELECT * FROM {t}") for t in before}


@pytest.mark.parametrize("odd", [{"at": NOW + 9999}, {"at": "soon"}, {"r": "TT"}, {"w": "W"}, {"s": 99}, {"n": True}, {"v": []}])
def test_an_odd_sign_up_is_not_taken(a, odd):
    send(a, signup("Mem Ber", **odd))
    assert rows(a, "SELECT 1 FROM raid_signups") == []


def test_odd_extras_of_a_sign_up_are_dropped(a):
    send(a, signup("Mem Ber", b="<ok>", b2="a|b", d={"x": "N", "20270120": "Z", "20270121": "C"}, h="2525", zz=[1], p=7, a1="2T Alto"))
    assert json.loads(rows(a, "SELECT rec FROM raid_signups")[0][0]) == {
        **{k: SIGNUP[k] for k in ("v", "at", "ok", "r", "s", "n", "w")}, "b": "<ok>", "d": {"20270121": "C"}, "a1": "2T Alto"}


def test_the_dates_after_the_first_twenty_come_along(a):
    send(a, signup("Mem Ber", d2="20270210W--N", d3="2027021|W"))
    rec = json.loads(rows(a, "SELECT rec FROM raid_signups")[0][0])
    assert rec["d2"] == "20270210W--N" and "d3" not in rec


def test_the_newer_one_wins_and_an_officers_older_copy_deletes_nothing(a):
    officer(a, signup("Mem Ber", at=NOW - 500))
    send(a, signup("Mem Ber"))
    assert rows(a, "SELECT member, at FROM from_members") == [("mem ber", NOW - 50)]
    officer(a, signup("Mem Ber", at=NOW - 400))                 # saved before the member changed it
    assert rows(a, "SELECT at FROM raid_signups") == [(NOW - 50,)] and len(rows(a, "SELECT * FROM from_members")) == 1
    officer(a, signup("Mem Ber"))                               # now the officer's game has it
    assert rows(a, "SELECT * FROM from_members") == []


def test_chat_waits_for_an_officer_and_then_fills_the_missing_text(a):
    send(a, chat("1"), chat("2", "second"), chat("3", "I quit", a="Offi Cer", g="P-9"))
    assert rows(a, "SELECT * FROM chat") == [] and len(rows(a, "SELECT * FROM unconfirmed")) == 3
    seen = {"src": "meta", "m": None}
    officer(a, chat("1", **seen), chat("2", "what was really said"), chat("3", **seen))
    assert rows(a, "SELECT id, text, relayed_by, author FROM chat ORDER BY id") == [
        ("1", "hello", "Mem Ber", "Vic Tim"), ("2", "what was really said", None, "Vic Tim"), ("3", None, None, "Vic Tim")]
    assert rows(a, "SELECT * FROM unconfirmed") == []


def test_an_officers_own_text_replaces_a_passed_on_one(a):
    officer(a, chat("1", src="meta", m=None))
    send(a, chat("1", "false"))
    assert rows(a, "SELECT text, relayed_by, posted FROM chat") == [("false", "Mem Ber", 0)]
    officer(a, chat("1", "true"))
    assert rows(a, "SELECT text, relayed_by, posted FROM chat") == [("true", None, 0)]


def test_two_members_who_disagree_fill_nothing(a):
    send(a, chat("1", "one"))
    send(a, chat("1", "two"), user=OTHER)
    officer(a, chat("1", src="meta", m=None))
    assert rows(a, "SELECT text FROM chat") == [(None,)] and len(rows(a, "SELECT * FROM unconfirmed")) == 2


def test_bank_and_drops_stay_apart_until_an_officer_has_them(a):
    tab = {"tab": 1, "name": "One", "t": NOW - 100, "slots": [[1, 2589, 20], ["x", 1, 1]]}
    line = {"id": "0123456789abcdef", "k": 1, "t": NOW - 200, "ty": "w", "n": "Vic Tim", "item": 2589, "c": 5}
    drop = {"id": "never trusted", "t": NOW - 300, "inst": 409, "enc": 672, "npc": 0, "item": 19019, "iname": "Core", "ename": "Rag"}
    what = ("bank_tab", tab), ("bank_money", {"t": NOW - 100, "copper": 5}), ("bank_log", line), ("drop", drop)
    send(a, *what)
    assert [rows(a, f"SELECT * FROM {t}") for t in ("bank_tabs", "bank_money", "bank_log", "drops")] == [[], [], [], []]
    assert json.loads(rows(a, "SELECT rec FROM unconfirmed WHERE kind='bank_tab'")[0][0])["slots"] == [[1, 2589, 20]]
    officer(a, ("bank_tab", {**tab, "t": NOW - 500, "slots": []}), ("drop", {**drop, "t": NOW - 200}))
    assert sorted(rows(a, "SELECT kind FROM unconfirmed")) == [("bank_log",), ("bank_money",), ("bank_tab",)], "the officer's bank is older"
    officer(a, *[(k, {**r, "t": r["t"] + (0 if k == "bank_log" else 1)}) for k, r in what if k != "drop"])
    assert rows(a, "SELECT kind FROM unconfirmed") == []


def test_what_nobody_confirms_goes_and_nobody_can_fill_the_disk(a, monkeypatch):
    monkeypatch.setattr(members, "MOST", 3)
    send(a, *[chat(str(n), t=NOW - n) for n in range(6)])
    assert sorted(rows(a, "SELECT id FROM unconfirmed")) == [("0",), ("1",), ("2",)]
    members.settle(a.db, G, NOW + members.KEEP + 1)
    assert rows(a, "SELECT * FROM unconfirmed") == []


def test_without_a_character_in_the_guild_nothing_counts(a):
    send(a, chat(), signup("Mem Ber"), user=ALT)
    send(a, chat(), signup("Mem Ber"), guild="another guild")
    a.db.execute("UPDATE members SET in_guild=0 WHERE name='Mem Ber'")
    send(a, chat(), signup("Mem Ber"))
    assert rows(a, "SELECT 1 FROM unconfirmed") == rows(a, "SELECT 1 FROM raid_signups") == []


def test_uploads_come_from_the_websites_database_and_a_broken_one_blocks_nothing(a, tmp_path):
    inbox = members.MemberUploads(a.db, tmp_path / "web.db", now=lambda: NOW)
    assert inbox.run() == 0 and not inbox.switched_on(), "no website"
    web = sqlite3.connect(tmp_path / "web.db")
    web.execute("CREATE TABLE member_uploads(id INTEGER PRIMARY KEY, user_id INTEGER, at INTEGER, data BLOB)")
    good = companion.pack([(G, *signup("Mem Ber"))], None, "x")[1]
    deep = companion.gzip.compress(b"[" * 200_000)
    web.executemany("INSERT INTO member_uploads(user_id, at, data) VALUES(?,1,?)",
                    [(ME, b"\x1f\x8bnonsense"), (ME, good[:-9]), (ME, deep), (ME, companion.gzip.compress(b"\xff\n")), (ME, good)])
    web.commit()
    assert inbox.run() == 5 and web.execute("SELECT COUNT(*) FROM member_uploads").fetchone()[0] == 0
    assert len(rows(a, "SELECT 1 FROM raid_signups")) == 1
