"""The matching key (community/instant.py): links at once, but never instead of a proof from the game."""

import asyncio
import sys
from pathlib import Path
from types import SimpleNamespace

import pytest

from guildledger_bot.community import instant
from guildledger_bot.community.instant import Instant, clean, matching_key
from guildledger_bot.community.link import INSTANT, Links

from test_link import G, OTHER, T0, USER, env, request  # noqa: F401 (fixture)

SECRET = "QRSTUVWXYZ23456789AB"


@pytest.fixture
def inst(env):  # noqa: F811
    a, links, clock = env
    guild_key(a, SECRET, T0 - 86400)
    return a, links, clock, Instant(links)


def guild_key(a, secret, t, kid="KEY001"):
    with a.db:
        a.import_links(G, [{"id": f"key|{kid}", "t": t, "k": "key", "code": secret, "tag": kid, "n": "Collector"}], "Col")


def via(links):
    return {r["name"]: r["via_collector"] for r in links.db.execute("SELECT name, via_collector FROM links")}


def test_a_right_key_links_at_once_and_the_code_is_used(inst):
    a, links, clock, i = inst
    code = links.new_code(USER)
    key = matching_key(SECRET, code, "Bob Two")
    answer = i.enter(USER, f" {key[:4].lower()}-{key[4:]} ")
    assert answer.ok and answer.name == "Bob Two"
    assert [c["name"] for c in links.chars(USER)] == ["Bob Two"]
    again = i.enter(USER, key)
    assert not again.ok and "no code" in again.text


def test_the_request_from_the_game_then_proves_it_quietly(inst):
    a, links, clock, i = inst
    code = links.new_code(USER)
    assert i.enter(USER, matching_key(SECRET, code, "Bob Two")).ok
    assert via(links) == {"Bob Two": INSTANT}
    request(a, "link", "Bob Two-Forever", code=code, tag="TAGBOB0001", rid=f"kept|{code}|Bob Two-Forever")
    links.process()
    assert via(links) == {"Bob Two": INSTANT}, "passed on by somebody else: no proof"
    request(a, "link", "Bob Two-Forever", code=code, tag="TAGBOB0001", rid=f"link|{code}|Bob Two-Forever")
    links.process()
    assert via(links) == {"Bob Two": "Collector"}
    assert links.notices_to_send() == [] and links.to_notify() == []
    request(a, "alt", "Bob Two-Forever", tag="TAGBOB0001")
    links.process()   # the account's tag is known: other characters are offered as after any link
    assert "already linked" in links.log[-1]


def test_the_real_player_gets_the_character_back(inst):
    a, links, clock, i = inst
    bad = links.new_code(OTHER)
    assert i.enter(OTHER, matching_key(SECRET, bad, "Bob Two")).ok
    code = links.new_code(USER)
    assert "another Discord account" in i.enter(USER, matching_key(SECRET, code, "Bob Two")).text
    request(a, "link", "Bob Two-Forever", code=code, rid=f"kept|{code}|Bob Two-Forever")
    links.process()
    assert links.to_notify() == [], "a passed-on request does not take a character"
    code = links.new_code(USER)
    request(a, "link", "Bob Two-Forever", code=code, rid=f"link|{code}|Bob Two-Forever")
    links.process()
    (c,) = links.to_notify()
    assert links.answer(c.id, USER, True).startswith("Linked")
    assert [r["name"] for r in links.chars(USER)] == ["Bob Two"] and links.chars(OTHER) == []
    assert links.replaced == [(OTHER, "Bob Two", USER)]
    assert any(u == OTHER and "from their own game" in t for _, u, t in links.notices_to_send())


def test_a_proven_link_is_never_replaced(inst):
    a, links, clock, i = inst
    code = links.new_code(USER)
    request(a, "link", "Bob Two-Forever", code=code, rid=f"link|{code}|Bob")
    links.process()
    links.answer(links.to_notify()[0].id, USER, True)
    other = links.new_code(OTHER)
    assert not i.enter(OTHER, matching_key(SECRET, other, "Bob Two")).ok
    request(a, "link", "Bob Two-Forever", code=other, rid=f"link|{other}|Bob")
    links.process()
    assert links.to_notify() == [] or all(c.discord_user_id == USER for c in links.to_notify())
    assert [r["name"] for r in links.chars(USER)] == ["Bob Two"]


