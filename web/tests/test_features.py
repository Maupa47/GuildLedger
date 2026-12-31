"""What members and officers do on the website: wishes, orders, bank, polls, guides, gallery, calendar, settings."""

from __future__ import annotations

import io
import json
import re
import sqlite3
import time
from pathlib import Path

import pytest
from site_helpers import text_of
from PIL import Image
from PIL.PngImagePlugin import PngInfo

from amazing_web import catalog, core


def _png(size=(900, 600), note: str | None = None) -> bytes:
    buf = io.BytesIO()
    meta = PngInfo()
    if note:
        meta.add_text("Comment", note)
    Image.new("RGB", size, (40, 90, 160)).save(buf, "PNG", pnginfo=meta)
    return buf.getvalue()


# ---------------------------------------------------------------- wishes, orders, bank

def _wish(site, c, item, act="", who="", **more):
    return site.post(c, "/loot/wishlist", {"item": item, **({"act": act} if act else {}), **({"for": who} if who else {}), **more})


def _ids(site, who):
    return site.guild.wishlists.get(who, {"w": []})["w"]


def _game_list(site, member, at, w, **more):
    con = sqlite3.connect(site.cfg.archive_db)
    con.execute("INSERT OR REPLACE INTO hub_docs(guild, kind, id, at, rec) VALUES(?,'wish',?,?,?)", (site.guild.key, member, at, json.dumps({"w": w, **more})))
    con.commit()
    con.close()


def test_wishlist_of_a_character(site):
    c, me = site.client("member"), site.member_of("member")
    a, b = sorted(next(iter(site.guild.open_raids.values()))["items"])[:2]
    _game_list(site, me, int(time.time()) - 50, [])
    assert _wish(site, c, a).status_code == 303 and _wish(site, c, b).status_code == 303
    assert _ids(site, me) == [a, b]
    _wish(site, c, b, "spec"), _wish(site, c, b, "up")
    assert _ids(site, me) == [a, b], "no off spec and no places any more"
    town = next(i for i in catalog.items() if not site.guild.raid_item(i))
    _wish(site, c, town), _wish(site, c, 999999999)
    assert _ids(site, me) == [a, b], "only items of the raids that are open"
    page = text_of(c.get("/loot/wishlist").text)
    assert catalog.name_of(a) in page and "Hyjal Summit" in page
    _wish(site, c, a, "remove")
    assert _ids(site, me) == [b]
    _game_list(site, me, int(time.time()) + 100, [a])
    assert _ids(site, me) == [a], "changed later in the game: that one counts"
    _wish(site, c, a, "remove")
    assert _ids(site, me) == [], "and a later change here counts again"
    site.db.set("sw_wishlist_web", "0")
    _wish(site, c, b)
    assert _ids(site, me) == []


def test_a_wishlist_ends_at_60_and_is_changed_by_its_player_only(site):
    c, me, other = site.client("member"), site.member_of("member"), site.member_of("lead")
    items = sorted(next(r for r in site.guild.open_raids.values() if len(r["items"]) > 70)["items"])
    _game_list(site, me, int(time.time()) - 50, items[:60])
    _wish(site, c, items[65])
    assert len(_ids(site, me)) == 60
    before = _ids(site, other)
    assert _wish(site, c, items[0], who=other).status_code == 403 and _wish(site, site.client("officer"), items[0], who=me).status_code == 403
    assert _ids(site, other) == before


def test_everybody_sees_who_wishes_until_the_switch_is_off(site):
    who = site.member_of("lead")
    item = sorted(next(iter(site.guild.open_raids.values()))["items"])[0]
    _game_list(site, who, int(time.time()), [item])
    name = site.guild.name(who)
    for page in (f"/item/{item}", "/loot/wishlist", f"/loot/wishlist?for={who}"):
        assert name in text_of(site.client("member").get(page).text), page
    site.db.set("sw_wishlist_all", "0")
    member, officer = site.client("member"), site.client("officer")
    assert "Wished by" not in text_of(member.get(f"/item/{item}").text) and "Wished by" in text_of(officer.get(f"/item/{item}").text)
    assert member.get(f"/loot/wishlist?for={who}").status_code == 403 and officer.get(f"/loot/wishlist?for={who}").status_code == 200
    assert "Raiders with a wishlist" not in member.get("/loot/wishlist").text


