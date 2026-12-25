"""What the second round changed (2026-12-25): the archive's real shapes on Crafts and the roster, the chat for
every member, each member's own roster columns and Home widgets, the Classic look's art and font."""

from __future__ import annotations

import importlib.util
import json
import re
import sqlite3

from site_helpers import REPO, text_of

from amazing_web.archive import PROFESSIONS
from amazing_web.db import DB, SCHEMA
from amazing_web.pages import home, roster

STATIC = REPO / "web" / "amazing_web" / "static"


# ---------------------------------------------------------------- the archive's real shapes

def test_a_profession_has_its_name_and_a_character_without_numbers_still_shows(site):
    g = site.guild
    assert g.profs and {p["name"] for p in g.profs} <= set(PROFESSIONS.values())
    assert {p["who"] for p in g.profs} <= {m["name"] for m in g.members}          # `who` is the character, not `name`
    bare = [p for p in g.profs if p["skill"] is None]
    assert bare, "the synthetic guild has roster-only professions, as the real archive does"
    c = site.client("member")
    page = c.get("/crafts")
    assert page.status_code == 200 and all(name in text_of(page.text) for name in {p["name"] for p in g.profs})
    assert c.get(f"/crafts?prof={bare[0]['name']}").status_code == 200
    r = c.get("/roster?sort=profs")                                              # the roster lists everybody
    row = next(tr for tr in r.text.split("<tr") if bare[0]["who"] in tr)
    assert r.status_code == 200 and bare[0]["name"] in text_of("<tr" + row)


def test_the_roster_shows_the_class_as_a_word_and_no_letter_badges(site):
    page = site.client("member").get("/roster").text
    assert "Hunter" in text_of(page) and "HUNTER" not in page
    assert 'class="avatar' not in page.split("<main")[1]


def test_the_roster_sorts_both_ways_by_every_column(site):
    c = site.client("officer")
    for key in roster.SORTS:
        for way in ("asc", "desc"):
            assert c.get(f"/roster?sort={key}&dir={way}").status_code == 200, (key, way)
    names = lambda html: re.findall(r'<td class="name[^"]*"[^>]*>\s*<a[^>]*>(?:<[^>]+>)*([^<]+)', html)  # noqa: E731
    up, down = names(c.get("/roster?sort=name&dir=asc").text), names(c.get("/roster?sort=name&dir=desc").text)
    assert len(up) > 20 and up == sorted(up, key=str.lower) and down == up[::-1]
    assert c.get("/roster?sort=nonsense&dir=sideways").status_code == 200


# ---------------------------------------------------------------- own columns

def test_a_member_chooses_the_rosters_columns_and_their_order(site):
    c = site.client("member")
    first = c.get("/roster").text
    assert ">Rank<" in first.replace("\n", "") or "Rank" in text_of(first)
    assert "Joined" not in text_of(first.split("<dialog")[0])
    assert site.post(c, "/roster/columns", {"col": ["joined", "class", "nonsense", "discord", "joined"]}).status_code == 303
    assert json.loads(site.db.w1("SELECT prefs FROM users WHERE id=?", (site.uid("member"),))["prefs"])["roster_cols"] == ["joined", "class"]
    head = text_of(c.get("/roster").text.split("<tbody")[0].split("<thead>")[1])
    assert head.split() == ["Character", "Joined", "Class"]
    assert "Rank" in text_of(site.client("lead").get("/roster").text.split("<tbody")[0].split("<thead>")[1])   # only this member's
    assert site.post(c, "/roster/columns", {"reset": "1"}).status_code == 303
    assert "Rank" in text_of(c.get("/roster").text.split("<tbody")[0].split("<thead>")[1])


def test_the_discord_column_is_the_officers(site):
    head = lambda who: text_of(site.client(who).get("/roster").text.split("<tbody")[0].split("<thead>")[1])  # noqa: E731
    assert "Discord" in head("officer") and "Discord" not in head("member")
    c = site.client("member")
    site.post(c, "/roster/columns", {"col": ["discord", "level"]})
    assert "Discord" not in text_of(c.get("/roster").text.split("<tbody")[0].split("<thead>")[1])


# ---------------------------------------------------------------- Home as widgets

def _shown(html: str) -> list[str]:
    return re.findall(r'data-w="(\w+)"', html)


def test_home_shows_the_usual_widgets_until_the_member_arranges_them(site):
    c = site.client("member")
    usual = _shown(c.get("/home").text)
    assert usual[0] == "raid" and "needs" in usual and "chat" in usual
    page = c.get("/home/arrange")
    assert page.status_code == 200 and all(title in text_of(page.text) for title, *_ in home.WIDGETS.values())
    order = ["points", "chat", "raid", "needs"]
    assert site.post(c, "/home/arrange", {"id": order + ["nonsense"], "on": ["points", "chat"], "span_points": "2", "span_chat": "1"}).status_code == 303
    after = c.get("/home").text
    assert [w for w in _shown(after) if w in order] == ["points", "chat"]
    assert re.search(r'span-2"[^>]*data-w="points"', after) and re.search(r'span-1"[^>]*data-w="chat"', after)
    assert "raid" in _shown(site.client("lead").get("/home").text)                 # nobody else's Home changed
    assert site.post(c, "/home/arrange", {"reset": "1"}).status_code == 303
    assert _shown(c.get("/home").text) == usual