def test_an_officer_is_not_linked_by_a_key(inst):
    a, links, clock, i = inst
    code = links.new_code(USER)
    answer = i.enter(USER, matching_key(SECRET, code, "Ann One"))
    assert not answer.ok and "officer" in answer.text and links.chars(USER) == []
    request(a, "link", "Ann One-Forever", code=code, rid=f"link|{code}|Ann")
    links.process()
    assert len(links.to_notify()) == 1, "the code still works the old way"


def test_three_wrong_keys_close_the_code_for_keys_only(inst):
    a, links, clock, i = inst
    code = links.new_code(USER)
    assert "Check it" in i.enter(USER, "AAAA-AAAA").text
    i.enter(USER, "AAAA-AAAB")
    assert "closed" in i.enter(USER, "AAAA-AAAC").text
    assert not i.enter(USER, matching_key(SECRET, code, "Bob Two")).ok
    request(a, "link", "Bob Two-Forever", code=code, rid=f"link|{code}|Bob")
    links.process()
    assert len(links.to_notify()) == 1


def test_somebody_elses_code_an_old_code_and_an_old_guild_key_do_not_count(inst):
    a, links, clock, i = inst
    code = links.new_code(OTHER)
    links.new_code(USER)
    assert not i.enter(USER, matching_key(SECRET, code, "Bob Two")).ok
    clock.t = T0 + 1801
    assert "no code" in i.enter(OTHER, matching_key(SECRET, code, "Bob Two")).text
    clock.t = T0 + 28 * 86400
    code = links.new_code(USER)
    assert not i.enter(USER, matching_key(SECRET, code, "Bob Two")).ok


def test_the_code_itself_is_explained_and_costs_no_try(inst):
    a, links, clock, i = inst
    code = links.new_code(USER)
    for _ in range(4):
        assert "/gl link" in i.enter(USER, code).text
    assert i.enter(USER, matching_key(SECRET, code, "Bob Two")).ok
    assert clean("ABCD-0000") is None and clean("hello") is None


def test_the_guild_key_is_never_logged(inst):
    a, links, clock, i = inst
    links.process()
    assert not any(SECRET in line for line in links.log)
    assert a.db.execute("SELECT processed FROM link_rows WHERE kind='key'").fetchone()[0] == 1


def test_the_addon_calculates_the_same(inst):
    sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "addon" / "tests"))
    game = pytest.importorskip("game")
    ns = game.Game(role="member").W.ns
    for name in ("Bob Two", "Bob", "Zoë Übermut", "Ann-Marie One"):
        assert ns.Key.Calculate(SECRET, "ABCD2345", name).replace("-", "") == matching_key(SECRET, "ABCD2345", name)


def test_a_private_message_with_a_key_is_answered_and_nothing_else(inst):
    pytest.importorskip("discord")
    from guildledger_bot.community import commands, instant_ui
    a, links, clock, i = inst
    sent, after = [], []

    class Channel:
        async def send(self, text, **kw):
            sent.append(text)

    async def run(fn, *args):
        return fn(*args)

    async def ops(text):
        after.append(text)

    async def after_link(bot, uid, interaction=None):
        after.append(uid)
    bot = SimpleNamespace(_db=run, _instant=i, ops_line=ops)
    old, commands.after_link = commands.after_link, after_link
    try:
        code = links.new_code(USER)
        for text in ("hello there", "thanks", "", matching_key(SECRET, code, "Bob Two")):
            msg = SimpleNamespace(author=SimpleNamespace(id=USER, bot=False), content=text, channel=Channel())
            asyncio.run(instant_ui.private_message(bot, msg))
    finally:
        commands.after_link = old
    assert len(sent) == 1 and sent[0].startswith("Linked: Bob Two")
    assert after[-1] == USER and "matching key" in after[0]
    assert instant.MAX_TRIES == 3