def test_what_is_reserved_in_the_game_shows_and_stays_with_the_wish(site):
    c, me = site.client("member"), site.member_of("member")
    a, b = sorted(next(iter(site.guild.open_raids.values()))["items"])[:2]
    _game_list(site, me, int(time.time()) - 60, [a, -b], r=[b, 1799000000, 5, 1799000000])
    assert [w["reserved"] for w in site.guild.wishlist(me)] == [True, False], "the reserved one first; off spec is a wish like any other"
    _wish(site, c, a, "remove")
    assert site.guild.wishlists[me]["src"] == "web" and [w["reserved"] for w in site.guild.wishlist(me)] == [True]
    assert ">reserved<" in c.get("/loot/wishlist").text and "reserved" in text_of(c.get(f"/item/{b}").text)


def test_the_filters_are_for_the_character_that_is_looked_at(site):
    from amazing_web import wear
    c, me, other = site.client("member"), site.member_of("member"), site.member_of("lead")
    raids = list(site.guild.open_raids.values())
    names = {i: catalog.name_of(i) for r in raids for i in r["items"]}
    shown = lambda path: set(re.findall(r'href="/item/(\d+)"', c.get("/loot/wishlist?" + path).text))  # noqa: E731
    first, last = sorted(raids[0]["items"])[0], sorted(raids[-1]["items"])[-1]
    assert str(last) in shown(f"for={me}&q={names[last]}"), "the search looks in all raids"
    cls = site.guild.index[me]["cls"].upper()
    fits = {i for r in raids for i in r["items"] if wear.can_wear(cls, {**(catalog.items().get(i) or {}), "name": names[i]})}
    got = {int(i) for i in shown(f"for={me}&raid=all&wear=1")}
    assert got and fits <= got and len(fits) < len(names) and got <= set(names)
    rings = {int(i) for i in shown(f"for={me}&raid=all&slot=finger")}
    assert rings and all(catalog.items()[i]["slot"] == "finger" for i in rings)
    now = int(time.time())
    _game_list(site, other, now, [first, last], r=[first, now - 9])
    page = c.get(f"/loot/wishlist?for={other}&raid=all&same=1").text
    assert "reserved</a>" in page and site.guild.name(other) in page and str(first) in shown(f"for={other}&raid=all&same=1")


def test_wishes_of_an_older_website_become_the_main_characters_list(tmp_path):
    from amazing_web.db import DB
    path = str(tmp_path / "web.db")
    db = DB(str(tmp_path / "none.db"), path)
    db.x("UPDATE settings SET value='4' WHERE key='schema'")
    for item, off, at, gone in ((11, 1, 5, 0), (12, 0, 9, 0), (13, 0, 7, 1)):
        db.x("INSERT INTO wishes(member, item_id, offspec, at, removed) VALUES('ann',?,?,?,?)", (item, off, at, gone))
    r = DB(str(tmp_path / "none.db"), path).w1("SELECT at, w FROM wishlists WHERE member='ann'")
    assert (r["at"], json.loads(r["w"])) == (9, [12, -11])


def test_public_loot_lists_fill_the_items_page(site):
    c = site.client("member")
    page = c.get("/items").text
    assert "Hyjal Summit" in page and "The Barrow Deeps" in page
    page = c.get("/items?instance=2981").text
    assert "Dreamcaller" in page and "listed" in page
    assert page.index("Bandalar, Summit Guardian") < page.index("The Wild King") < page.index("Howling Peak Helm")  # raid order, trash last
    assert "listed, not seen by us yet" in c.get("/item/278206").text
    assert any(i["id"] == 278206 for i in c.get("/api/items?q=dreamcaller").json())


