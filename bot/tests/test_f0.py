"""Sign-up instructions, phase F0 (docs/dev/archive/signup-instructions.md 5): commands answer while a posting round hangs,
every command says "thinking" first, a refused link code is explained to its owner, names come from memory.
Synthetic data only; Discord is faked."""

import asyncio
import threading
import time

import pytest

pytest.importorskip("discord")

import discord as dpy  # noqa: E402
from discord import app_commands  # noqa: E402

from guildledger_bot.community import common  # noqa: E402
from guildledger_bot.community.link import REFUSALS, filter_names  # noqa: E402
from test_client import make_bot, upload_msg  # noqa: E402
from test_link import G, OTHER, T0, USER, env, request  # noqa: E402,F401


def test_a_command_answers_while_a_posting_round_hangs(tmp_path):
    async def go():
        bot = await make_bot(tmp_path)
        release = threading.Event()
        # a posting round stuck on a slow webhook: the background thread is busy for as long as we like
        stuck = asyncio.ensure_future(bot._bg(lambda: release.wait(10)))
        await asyncio.sleep(0.05)
        t = time.monotonic()
        code = await bot._db(bot._links.new_code, 7)          # what /link does first
        names = await bot._db(bot._links.member_names)
        assert len(code) == 8 and isinstance(names, list)
        assert time.monotonic() - t < 1.0
        # an upload is processed on the background thread too: it waits, the command thread does not
        msg = upload_msg(1, "hello")
        handled = asyncio.ensure_future(bot.handle(msg))
        await asyncio.sleep(0.05)
        assert not handled.done()
        assert await bot._db(bot._settings.get, "nothing", "ok") == "ok"
        release.set()
        await stuck
        await handled
        assert msg.reactions == ["✅"]
        n = await bot._db(lambda: bot._archive.db.execute("SELECT COUNT(*) FROM chat").fetchone()[0])
        assert n == 1                                          # the other connection sees the merged row
        await bot.close()
    asyncio.run(go())


class FakeResponse:
    def __init__(self, log):
        self.log, self.done = log, False

    def is_done(self):
        return self.done

    async def defer(self, **kw):
        self.log.append(("defer", kw.get("ephemeral")))
        self.done = True


class FakeInter(dpy.Interaction):
    def __init__(self, log):  # noqa: D401 - no Discord state needed
        self._log = log
        self._resp = FakeResponse(log)

    @property
    def response(self):
        return self._resp


def test_every_command_defers_before_its_own_code_except_forms():
    log = []
    tree = app_commands.CommandTree(dpy.Client(intents=dpy.Intents.none()))

    @tree.command(name="plain", description="x")
    async def plain(inter: dpy.Interaction):
        log.append(("body", inter.response.is_done()))

    group = app_commands.Group(name="setup", description="x")

    @group.command(name="welcome", description="opens a form")
    async def welcome(inter: dpy.Interaction):
        log.append(("form", inter.response.is_done()))
    tree.add_command(group)

    common.defer_all(tree)
    common.defer_all(tree)   # twice is harmless
    asyncio.run(tree.get_command("plain").callback(FakeInter(log)))
    assert log == [("defer", True), ("body", True)]
    log.clear()
    asyncio.run(group.get_command("welcome").callback(FakeInter(log)))
    assert log == [("form", False)]


def test_a_refused_code_is_explained_to_its_owner(env):
    a, links, clock = env
    c1 = links.new_code(USER)
    request(a, "link", "Ann One", code=c1)
    links.process()
    links.answer(links.to_notify()[0].id, USER, True)
    assert links.notices_to_send() == []                       # a link that worked needs no notice
    c2 = links.new_code(OTHER)                                 # OTHER uses a code on USER's character
    request(a, "link", "Ann One", code=c2, rid="other")
    links.process()
    (nid, uid, text), = links.notices_to_send()
    assert uid == OTHER and "already linked to another Discord account" in text and "Ann One" in text
    links.mark_notice(nid, False)                              # private messages closed
    assert links.notices_to_send() == []
    assert links.notices_for(OTHER) == [text]                  # /link shows it once
    assert links.notices_for(OTHER) == []
    # an expired code and an unknown sender explain themselves too; a code nobody owns does not
    c3 = links.new_code(OTHER)
    request(a, "link", "Ann One", code=c3, t=T0 + 1801, rid="late")
    c4 = links.new_code(OTHER)
    request(a, "link", "Stranger Person", code=c4, rid="stranger")
    request(a, "link", "Ann One", code="ZZZZZZZZ", rid="nobody")
    links.process()
    texts = " | ".join(t for _, _, t in links.notices_to_send())
    assert len(links.notices_to_send()) == 2 and "run out (it lasts 30 minutes)" in texts
    assert "not on the guild's member list" in texts
    assert set(REFUSALS) >= {"code expired", "sender is not a current guild member"}


def test_alt_offers_never_send_notices(env):
    a, links, clock = env
    c1 = links.new_code(USER)
    request(a, "link", "Ann One", code=c1)
    links.process()
    links.answer(links.to_notify()[0].id, USER, True)
    request(a, "alt", "Ann One", rid="alt-again")             # every login of a linked character sends one
    links.process()
    assert links.notices_to_send() == []


def test_names_from_memory_start_matches_first_and_ignore_accents():
    names = ["Alice Brook", "Bob Ann", "Zoë Ann", "Annabel", "Hannah"]
    assert filter_names(names, "ann") == ["Annabel", "Bob Ann", "Zoë Ann", "Hannah"]
    assert filter_names(names, "zoe") == ["Zoë Ann"]
    assert filter_names(names, "") == names
    assert len(filter_names([f"N{i}" for i in range(40)], "n")) == 25


class FakeBotForButtons:
    """Every database call checks that Discord was already told "thinking" or "updating"."""

    def __init__(self, inter):
        self.inter = inter
        self.calls = 0

    async def _db(self, fn, *args):
        assert self.inter.response.is_done(), "database call before the first answer"
        self.calls += 1
        return fn(*args)


def test_buttons_answer_before_their_first_database_call(env):
    from guildledger_bot.community.commands import LinkButton
    from guildledger_bot.community.onboarding_ui import CodeButton

    a, links, clock = env
    sent = []

    class Inter(FakeInter):
        guild = None

        def __init__(self):
            super().__init__(sent)
            self.user = type("U", (), {"id": USER})()
            self.followup = type("F", (), {"send": staticmethod(lambda *x, **k: _rec(sent, "followup", x))})()

        client = None   # replaces Interaction's read-only property; set per test below

        async def edit_original_response(self, **kw):
            sent.append(("edit", kw.get("content")))

    async def _rec(log, kind, args):
        log.append((kind, args[0][:20] if args else ""))

    for item in (CodeButton(), LinkButton("no", 12345)):
        inter = Inter()
        bot = FakeBotForButtons(inter)
        bot._links = links
        inter.client = bot
        asyncio.run(item.callback(inter))
        assert bot.calls >= 1 and sent[0][0] == "defer"
        sent.clear()
