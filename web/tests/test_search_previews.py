"""What the fourth round changed (2026-12-25): a search field shows what it would find while one types, the chat
starts with the newest line, the roster keeps every chosen column on a phone and lists the main professions only,
and Crafts puts the member with the most recipes first."""

from __future__ import annotations

import re

from site_helpers import REPO, text_of

from amazing_web import catalog
from amazing_web.archive import SECONDARY, PROFESSIONS

STATIC = REPO / "web" / "amazing_web" / "static"
SECOND_NAMES = {PROFESSIONS[i] for i in SECONDARY}


# ---------------------------------------------------------------- search fields preview their results

def test_every_search_field_previews_and_the_script_asks_the_site(site):
    c = site.client("member")
    for path, kind in (("/crafts", "crafts"), ("/bank", "bank"), ("/items", "items"), ("/chat", "chat")):
        page = c.get(path).text
        field = re.search(r'<span class="picker"[^>]*><input type="search" name="q"[^>]*data-suggest="(\w+)"[^>]*><ul class="pick-list" hidden></ul></span>', page)
        assert field and field.group(1) == kind, path
    js = (STATIC / "js" / "app.js").read_text(encoding="utf-8")
    assert '"/api/suggest?in="' in js and "suggest();" in js


def test_the_items_preview_leads_to_the_item(site):
    item = next(i for i, it in catalog.items().items() if len(it.get("name") or "") > 5)
    name = catalog.name_of(item)
    got = site.client("guest").get("/api/suggest", params={"in": "items", "q": name[:5]}).json()
    assert got and all(r["url"].startswith("/item/") and r["title"] and r["note"] for r in got) and len(got) <= 8
    assert all(r["cls"].startswith("item q-") for r in got)
    assert site.client("guest").get("/api/suggest", params={"in": "items", "q": name}).json()[0]["title"] == name


def test_the_crafts_preview_puts_what_the_guild_can_make_first(site):
    g = site.guild
    made = {s for p in g.profs for s in p["recipes"]}
    spell = next(s for s in made if len((catalog.recipes().get(s) or {}).get("name") or "") > 4)
    name = catalog.recipes()[spell]["name"]
    c = site.client("member")
    got = c.get("/api/suggest", params={"in": "crafts", "q": name}).json()
    hit = next(r for r in got if r["title"] == name)
    assert hit["url"] == f"/crafts?recipe={spell}" and "crafter" in hit["note"]
    assert name in text_of(c.get(hit["url"]).text)
    wide = c.get("/api/suggest", params={"in": "crafts", "q": name[:2]}).json()
    known = ["nobody yet" not in r["note"] for r in wide if r["note"] != "profession"]
    assert known == sorted(known, reverse=True), "recipes somebody knows come before the ones nobody knows"
    prof = g.profs[0]["name"]
    by_name = c.get("/api/suggest", params={"in": "crafts", "q": prof[:4]}).json()
    assert {"title": prof, "url": "/crafts?prof=" + prof.replace(" ", "%20"), "note": "profession"} in by_name


def test_the_bank_preview_lists_what_lies_in_the_bank(site):
    slot = next(s for t in site.guild.bank["tabs"] for s in t["slots"] if len(s["name"]) > 4)
    c = site.client("member")
    got = c.get("/api/suggest", params={"in": "bank", "q": slot["name"][:4]}).json()
    hit = next(r for r in got if r["title"] == slot["name"])
    assert "in the bank" in hit["note"] and hit["url"].startswith("/bank?q=")
    assert slot["name"] in text_of(c.get(hit["url"]).text)
    assert c.get("/api/suggest", params={"in": "bank", "q": "zzqqxx"}).json() == []