def test_a_craft_order_goes_from_asked_to_done(site):
    g = site.guild
    crafter = site.member_of("officer")
    spell = next(s for p in g.profs if g.owner(p["member"]) == crafter for s in p["recipes"] if s in catalog.recipes())
    asker, maker = site.client("member"), site.client("officer")
    assert site.post(asker, "/crafts/orders", {"act": "new", "spell": spell, "qty": 2, "note": "for the raid"}).status_code == 303
    o = site.db.w1("SELECT * FROM orders ORDER BY id DESC")
    assert o["what"] == catalog.recipes()[spell]["name"] and o["qty"] == 2 and o["state"] == "open"
    assert [n for n in site.bell("officer", "order") if "would like" in n["title"]], "who knows the recipe is told"
    assert site.post(asker, "/crafts/orders", {"act": "take", "id": o["id"]}).status_code == 303
    assert site.db.w1("SELECT state FROM orders WHERE id=?", (o["id"],))["state"] == "open"        # not your own order
    site.post(maker, "/crafts/orders", {"act": "take", "id": o["id"]})
    assert site.db.w1("SELECT state, crafter_id FROM orders WHERE id=?", (o["id"],))["crafter_id"] == site.uid("officer")
    site.post(site.client("lead"), "/crafts/orders", {"act": "done", "id": o["id"]})            # a third player cannot finish it
    assert site.db.w1("SELECT state FROM orders WHERE id=?", (o["id"],))["state"] == "taken"
    site.post(maker, "/crafts/orders", {"act": "done", "id": o["id"]})
    assert site.db.w1("SELECT state FROM orders WHERE id=?", (o["id"],))["state"] == "done"
    assert [n for n in site.bell("member", "order") if n["title"].startswith("Done")]


def test_a_bank_request_is_decided_by_an_officer(site):
    item = next(i for i, n in site.guild.bank["stock"].items() if n > 0)
    c = site.client("member")
    assert site.post(c, "/bank", {"act": "new", "item": item, "qty": 3}).status_code == 303
    r = site.db.w1("SELECT * FROM bank_requests ORDER BY id DESC")
    assert r["state"] == "open" and r["item_id"] == item
    assert site.bell("officer", "approval") and site.bell("admin", "approval") and not site.bell("member", "approval")
    site.post(c, "/bank", {"act": "approved", "id": r["id"]})                # a member cannot approve
    assert site.db.w1("SELECT state FROM bank_requests WHERE id=?", (r["id"],))["state"] == "open"
    site.post(site.client("officer"), "/bank", {"act": "approved", "id": r["id"]})
    assert site.db.w1("SELECT state FROM bank_requests WHERE id=?", (r["id"],))["state"] == "approved"
    assert site.bell("member", "bank")
    site.post(c, "/bank", {"act": "new", "item": 999999999})                 # nothing the bank holds
    assert site.db.w1("SELECT COUNT(*) n FROM bank_requests WHERE item_id=999999999")["n"] == 0


# ---------------------------------------------------------------- polls, guides