def test_a_widget_stays_with_the_level_and_the_switch_it_belongs_to(site):
    guest = _shown(site.client("guest").get("/home").text)
    assert "chat" not in guest and "bank" not in guest and "pulse" not in guest
    c = site.client("guest")
    site.post(c, "/home/arrange", {"id": ["chat", "raid"], "on": ["chat", "raid"]})      # asking does not help
    again = c.get("/home")
    assert again.status_code == 200 and "chat" not in _shown(again.text)
    for who in ("unlinked", "member", "officer", "admin"):
        c = site.client(who)
        site.post(c, "/home/arrange", {"id": list(home.WIDGETS), "on": list(home.WIDGETS)})
        assert c.get("/home").status_code == 200, who


def test_a_web_db_of_the_first_version_gets_the_new_column(tmp_path, site):
    old = tmp_path / "old.db"
    con = sqlite3.connect(old)
    con.executescript("CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL); INSERT INTO settings VALUES('schema','1');"
                      "CREATE TABLE users(id INTEGER PRIMARY KEY, name TEXT NOT NULL DEFAULT '', look TEXT); INSERT INTO users(id, name) VALUES(7, 'Old');")
    con.commit()
    con.close()
    db = DB(site.cfg.archive_db, str(old))
    assert db.w1("SELECT prefs FROM users WHERE id=7")["prefs"] == "{}"
    assert db.w1("SELECT value FROM settings WHERE key='schema'")["value"] == str(SCHEMA) and SCHEMA >= 2
    DB(site.cfg.archive_db, str(old))                                                # a second start changes nothing


# ---------------------------------------------------------------- chat

def test_members_read_the_guild_channel_and_only_officers_the_officers(site):
    g = site.guild
    lines = g.chat((), "", 0, 5000)
    officer_line = next(r for r in lines if r["stream"] == "o")["text"]
    guild_line = next(r for r in lines if r["stream"] == "g" and r["text"] != officer_line)["text"]
    c = site.client("member")
    page = c.get("/chat")
    words = text_of(page.text)
    assert page.status_code == 200 and guild_line in words
    assert 'class="line off"' not in page.text and 'name="stream"' not in page.text
    only_officers = {r["text"] for r in lines if r["stream"] == "o"} - {r["text"] for r in lines if r["stream"] == "g"}
    for way in ("/chat?stream=o", "/chat?stream=", "/chat?stream=x", "/chat?q=" + officer_line[:12]):
        got = c.get(way)
        assert got.status_code == 200 and 'class="line off"' not in got.text, way
        assert not any(t in text_of(got.text) for t in only_officers), way
    assert c.get("/officer/chat").status_code == 403
    assert site.client("unlinked").get("/chat").status_code == 403
    boss = site.client("officer")
    assert 'class="line off"' in boss.get("/chat?stream=o").text and 'name="stream"' in boss.get("/chat").text
    old = boss.get("/officer/chat?q=raid")
    assert old.status_code == 303 and old.headers["location"] == "/chat?q=raid"


def test_a_line_from_an_alt_names_the_main_and_the_guild_channel_has_no_tag(site):
    lines = site.guild.chat(("g",), "", 0, 5000)
    alt = next(r for r in lines if r["main"])
    assert alt["main"] != alt["who"]
    page = site.client("member").get("/chat?q=" + alt["who"]).text
    assert f"({alt['main']})" in text_of(page)
    assert not re.search(r'<small class="chip">\s*(g|Guild)\s*</small>', page)


# ---------------------------------------------------------------- calendar, search

def test_the_calendar_offers_three_ways_onto_a_phone(site):
    page = site.client("member").get("/calendar").text
    assert 'href="webcal://' in page
    assert "https://calendar.google.com/calendar/r?cid=webcal" in page
    assert 'download="amazing.ics"' in page


def test_a_found_character_carries_its_class(site):
    m = next(m for m in site.guild.members if m["class"] and m["in_guild"])
    got = site.client("member").get("/api/search?q=" + m["name"].split()[0]).json()
    hit = next(r for r in got if r["title"] == m["name"])
    assert hit["cls"] == f"cc c-{m['cls']}" and hit["kind"] == m["class_name"]
    css = (STATIC / "css" / "base.css").read_text(encoding="utf-8")
    assert ".palette li a.cc" in css


# ---------------------------------------------------------------- the Classic look

