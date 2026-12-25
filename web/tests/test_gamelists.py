"""The guild's lists from the game on the website (amazing_web/gamelists.py): shown, never changed, and only to whom the game shows them."""

from __future__ import annotations

import json
import sqlite3
import time

from amazing_web import gamelists


def _doc(site, kind, did, rec, gone=0):
    con = sqlite3.connect(site.cfg.archive_db)
    guild = con.execute("SELECT guild FROM raid_plans").fetchone()[0]
    con.execute("INSERT OR REPLACE INTO hub_docs(guild, kind, id, rev, at, gone, rec) VALUES(?,?,?,1,1,?,?)", (guild, kind, did, gone, json.dumps(rec)))
    con.commit()
    con.close()


def test_each_list_shows_on_its_page(site):
    c = site.client("member")
    assert "World boss watch" in c.get("/calendar").text
    page = c.get("/calendar?g=DEMO1").text
    assert "Meet at the harbour." in page and "/amazing" in page
    assert "Asked in the game" in c.get("/crafts/orders").text and "No hurry." in c.get("/crafts/orders").text
    assert "Start half an hour earlier?" in c.get("/polls").text
    assert "What the bank needs" in c.get("/bank").text
    assert "Bring fire resistance" in c.get("/home").text


def test_guests_do_not_see_the_guilds_lists(site):
    c = site.client("guest")
    assert "World boss watch" not in c.get("/calendar").text
    assert "Meet at the harbour." not in c.get("/calendar?g=DEMO1").text
    assert "Bring fire resistance" not in c.get("/home").text and "World boss watch" not in c.get("/home").text


def test_an_order_sent_to_one_crafter_stays_between_the_two(site):
    t = int(time.time())
    order = {"who": "Someone Else-Forever", "to": "Another One-Forever", "item": 2589, "n": 1, "st": "open", "ts": t, "at": t, "note": "just for you"}
    _doc(site, "craftorder", "S1", order)
    for who in ("member", "officer"):
        assert "just for you" not in site.client(who).get("/crafts/orders").text
    _doc(site, "craftorder", "S2", {**order, "to": None, "ts": t - 8 * 86400, "note": "ran out"})
    assert "ran out" not in site.client("member").get("/crafts/orders").text


def test_a_bank_request_shows_to_officers_and_its_author(site):
    t = int(time.time())
    _doc(site, "bankreq", "B1", {"who": site.member_of("member") + "-Forever", "item": 2589, "n": 3, "note": "my own wish", "st": "open", "ts": t, "at": t})
    _doc(site, "bankreq", "B2", {"who": "Someone Else-Forever", "item": 2589, "n": 3, "note": "not yours", "st": "open", "ts": t, "at": t})
    officer, member = site.client("officer").get("/bank").text, site.client("member").get("/bank").text
    assert "my own wish" in officer and "not yours" in officer
    assert "my own wish" in member and "not yours" not in member


def test_a_poll_shows_counts_and_never_who_voted(site):
    _doc(site, "poll", "P9", {"question": "Secret?", "options": ["A", "B"], "votes": {"Votera Hidden-Forever": 2}, "ts": 1})
    page = site.client("officer").get("/polls").text
    assert "Secret?" in page and "Votera" not in page


def test_a_raid_of_the_published_week_is_not_shown_twice(site):
    con = sqlite3.connect(site.cfg.archive_db)
    week, plan = con.execute("SELECT week, plan FROM raid_plans ORDER BY week DESC").fetchone()
    plan = json.loads(plan)
    plan["ev"] = {plan["raids"][0]["id"]: "RAIDEV"}
    con.execute("UPDATE raid_plans SET plan=? WHERE week=?", (json.dumps(plan), week))
    con.commit()
    con.close()
    soon = int(time.time()) + 86400
    _doc(site, "calevent", "RAIDEV", {"title": "Twin of a raid", "when": soon})
    _doc(site, "calevent", "OFF", {"title": "Called off", "when": soon, "canceled": True})
    _doc(site, "calevent", "GONE", {"title": "Deleted one", "when": soon}, gone=1)
    page = site.client("member").get("/calendar").text
    assert "World boss watch" in page
    assert not any(x in page for x in ("Twin of a raid", "Called off", "Deleted one"))


def test_an_archive_of_an_older_bot_and_odd_data_do_no_harm(site):
    for kind, rec in (("calevent", {"title": 5, "when": "x", "rsvps": [1]}), ("poll", {"question": None, "options": [1], "votes": 3}),
                      ("bankneeds", {"needs": [1]}), ("bulletin", {"messages": [3, {"text": None}]}), ("craftorder", {"item": "a"}), ("bankreq", {})):
        _doc(site, kind, "ODD", rec)
    pages = ("/calendar", "/crafts/orders", "/polls", "/bank", "/home")
    assert all(site.client("officer").get(p).status_code == 200 for p in pages)
    con = sqlite3.connect(site.cfg.archive_db)
    con.execute("DROP TABLE hub_docs")
    con.commit()
    con.close()
    assert all(site.client("officer").get(p).status_code == 200 for p in pages)


def test_game_codes_are_taken_out_of_texts():
    assert gamelists.text("|cffff0000Red|r |Hitem:1|h[Cap]|h |T1:2|t!") == "Red [Cap] !"