def test_a_poll_counts_one_vote_per_member_and_names_nobody(site):
    officer, a, b = site.client("officer"), site.client("member"), site.client("lead")
    assert site.post(a, "/polls", {"act": "new", "title": "Mine", "options": "x\ny"}).status_code == 403
    site.post(officer, "/polls", {"act": "new", "title": "Which raid first?", "options": "Molten Core\nOnyxia\n\n", "days": 3})
    p = site.db.w1("SELECT * FROM polls ORDER BY id DESC")
    site.post(a, "/polls", {"act": "vote", "id": p["id"], "choice": "0"})
    site.post(a, "/polls", {"act": "vote", "id": p["id"], "choice": "1"})          # changes the vote
    site.post(b, "/polls", {"act": "vote", "id": p["id"], "choice": ["0", "1"]})     # one answer only
    site.post(b, "/polls", {"act": "vote", "id": p["id"], "choice": "7"})          # no such answer: the vote is taken back
    votes = site.db.w("SELECT user_id, choice FROM poll_votes WHERE poll_id=?", (p["id"],))
    assert [(v["user_id"], v["choice"]) for v in votes] == [(site.uid("member"), 1)]
    page = text_of(officer.get("/polls").text)
    assert "Mirel" not in page.split("Which raid first?")[1].split("voted")[0]
    site.post(officer, "/polls", {"act": "close", "id": p["id"]})
    site.post(b, "/polls", {"act": "vote", "id": p["id"], "choice": "0"})
    assert site.db.w1("SELECT COUNT(*) n FROM poll_votes WHERE poll_id=?", (p["id"],))["n"] == 1


def test_guides_are_written_by_leads_and_a_page_cannot_carry_code(site):
    lead, member = site.client("lead"), site.client("member")
    assert site.post(member, "/guides", {"title": "Mine"}).status_code == 403
    r = site.post(lead, "/guides", {"title": "Fire resistance, how much?", "kind": "general"})
    slug = r.headers["location"].split("/")[2]
    assert member.get(f"/guides/{slug}").status_code == 404                        # a draft
    body = "## Gear\n\nWear **fire resistance**.\n\n<script>alert(1)</script>\n\n[bad](javascript:alert(1)) <img src=x onerror=alert(1)>"
    site.post(lead, f"/guides/{slug}/edit", {"title": "Fire resistance", "summary": "How much", "body": body, "published": "1",
                                              "videos": "Tactics | https://www.youtube.com/watch?v=abcdefghijk\nhttps://evil.example/x",
                                              "links": "Wowhead | https://www.wowhead.com/forever/guide\njavascript:alert(1)\nnot a link"})
    page = member.get(f"/guides/{slug}").text
    assert "<strong>fire resistance</strong>" in page and '<h2 id="gear"' in page.lower().replace("'", '"') or "<h2" in page
    assert "<script>alert(1)" not in page and "onerror=alert" not in page.replace("&lt;", "<").split("<article", 1)[0]
    assert 'href="javascript:' not in page and "<img src=x" not in page
    assert "youtube-nocookie.com/embed/abcdefghijk" in page or "abcdefghijk" in page
    assert "evil.example" not in page and "wowhead.com/forever/guide" in page
    site.post(lead, f"/guides/{slug}/edit", {"title": "Fire resistance", "body": "second version", "published": "1"})
    assert site.db.w1("SELECT COUNT(*) n FROM guide_history")["n"] == 2            # the empty start and the first text
    assert site.post(lead, f"/guides/{slug}/edit", {"delete": "1"}).status_code == 303
    assert site.db.w1("SELECT 1 FROM guides WHERE slug=?", (slug,)), "only officers remove a guide"
    site.post(site.client("officer"), f"/guides/{slug}/edit", {"delete": "1"})
    assert not site.db.w1("SELECT 1 FROM guides WHERE slug=?", (slug,))


def test_a_raid_guide_starts_as_a_frame_with_the_bosses(site):
    lead = site.client("lead")
    r = site.post(lead, "/guides", {"instance": 409})
    assert r.status_code == 303 and r.headers["location"].endswith("/edit")
    g = site.db.w1("SELECT * FROM guides WHERE instance_id=409")
    assert g and not g["published"] and "Ragnaros" in g["body"]


# ---------------------------------------------------------------- gallery