def test_classic_uses_the_hubs_own_art_unchanged():
    spec = importlib.util.spec_from_file_location("web_art", REPO / "tools" / "web-art.py")
    art = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(art)
    assert art.stale() == [], "run: python tools/web-art.py"
    css = (STATIC / "css" / "classic.css").read_text(encoding="utf-8")
    used = set(re.findall(r"img/classic/([\w-]+)\.png", css))
    assert used == set(art.ART), "every copied picture is used, every used picture is copied"


def test_classic_has_one_font_and_it_is_one_we_may_hand_out():
    css = (STATIC / "css" / "base.css").read_text(encoding="utf-8")
    root = css[css.index(":root {"):css.index("}", css.index(":root {"))]
    head, body = re.search(r"--head: ([^;]+);", root).group(1), re.search(r"--body: ([^;]+);", root).group(1)
    assert head.split(",")[0] == body.split(",")[0] == '"Philosopher"'
    fonts = STATIC / "fonts"
    for name in re.findall(r'url\("\.\./fonts/([^"]+)"\)', css):
        assert (fonts / name).is_file(), name
    assert "Open Font License" in (fonts / "OFL-Philosopher.txt").read_text(encoding="utf-8")
    every = css + (STATIC / "css" / "classic.css").read_text(encoding="utf-8") + (STATIC / "css" / "parts.css").read_text(encoding="utf-8")
    assert not re.search(r"friz|morpheus|skurri|arialn", every, re.I)             # the game's fonts stay in the game


def test_every_page_sits_in_the_centred_block_and_classic_changes_classic_only(site):
    page = site.client("member").get("/home").text
    assert '<div class="top-in">' in page and '<div class="frame">' in page
    assert page.index('class="frame"') < page.index('class="rail"') < page.index("<main")
    css = re.sub(r"(?s)/\*.*?\*/", "", (STATIC / "css" / "classic.css").read_text(encoding="utf-8"))
    css = re.sub(r"@media[^{]*\{", "", css)                                         # what is inside a media rule is checked like the rest
    rules = re.findall(r"(?:^|[{}])\s*([^{}]+?)\s*\{", css)
    assert len(rules) > 100
    for rule in rules:
        flat = rule
        while re.search(r"\([^()]*\)", flat):                                       # commas inside :is( ), :where( ) and :not( ) are one selector
            flat = re.sub(r"\([^()]*\)", "", flat)
        assert all(part.strip().startswith(':root[data-look="classic"]') for part in flat.split(",")), rule.strip()[:80]


# ---------------------------------------------------------------- round 3: emblem, pictures, one shape

def test_the_emblem_is_the_flag_alone(site):
    svg = (STATIC / "img" / "crest.svg").read_text(encoding="utf-8")
    assert "<circle" not in svg and "<image" not in svg and "href=\"http" not in svg      # no ring, nothing fetched, our own drawing
    box = [float(n) for n in re.search(r'viewBox="([^"]+)"', svg).group(1).split()]
    assert box[2] < box[3]                                                         # a standing flag, not a round badge
    page = site.client("stranger").get("/").text
    assert 'class="hero-crest"' in page and 'width="112" height="160"' in page
    assert 'src="/static/img/crest.svg' in site.client().get("/").text           # the welcome page before the sign-in
    for name, size in (("icon-192.png", 192), ("icon-512.png", 512)):
        raw = (STATIC / "img" / name).read_bytes()
        assert raw[:8] == b"\x89PNG\r\n\x1a\n" and int.from_bytes(raw[16:20], "big") == int.from_bytes(raw[20:24], "big") == size


def test_the_profile_picture_fills_its_button_and_the_character_picture_is_enlarged():
    base = (STATIC / "css" / "base.css").read_text(encoding="utf-8")
    assert re.search(r"\.icon-btn \{[^}]*padding: 0;", base)                          # a button's own padding pushed the picture aside
    parts = (STATIC / "css" / "parts.css").read_text(encoding="utf-8")
    assert re.search(r"\.render img \{[^}]*height: calc\(var\(--doll-zoom, [\d.]+\) \* 100%\)", parts)
    assert re.search(r"\.render \{[^}]*overflow: hidden", parts)


def test_classic_has_one_shape():
    css = (STATIC / "css" / "classic.css").read_text(encoding="utf-8")
    assert set(re.findall(r"border-radius: ([^;}]+)", css)) <= {"0", "0 !important"}     # no rounded box in Classic
    assert re.search(r"--radius: 0px; --radius-s: 0px;", css)
    block = css[css.index(":where(.btn.primary"):css.index("clip-path")]
    for box in (".btn.ghost", ".chip", "select", "textarea", ".search-btn", ".icon-btn", ".avatar", ".cd", ".badge", ".toast", ".menu", "dialog",
                ".slot", ".seat", ".bankslot", ".cal", ".shot", ".note"):
        assert re.search(re.escape(box) + r"[,\s:)]", block), box
    for piece in ("piece-card.png", "piece-button.png", "piece-well.png", "piece-bar.png"):     # the hub's own cut pieces stay
        assert piece in css