def test_the_chat_preview_keeps_the_officers_channel_with_the_officers(site):
    lines = site.guild.chat((), "", 0, 5000)
    guild_ts = {r["ts_utc"] for r in lines if r["stream"] == "g"}
    secret = next(r for r in lines if r["stream"] == "o" and r["ts_utc"] not in guild_ts)
    word = secret["text"][:10]
    member, boss = site.client("member"), site.client("officer")
    for more in ({}, {"stream": "o"}, {"stream": "x"}, {"stream": ""}):
        got = member.get("/api/suggest", params={"in": "chat", "q": word, **more}).json()
        assert {r["ts"] for r in got} <= guild_ts, more
    seen = boss.get("/api/suggest", params={"in": "chat", "q": word, "stream": "o"}).json()
    assert seen and not {r["ts"] for r in seen} & guild_ts and all("stream=o" in r["url"] for r in seen)
    line = next(r for r in lines if r["stream"] == "g")
    got = member.get("/api/suggest", params={"in": "chat", "q": line["text"][:12]}).json()
    assert got and len(got) <= 6 and all(r["url"].startswith("/chat?q=") for r in got)
    assert [r["ts"] for r in got] == sorted((r["ts"] for r in got), reverse=True)
    page = member.get(got[0]["url"]).text                                      # the found line is the first one shown
    first = page.split('<div class="line', 2)[1].split("</div>")[0]
    assert got[0]["title"].split(": ", 1)[1].rstrip("…")[:30] in text_of("<div" + first)


def test_a_preview_keeps_its_pages_level(site):
    q = {"q": "ra"}
    assert site.client("stranger").get("/api/suggest", params={"in": "items", **q}).status_code in (303, 403)
    guest, unlinked = site.client("guest"), site.client("unlinked")
    for kind in ("crafts", "bank", "chat"):
        assert guest.get("/api/suggest", params={"in": kind, **q}).json() == [], kind
        assert unlinked.get("/api/suggest", params={"in": kind, **q}).json() == [], kind
    member = site.client("member")
    assert member.get("/api/suggest", params={"in": "admin", **q}).json() == []
    assert member.get("/api/suggest", params={"in": "chat", "q": "r"}).json() == []      # one letter is no search yet


# ---------------------------------------------------------------- the chat starts with the newest line

def test_the_chat_and_homes_chat_start_with_the_newest_line(site):
    c = site.client("member")
    newest = site.guild.chat(("g",), "", 0, 1)[0]
    for path in ("/chat", "/home"):
        page = c.get(path).text
        times = re.findall(r'<div class="line[^>]*><time><time datetime="([^"]+)"', page)
        assert len(times) > 3 and times == sorted(times, reverse=True), path
        first = page.split('<div class="line', 2)[1]
        assert newest["text"] in text_of("<div" + first.split("</div>")[0]), path


# ---------------------------------------------------------------- roster: every column on a phone, main professions

def test_the_roster_keeps_every_column_on_a_phone(site):
    page = site.client("member").get("/roster").text
    table = page.split('<table class="tbl keep" id="roster">')[1].split("</table>")[0]
    assert "hide-s" not in table
    assert "swipe the table sideways" in text_of(page) and "first two stay" not in page
    css = (STATIC / "css" / "base.css").read_text(encoding="utf-8")
    assert ".tbl-wrap { overflow-x: auto; }" in css
    assert re.search(r"@media \(max-width: 759px\) \{ \.tbl\.keep th:first-child, \.tbl\.keep td:first-child \{ position: sticky; left: 0;", css)


def test_the_roster_lists_main_professions_and_the_characters_page_all(site):
    g = site.guild
    assert any(p["secondary"] for p in g.profs) and any(not p["secondary"] for p in g.profs)
    c = site.client("member")
    table = c.get("/roster?sort=profs").text.split('id="roster">')[1].split("</table>")[0]
    words = text_of(table)
    assert not any(name in words for name in SECOND_NAMES)
    main = next(p for p in g.profs if not p["secondary"])
    assert main["name"] in words
    side = next(p for p in g.profs if p["secondary"])
    assert side["name"] in text_of(c.get("/c/" + side["who"]).text)


# ---------------------------------------------------------------- crafts: the most recipes first

def test_each_profession_starts_with_the_member_who_knows_the_most_recipes(site):
    g = site.guild
    page = site.client("member").get("/crafts").text
    cards = page.split('<section class="card"><div class="card-head"><h2>')[1:]
    assert cards
    mixed = 0
    for card in cards:
        name = card.split("</h2>")[0]
        counts = [int(n) for n in re.findall(r'<a class="chip" href="\?who=[^"]*">(\d+)</a>', card.split("</section>")[0])]
        people = [p for p in g.profs if p["name"] == name]
        assert counts == sorted((len(p["recipes"]) for p in people), reverse=True)[:6], name
        by_skill = [len(p["recipes"]) for p in sorted(people, key=lambda p: -(p["skill"] or 0))][:6]
        mixed += counts != by_skill
    assert mixed, "the synthetic guild has a profession where the highest skill is not the most recipes"