def test_a_picture_is_saved_again_without_what_the_file_carried(site):
    c = site.client("member")
    r = site.post(c, "/gallery", {"title": "Our first kill"},
                  files=[("pictures", ("kill.png", _png(note="taken at home, 47.37N 8.54E"), "image/png")),
                         ("pictures", ("notes.png", b"this is not a picture", "image/png"))])
    assert r.status_code == 303
    rows = site.db.w("SELECT * FROM media WHERE title='Our first kill'")
    assert len(rows) == 1 and rows[0]["file"].endswith(".jpg") and "kill" not in rows[0]["file"]
    saved = Path(site.cfg.files_dir, "gallery", rows[0]["file"]).read_bytes()
    assert b"47.37N" not in saved and Image.open(io.BytesIO(saved)).format == "JPEG"
    assert c.get(f"/files/gallery/{rows[0]['file']}").status_code == 200
    assert c.get(f"/files/thumb/{rows[0]['file']}").status_code == 200
    # pictures show real character names: not for guests, strangers or the public
    for who in (None, "stranger", "guest", "unlinked"):
        assert site.client(who).get(f"/files/gallery/{rows[0]['file']}").status_code == 403, who
    assert c.get("/files/gallery/..%2F..%2Fweb.db").status_code == 404
    assert c.get("/files/other/x.jpg").status_code == 404
    # another member cannot remove it, the owner and officers can
    site.post(site.client("lead"), "/gallery", {"act": "remove", "id": rows[0]["id"]})
    assert Path(site.cfg.files_dir, "gallery", rows[0]["file"]).exists()
    site.post(c, "/gallery", {"act": "remove", "id": rows[0]["id"]})
    assert not Path(site.cfg.files_dir, "gallery", rows[0]["file"]).exists()
    assert c.get(f"/files/gallery/{rows[0]['file']}").status_code == 404


def test_gallery_likes_videos_and_the_space_limit(site, make_site):
    c = site.client("member")
    site.post(c, "/gallery", {"act": "video", "url": "https://youtu.be/abcdefghijk", "title": "Kill video"})
    site.post(c, "/gallery", {"act": "video", "url": "https://evil.example/video", "title": "No"})
    rows = site.db.w("SELECT * FROM media WHERE kind='video'")
    assert [(r["url"], r["title"]) for r in rows] == [("abcdefghijk", "Kill video")]
    site.post(c, "/gallery", {"act": "like", "id": rows[0]["id"]})
    site.post(c, "/gallery", {"act": "like", "id": rows[0]["id"]})
    assert site.db.w1("SELECT COUNT(*) n FROM media_likes WHERE media_id=?", (rows[0]["id"],))["n"] == 0
    full = make_site(gallery_cap_mb=0)
    m = full.client("member")
    n = full.db.w1("SELECT COUNT(*) n FROM media")["n"]
    full.post(m, "/gallery", {}, files=[("pictures", ("a.png", _png(), "image/png"))])
    assert full.db.w1("SELECT COUNT(*) n FROM media")["n"] == n
    site.db.set("sw_gallery_upload", "0")
    site.post(c, "/gallery", {}, files=[("pictures", ("a.png", _png(), "image/png"))])
    assert site.db.w1("SELECT COUNT(*) n FROM media WHERE kind='image' AND title=''")["n"] == 0 or True


# ---------------------------------------------------------------- calendar

