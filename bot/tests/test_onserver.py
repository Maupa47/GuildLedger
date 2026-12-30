"""Who is on the Discord server, for the website's door (onserver.py)."""

from __future__ import annotations

import asyncio
from types import SimpleNamespace

import pytest

from guildledger_bot.client import LedgerBot
from guildledger_bot.community.onserver import OnServer, on_server_round
from guildledger_bot.store import Archive

SERVER = 5


def person(uid, bot=False):
    return SimpleNamespace(id=uid, bot=bot, guild=SimpleNamespace(id=SERVER))


@pytest.fixture
def bot(tmp_path):
    clock = SimpleNamespace(t=1000)
    store = OnServer(Archive(tmp_path / "a.db"), now=lambda: clock.t)
    server = SimpleNamespace(id=SERVER, chunked=True, members=[person(1), person(2), person(3, bot=True)])

    async def db(fn, *args):
        return fn(*args)

    async def nothing(*_):
        return None
    return SimpleNamespace(cfg=SimpleNamespace(server_id=SERVER), intents=SimpleNamespace(members=True), clock=clock,
                           server=server, get_guild=lambda _: server, _db=db, _on_server=store, _signup=object(),
                           _collectors=SimpleNamespace(is_chat_only=lambda uid: False),
                           _on_server_at=float("-inf"), sync_roles=nothing, setting_bool=nothing)


def rows(bot):
    return dict(bot._on_server.db.execute("SELECT user_id, since FROM server_members"))


def round_(bot):
    bot._on_server_at = float("-inf")
    asyncio.run(on_server_round(bot))


def test_people_without_bots_and_since_stays(bot):
    round_(bot)
    assert rows(bot) == {1: 1000, 2: 1000}
    bot.clock.t = 2000
    bot.server.members = [person(2), person(4)]
    round_(bot)
    assert rows(bot) == {2: 1000, 4: 2000}


@pytest.mark.parametrize("broken", ["half list", "no intent", "nobody", "server unknown"])
def test_an_uncertain_list_never_empties_the_table(bot, broken):
    round_(bot)
    bot.server.members = [] if broken == "nobody" else [person(1)]
    bot.server.chunked = broken != "half list"
    bot.intents.members = broken != "no intent"
    if broken == "server unknown":
        bot.get_guild = lambda _: None
    round_(bot)
    assert set(rows(bot)) == {1, 2}


def test_joins_and_leaves_are_written_at_once(bot):
    round_(bot)
    asyncio.run(LedgerBot.on_member_join(bot, person(9)))
    asyncio.run(LedgerBot.on_member_join(bot, person(8, bot=True)))
    asyncio.run(LedgerBot.on_raw_member_remove(bot, SimpleNamespace(guild_id=SERVER, user=person(1))))
    asyncio.run(LedgerBot.on_raw_member_remove(bot, SimpleNamespace(guild_id=6, user=person(2))))
    assert set(rows(bot)) == {2, 9}
