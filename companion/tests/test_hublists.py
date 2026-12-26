"""The guild's lists on their way out of the hub's saved file (shared/schema.md 8 "Guild lists"). Synthetic data only."""

import json

from guildledger import hubdata
from guildledger.store import Spool
from guildledger.svparse import parse
from hub_fixture import T0

G = "1"
LUA = f'''
DB = {{
  ["sync"] = {{ ["rev"] = {{ ["event"] = {{ ["E1"] = 3, ["E9"] = 5 }}, ["poll"] = {{ ["P1"] = 1 }},
      ["bulletin"] = {{ ["board"] = 4 }}, ["gbankneed"] = {{ ["needs"] = 2 }} }} }},
  ["calendar"] = {{
    ["events"] = {{ ["E1"] = {{ ["id"] = "E1", ["title"] = "Fishing", ["when"] = {T0 + 9000}, ["kind"] = "SOCIAL", ["author"] = "Offi Cer",
        ["canceled"] = false, ["shareAlliance"] = false, ["allyPending"] = {{ ["x"] = 1 }},
        ["rsvps"] = {{ ["Alia Testwood-Forever"] = {{ ["name"] = "Alia Testwood", ["status"] = "yes", ["ts"] = {T0} }} }} }},
      ["E9"] = {{ ["title"] = "Still here", ["when"] = {T0} }}, ["bad"] = 7 }},
    ["deleted"] = {{ ["E9"] = {T0 + 5} }},
  }},
  ["wishBook"] = {{ ["lists"] = {{ ["Alia Testwood-Forever"] = {{ ["at"] = {T0}, ["w"] = {{ 19019, -18832 }} }}, ["Bad-Forever"] = 3 }},
      ["sent"] = {{ ["Alia Testwood-Forever"] = 1 }} }},
  ["craftOrders"] = {{ ["O1"] = {{ ["id"] = "O1", ["who"] = "Alia Testwood-Forever", ["item"] = 2589, ["n"] = 2, ["st"] = "open",
      ["ts"] = {T0}, ["at"] = {T0}, ["rg"] = {{ 1, 2 }} }} }},
  ["guildBank"] = {{ ["requests"] = {{ ["R1"] = {{ ["id"] = "R1", ["who"] = "Bram Exampleson", ["item"] = 2589, ["n"] = 1, ["st"] = "open",
      ["ts"] = {T0}, ["at"] = {T0} }} }}, ["needs"] = {{ [2589] = {{ ["n"] = 40, ["note"] = "raid" }} }} }},
  ["polls"] = {{ ["list"] = {{ ["P1"] = {{ ["id"] = "P1", ["question"] = "Earlier?", ["options"] = {{ "Yes", "No" }}, ["ts"] = {T0},
      ["author"] = "Offi Cer", ["closed"] = false, ["votes"] = {{ ["Alia Testwood-Forever"] = 1 }} }} }} }},
  ["bulletin"] = {{ ["messages"] = {{ {{ ["id"] = "B1", ["text"] = "Hello", ["author"] = "Offi Cer", ["ts"] = {T0} }} }}, ["seen"] = {{ ["B1"] = true }} }},
}}
'''


def db_of(tmp_path, name="s.db"):
    return Spool(tmp_path / name).db


def rows():
    return hubdata.rows_from_hub(parse(LUA)["DB"])


def put(db, kind, **row):
    return hubdata.merge(db, G, kind, [{"rec": {}, **row}], "t").docs


def rec(db, kind, did):
    r = db.execute("SELECT * FROM hub_docs WHERE guild=? AND kind=? AND id=?", (G, kind, did)).fetchone()
    return r and {**dict(r), "rec": json.loads(r["rec"])}


def test_the_lists_are_read_and_only_the_named_fields_leave():
    out = rows()
    ev = {r["id"]: r for r in out["calevent"]}
    assert set(ev) == {"E1", "E9"} and ev["E1"]["rev"] == 3 and ev["E9"]["gone"] and ev["E9"]["rec"] == {}
    assert ev["E1"]["rec"]["rsvps"]["Alia Testwood-Forever"] == {"name": "Alia Testwood", "status": "yes", "ts": T0}
    assert "allyPending" not in ev["E1"]["rec"] and "shareAlliance" not in ev["E1"]["rec"]
    assert "rg" not in out["craftorder"][0]["rec"] and out["craftorder"][0]["at"] == T0
    assert out["bankneeds"][0]["rec"]["needs"] == {"2589": {"n": 40, "note": "raid"}} and out["bankneeds"][0]["rev"] == 2
    assert out["poll"][0]["rec"]["votes"] == {"Alia Testwood-Forever": 1} and out["poll"][0]["rec"]["options"] == ["Yes", "No"]
    assert out["wish"] == [{"id": "alia testwood", "at": T0, "rec": {"w": [19019, -18832]}}]
    assert out["bulletin"][0]["rev"] == 4 and "seen" not in out["bulletin"][0]["rec"]