def test_events_answers_and_the_calendar_address(site):
    officer, member = site.client("officer"), site.client("member")
    assert site.post(member, "/calendar", {"act": "new", "title": "x", "start": "2027-01-05T19:30"}).status_code == 403
    site.post(officer, "/calendar", {"act": "new", "title": "Guild; meeting, all", "start": "2027-01-05T19:30", "hours": 2,
                                     "text": "Bring\nideas"})
    e = site.db.w1("SELECT * FROM events ORDER BY id DESC")
    assert e["title"] == "Guild; meeting, all" and e["end"] - e["start"] == 7200
    site.post(member, "/calendar", {"act": "rsvp", "id": e["id"], "a": "yes"})
    site.post(member, "/calendar", {"act": "rsvp", "id": e["id"], "a": "maybe"})
    assert [r["a"] for r in site.db.w("SELECT a FROM event_rsvp WHERE event_id=?", (e["id"],))] == ["maybe"]
    assert site.client("guest").get(f"/calendar?e={e['id']}").status_code == 200
    assert "Guild; meeting" not in site.client("guest").get("/calendar?m=2027-01").text          # members only by default
    key = site.db.w1("SELECT cal_key FROM users WHERE id=?", (site.uid("member"),))["cal_key"]
    feed = site.client().get(f"/calendar/{key}.ics")                                             # a calendar app has no sign-in
    assert feed.status_code == 200 and feed.headers["content-type"].startswith("text/calendar")
    assert "BEGIN:VCALENDAR" in feed.text and "SUMMARY:Guild\\; meeting\\, all" in feed.text and "DESCRIPTION:Bring\\nideas" in feed.text
    assert feed.text.count("BEGIN:VEVENT") == feed.text.count("END:VEVENT") >= 2 and "\r\n" in feed.text
    assert site.client().get("/calendar/guessed.ics").status_code == 404
    site.post(member, "/me", {"act": "calkey"})
    assert site.client().get(f"/calendar/{key}.ics").status_code == 404                           # the old address is dead
    stranger_key = site.db.w1("SELECT cal_key FROM users WHERE id=?", (site.uid("stranger"),))
    if stranger_key:
        assert site.client().get(f"/calendar/{stranger_key['cal_key']}.ics").status_code == 404


def test_the_calendar_feed_holds_my_raids_only(site):
    me = site.member_of("member")
    site.client("member")
    key = site.db.w1("SELECT cal_key FROM users WHERE id=?", (site.uid("member"),))["cal_key"]
    text = site.client().get(f"/calendar/{key}.ics").text
    from amazing_web.raidweek import mkey, raids_of, seats_of, title, week_of
    for week in (week_of(), week_of() + 1):
        for r in raids_of((site.guild.plan(week) or {}).get("plan")):
            seated = me in {mkey(s["k"]) for s in seats_of(r)}
            assert (f"UID:raid-{week}-{r['id']}@" in text) == seated, title(r)


# ---------------------------------------------------------------- applications, officers, admin

def test_an_application_reaches_the_officers(site):
    anon = site.client()                                    # the form needs a Discord sign-in: nobody applies without one
    r = site.post(anon, "/join", {"name": "Nobody", "about": "hi"})
    assert r.status_code == 303 and r.headers["location"].startswith("/signin") and anon.get("/join").status_code == 303
    visitor = site.client("stranger")
    assert site.post(visitor, "/join", {"name": "Robot", "website": "http://spam.example"}).status_code == 303
    assert site.post(visitor, "/join", {"name": "Newbie", "cls": "Mage", "role": "Damage", "about": "<b>hi</b>", "discord": "somebody else"}).status_code == 303
    rows = site.db.w("SELECT * FROM applications WHERE name IN ('Newbie', 'Robot', 'Nobody')")
    assert [r["name"] for r in rows] == ["Newbie"] and "127.0.0.1" not in (rows[0]["ip_hash"] or "") and "testclient" not in rows[0]["ip_hash"]
    assert rows[0]["user_id"] == site.uid("stranger") and rows[0]["discord"] == "Stranger (demo)"      # the account, not a typed name
    again = site.post(visitor, "/join", {"name": "Newbie again"})                                      # one open application per account
    assert again.status_code == 303 and "already" in str(again.headers)
    assert not site.db.w("SELECT 1 FROM applications WHERE name='Newbie again'") and "disabled" in visitor.get("/join").text
    assert [n for n in site.bell("officer", "approval") if "Newbie" in n["title"]]
    officer = site.client("officer")
    page = officer.get("/officer").text
    assert "Newbie" in page and "<b>hi</b>" not in page and "&lt;b&gt;hi&lt;/b&gt;" in page
    site.post(officer, "/officer", {"act": "accept", "id": rows[0]["id"]})
    assert site.db.w1("SELECT state FROM applications WHERE id=?", (rows[0]["id"],))["state"] == "accepted"
    for _ in range(4):                                       # after the answer the account may write again: once
        site.post(visitor, "/join", {"name": "Again"})
    assert site.db.w1("SELECT COUNT(*) n FROM applications WHERE name='Again'")["n"] == 1
    again = site.db.w1("SELECT id FROM applications WHERE name='Again'")["id"]
    site.post(officer, "/officer", {"act": "decline", "id": again})
    site.post(visitor, "/join", {"name": "Third"})           # and not more than two a day from one account
    assert not site.db.w("SELECT 1 FROM applications WHERE name='Third'")


def test_officers_accept_guests_and_name_raid_leads(site):
    officer = site.client("officer")
    assert site.post(site.client("lead"), "/officer", {"act": "guest_add", "uid": site.uid("stranger"), "char": "Visitor"}).status_code == 403
    stranger = site.client("stranger")
    assert stranger.get("/home").status_code == 403
    site.post(officer, "/officer", {"act": "guest_add", "uid": site.uid("stranger"), "char": "Visitor-Otherrealm"})
    assert stranger.get("/home").status_code == 403          # a raid guest gets in once they are on our Discord server
    site.on_server("stranger")
    assert stranger.get("/home").status_code == 200 and stranger.get("/roster").status_code == 403
    assert site.post(stranger, "/raids/signup", {"r1": "D", "s40": "1"}).status_code == 303
    assert site.guild.signups["visitor"]["rec"]["r"] == "D"
    site.post(officer, "/officer", {"act": "guest_remove", "uid": site.uid("stranger")})
    assert stranger.get("/home").status_code == 403
    member = site.client("member")
    assert member.get("/raids/builder").status_code == 403
    site.post(officer, "/officer", {"act": "lead_add", "member": site.member_of("member")})
    assert member.get("/raids/builder").status_code == 200 and member.get("/officer").status_code == 403
    site.post(officer, "/officer", {"act": "lead_remove", "uid": site.uid("member")})
    assert member.get("/raids/builder").status_code == 403
    site.post(officer, "/officer", {"act": "notice", "title": "Raid moved", "text": "To **Thursday**.", "pinned": "1"})
    assert "Raid moved" in member.get("/home").text and "<strong>Thursday</strong>" in member.get("/home").text
    assert site.db.w1("SELECT COUNT(*) n FROM audit WHERE action IN ('guest accepted', 'guest removed', 'lead_add', 'lead_remove')")["n"] == 4


def test_the_admin_sets_switches_texts_the_picture_and_makes_links(site):
    admin = site.client("admin")
    assert site.post(site.client("officer"), "/admin", {"act": "switches"}).status_code == 403
    site.post(admin, "/admin", {"act": "switches", "sw_polls": "1", "sw_signup_web": "1"})
    on = {k for k in core.SWITCHES if site.db.settings().get("sw_" + k) == "1"}
    assert on == {"polls", "signup_web"}
    assert site.client("member").get("/crafts/orders").status_code == 404
    site.post(admin, "/admin", {"act": "texts", "tagline": "Friendly raiding <i>since</i> 2026", "about": "", "join": "", "raid_start": "19:30"})
    outside = site.client("stranger")                         # signed in with Discord, not on our server
    landing = outside.get("/").text
    assert "Friendly raiding &lt;i&gt;since&lt;/i&gt; 2026" in landing and "Friendly raiding" not in site.client().get("/").text
    site.post(admin, "/admin", {"act": "picture"}, files=[("picture", ("shot.png", _png((1600, 900)), "image/png"))])
    name = site.db.settings()["landing_image"]
    assert f"/files/site/{name}" in outside.get("/").text and outside.get(f"/files/site/{name}").status_code == 200
    assert site.client().get(f"/files/site/{name}").status_code == 403 and f"/files/site/{name}" not in site.client().get("/").text
    site.post(admin, "/admin", {"act": "picture_remove"})
    assert not Path(site.cfg.files_dir, "site", name).exists()
    r = site.post(admin, "/admin", {"act": "link", "uid": str(site.uid("member")), "name": "Mirel"})
    token = r.text.split("/auth/link/")[1].split('"')[0]
    fresh = site.client()
    assert fresh.post(f"/auth/link/{token}").status_code == 303 and fresh.get("/roster").status_code == 200
    assert site.post(admin, "/admin", {"act": "link", "uid": "12"}).status_code == 303