def test_a_hub_without_lists_sends_none():
    assert not any(hubdata.rows_from_hub({})[k] for k in hubdata.DOC_TYPES)


def test_sent_once_and_again_only_after_a_change(tmp_path):
    a, b = db_of(tmp_path), db_of(tmp_path, "bot.db")
    for kind, r in rows().items():
        hubdata.merge(a, G, kind, r, "t")
    first = hubdata.pending(a, G)
    assert {k for k, _ in first} == set(hubdata.DOC_TYPES)
    for kind, r in first:                                   # the bot takes the very same rows
        hubdata.merge(b, G, kind, [r], "t")
    hubdata.mark_uploaded(a, G, first)
    for kind, r in rows().items():
        assert hubdata.merge(a, G, kind, r, "t").docs == 0
    assert hubdata.pending(a, G) == []
    assert rec(b, "calevent", "E1")["rec"] == rec(a, "calevent", "E1")["rec"] and rec(b, "calevent", "E9")["gone"] == 1
    put(a, "craftorder", id="O1", at=T0 + 9, rec={"st": "accepted"})
    assert [r["id"] for _, r in hubdata.pending(a, G)] == ["O1"]


def test_events_the_higher_revision_every_answer_and_a_deletion_is_final(tmp_path):
    db = db_of(tmp_path)
    put(db, "calevent", id="E", rev=2, rec={"title": "New", "rsvps": {"a": {"status": "yes", "ts": 10}}})
    put(db, "calevent", id="E", rev=1, rec={"title": "Old", "rsvps": {"a": {"status": "no", "ts": 5}, "b": {"status": "no", "ts": 7}}})
    r = rec(db, "calevent", "E")
    assert r["rec"]["title"] == "New" and r["rev"] == 2 and r["rec"]["rsvps"]["a"]["status"] == "yes" and "b" in r["rec"]["rsvps"]
    put(db, "calevent", id="E", rev=3, gone=True)
    assert rec(db, "calevent", "E")["gone"] == 1
    assert put(db, "calevent", id="E", rev=9, rec={"title": "Back"}) == 0 and rec(db, "calevent", "E")["gone"] == 1


def test_orders_and_requests_the_newest_state(tmp_path):
    db = db_of(tmp_path)
    put(db, "craftorder", id="O", at=10, rec={"st": "accepted"})
    assert put(db, "craftorder", id="O", at=9, rec={"st": "cancelled"}) == 0
    assert put(db, "craftorder", id="O", at=10, rec={"st": "open"}) == 0
    assert put(db, "craftorder", id="O", at=10, rec={"st": "done"}) == 1
    assert put(db, "craftorder", id="O", at=11, rec={"st": "open"}) == 1      # given back: open again, but later


def test_votes_of_two_collectors_are_put_together_and_closed_stays(tmp_path):
    db = db_of(tmp_path)
    put(db, "poll", id="P", rev=1, rec={"question": "Q", "votes": {"a": 1}, "closed": True})
    put(db, "poll", id="P", rev=1, rec={"question": "Q", "votes": {"b": 2}, "closed": False})
    r = rec(db, "poll", "P")["rec"]
    assert r["votes"] == {"a": 1, "b": 2} and r["closed"] is True


def test_the_board_goes_by_its_revision_and_can_be_emptied(tmp_path):
    db = db_of(tmp_path)
    put(db, "bulletin", id="board", rev=2, rec={"messages": [{"text": "x"}]})
    assert put(db, "bulletin", id="board", rev=1, rec={"messages": []}) == 0
    assert put(db, "bulletin", id="board", rev=3, rec={"messages": []}) == 1 and rec(db, "bulletin", "board")["rec"]["messages"] == []


def test_a_bad_row_is_skipped_not_fatal(tmp_path):
    res = hubdata.merge(db_of(tmp_path), G, "poll", [{"id": "x", "rec": "no"}, {"rec": {}}, {"id": "ok", "rec": {}}], "t")
    assert (res.skipped, res.docs) == (2, 1)


def test_the_newer_wishlist_of_a_character_counts(tmp_path):
    db = db_of(tmp_path)
    assert put(db, "wish", id="alia", at=T0, rec={"w": [5]}) == 1
    assert put(db, "wish", id="alia", at=T0, rec={"w": [6]}) == 0 and put(db, "wish", id="alia", at=T0 - 1, rec={"w": []}) == 0
    assert put(db, "wish", id="alia", at=T0 + 1, rec={"w": []}) == 1 and rec(db, "wish", "alia")["rec"] == {"w": []}