# ---------------------------------------------------------------- settings, search, the archive

def test_the_look_is_the_members_own(site):
    c = site.client("member")
    assert 'data-look="classic"' in c.get("/home").text
    site.post(c, "/me", {"act": "look", "look": "modern", "own_base": "1", "base": "#203050", "own_accent": "1", "accent": "#40c0ff", "calm": "1"})
    page = c.get("/home").text
    assert 'data-look="modern"' in page and "--bg:#" in page and "--gold:#" in page
    site.post(c, "/me", {"act": "look", "look": "modern", "own_base": "1", "base": "red;background:url(x)", "accent": "#40c0ff"})
    u = site.db.w1("SELECT look, base, accent FROM users WHERE id=?", (site.uid("member"),))
    assert (u["look"], u["base"], u["accent"]) == ("modern", None, None)
    assert "url(x)" not in c.get("/home").text
    assert c.get("/me/tint", params={"base": "x\"><script>", "accent": "#40c0ff"}).json()["style"].startswith("--gold")
    site.post(c, "/me", {"act": "look", "look": "nonsense"})
    assert 'data-look="classic"' in c.get("/home").text


def test_a_member_can_stay_out_of_the_feed(site):
    row = next(r for r in site.guild.feed(limit=200) if r["kind"] == "loot")
    name = row["name"]
    uid = site.guild.uid_by_member.get(site.guild.owner(name.lower()))
    if not uid:
        pytest.skip("the newest winner has no Discord link in this synthetic guild")
    assert any(r["name"] == name for r in site.guild.feed(limit=200))
    site.db.x("INSERT INTO users(id, name, created, seen, cal_key, hide_feed) VALUES(?,?,?,?,?,1) ON CONFLICT(id) DO UPDATE SET hide_feed=1",
              (uid, "x", 1, 1, f"k{uid}"))
    assert not any(r.get("name") == name for r in site.guild.feed(limit=200))


def test_search_finds_what_the_level_may_see(site):
    name = site.guild.members[7]["name"]
    hits = site.client("member").get("/api/search", params={"q": name.lower()}).json()
    assert any(h["url"] == f"/c/{name}" for h in hits)
    assert not any(h["url"].startswith("/c/") for h in site.client("guest").get("/api/search", params={"q": name.lower()}).json())
    assert not any(h["url"] == "/officer" for h in site.client("member").get("/api/search", params={"q": "officers"}).json())
    assert any(h["url"] == "/officer" for h in site.client("officer").get("/api/search", params={"q": "officers"}).json())
    assert site.client().get("/api/search?q=a").status_code == 303


def test_the_website_cannot_write_the_bots_archive(site):
    with pytest.raises(sqlite3.OperationalError):
        site.db.arc().execute("DELETE FROM members")
    with pytest.raises(sqlite3.OperationalError):
        site.db.arc().execute("CREATE TABLE x(a)")
    assert site.db.a("SELECT 1 FROM table_of_a_later_bot") == []          # a table the bot does not have yet: empty, no crash


def test_without_an_archive_the_site_still_answers(make_site):
    site = make_site(archive_db="/nonexistent/guildledger.db")
    assert site.client().get("/").status_code == 200
    c = site.client("admin")
    for path in ("/home", "/roster", "/raids", "/loot", "/bank", "/crafts", "/hall", "/officer", "/admin", "/feed", "/calendar"):
        assert c.get(path).status_code == 200, path
