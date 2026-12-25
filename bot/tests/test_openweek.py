"""The linking week (openweek.py, openweek_ui.py) and the role swap when somebody links (roles.py)."""

from __future__ import annotations

import asyncio
from datetime import datetime
from types import SimpleNamespace
from zoneinfo import ZoneInfo

import discord as dpy
import pytest
from discord import app_commands
from test_signup import ANN, BOB, CAT, link
from test_signup_ui import DAY, VERIFIED, Person, env, http  # noqa: F401  (env is a fixture)

from guildledger_bot.community import onboarding_ui, openweek, openweek_ui
from guildledger_bot.community.openweek import CLOSED, CLOSING, OPEN, REOPENING, OpenWeek

OLD, TZ = 77, ZoneInfo("Europe/Zurich")
NOON = int(datetime(2026, 12, 28, 19, 0, tzinfo=TZ).timestamp())
ENDS = int(datetime(2027, 1, 4, 20, 0, tzinfo=TZ).timestamp())


class OldRole:
    """The old member role; its members are whoever holds it, as in discord.py."""
    id, name, managed = OLD, "Guild Member", False

    def __init__(self, guild, position=5):
        self.guild, self.position = guild, position

    mention = "<@&77>"

    @property
    def members(self):
        return [p for p in self.guild.people.values() if self in p.roles]

    def is_default(self):
        return False

    def __ge__(self, other):
        return self.position >= other.position


@pytest.fixture
def world(env):  # noqa: F811
    a, bot, clock = env
    clock.t = NOON
    bot.cfg.timezone = "Europe/Zurich"
    bot.intents = SimpleNamespace(members=True)
    bot._week, bot._week_at = OpenWeek(a, now=clock), float("-inf")
    old = OldRole(bot.guild)
    bot.guild.roles.append(old)
    for u in (ANN, BOB, CAT):
        p = Person(bot.guild, u)
        p.bot = False
        p.roles.append(old)
    s = bot._settings
    s.set("week.role", OLD), s.set("week.ends", ENDS), s.set("week.state", OPEN)
    return SimpleNamespace(a=a, bot=bot, clock=clock, old=old, p=bot.guild.people, s=s)


def rounds(w, n=1):
    for _ in range(n):
        w.bot._week_at = float("-inf")
        asyncio.run(openweek_ui.week_round(w.bot))


def looks(w):
    return {r[0] for r in w.a.db.execute("SELECT user_id FROM open_week WHERE holds=1")}


def test_linking_swaps_the_old_role_for_the_new_one(world):
    w = world
    rounds(w)
    assert looks(w) == {ANN, BOB, CAT}
    link(w.bot._links, w.a, ANN, "P-ANN", "Ann One")
    asyncio.run(w.bot.sync_roles(ANN))
    assert "Verified" in w.p[ANN].names() and "Guild Member" not in w.p[ANN].names()
    assert w.p[ANN].nick == "Ann One"
    rounds(w)
    assert looks(w) == {BOB, CAT}


def test_naming_a_character_keeps_the_old_role(world):
    w = world
    w.bot._signup.answer_class(BOB, "g", "P-BOB", "WARLOCK")
    w.bot._signup.set_guest(CAT)
    for u in (BOB, CAT):
        asyncio.run(w.bot.sync_roles(u))
        assert "Guild Member" in w.p[u].names()


def test_the_old_role_stays_when_the_new_one_is_missing(world):
    w = world
    w.bot.guild.roles = [r for r in w.bot.guild.roles if r.id != VERIFIED]
    link(w.bot._links, w.a, ANN, "P-ANN", "Ann One")
    asyncio.run(w.bot.sync_roles(ANN))
    assert "Guild Member" in w.p[ANN].names()


def test_three_reminders_slowly_and_never_at_night(world):
    w = world
    link(w.bot._links, w.a, ANN, "P-ANN", "Ann One")
    w.p[CAT].dms = False
    rounds(w)
    assert len(w.p[BOB].got) == 1 and w.p[ANN].got == [] and f"<t:{ENDS}:F>" in w.p[BOB].got[0]
    rounds(w, 3)
    assert len(w.p[BOB].got) == 1, "once per reminder"
    assert (c := w.bot._week.counts()).blocked == 1 and c.reminded == 1 and c.waiting == 2
    w.clock.t = ENDS - 73 * 3600 - 60
    rounds(w)
    assert len(w.p[BOB].got) == 1
    w.clock.t += 120                      # Friday 19:01
    rounds(w)
    assert len(w.p[BOB].got) == 2
    w.clock.t = ENDS - 25 * 3600 + 4 * 3600   # Sunday 23:00
    rounds(w)
    assert len(w.p[BOB].got) == 2, "quiet at night"
    w.clock.t += 10.5 * 3600              # Monday 09:30
    rounds(w)
    assert len(w.p[BOB].got) == 3


def test_stop_reminding_me(world):
    w = world
    inter = SimpleNamespace(client=w.bot, user=w.p[BOB], guild=None, said=[])

    async def defer(**kw): pass
    async def send(text, **kw): inter.said.append(text)
    inter.response, inter.followup = SimpleNamespace(defer=defer), SimpleNamespace(send=send)
    asyncio.run(openweek_ui.StopButton().callback(inter))
    rounds(w)
    assert w.p[BOB].got == [] and looks(w) == {ANN, BOB, CAT} and "No more reminders" in inter.said[0]


def test_when_discord_is_busy_the_person_is_tried_again(world):
    w = world
    good = w.p[ANN].send

    async def busy(*a, **k):
        raise http(dpy.HTTPException, 500)
    w.p[ANN].send = busy
    rounds(w)
    w.p[ANN].send = good
    rounds(w, 2)
    assert len(w.p[ANN].got) == 1


def test_nothing_ends_by_itself(world):
    w = world
    w.clock.t = ENDS + 3 * DAY
    rounds(w, 3)
    assert looks(w) == {ANN, BOB, CAT} and all("Guild Member" in p.names() for p in w.p.values())
    assert len(w.bot.officers.sent) == 1 and "/setup week end" in w.bot.officers.sent[0][0]


def test_an_incomplete_member_list_changes_nothing(world):
    w = world
    rounds(w)
    w.bot.guild.chunked = False
    for p in w.p.values():
        p.roles = []
    rounds(w)
    assert looks(w) == {ANN, BOB, CAT}


def test_end_and_undo(world):
    w = world
    rounds(w)
    link(w.bot._links, w.a, ANN, "P-ANN", "Ann One")   # linked, roles not changed yet
    w.s.set("week.state", CLOSING)
    w.bot._week.shut()
    assert looks(w) == set()
    rounds(w, 2)
    assert w.s.get("week.state") == CLOSED and w.bot._week.taken() == sorted([BOB, CAT])
    assert not any("Guild Member" in p.names() for p in w.p.values()) and "Verified" in w.p[ANN].names()
    assert "2 member(s)" in w.bot.officers.sent[-1][0]
    link(w.bot._links, w.a, BOB, "P-BOB", "Bob Two")
    w.s.set("week.state", REOPENING)
    rounds(w, 2)
    assert w.s.get("week.state") == OPEN and looks(w) == {CAT}
    assert "Guild Member" in w.p[CAT].names() and "Guild Member" not in w.p[BOB].names()


# ------------------------------------------------------------------ the commands

def command(w, name, **kw):
    """Runs /setup week <name> and returns what it answered."""
    setup = app_commands.Group(name="setup", description="x")
    openweek_ui.register_week(w.bot, setup)
    cmd = next(c for c in setup.walk_commands() if c.name == name)
    said = []

    async def send(text, **k): said.append(text)
    w.bot.guild.me = SimpleNamespace(top_role=SimpleNamespace(position=9))
    inter = SimpleNamespace(guild=w.bot.guild, response=SimpleNamespace(is_done=lambda: True),
                            followup=SimpleNamespace(send=send))
    asyncio.run(cmd.callback(inter, **kw))
    return said[0]


@pytest.fixture
def roles_with_positions(world):
    for r in world.bot.guild.roles:
        if r.id != OLD:
            r.position, r.mention = 3, f"<@&{r.id}>"
            type(r).__ge__ = lambda s, o: s.position >= o.position
    world.s.set("week.state", None)
    yield world
    del type(world.bot.guild.get_role(VERIFIED)).__ge__


def test_start_shows_first_and_acts_only_when_sure(roles_with_positions):
    w = roles_with_positions
    text = command(w, "start", role=w.old, ends="2027-01-04 20:00")
    assert "nothing has happened" in text and "3 member(s)" in text and "Get my link code" not in w.p[BOB].got
    assert w.s.get("week.state") is None and len(text) < 1990
    text = command(w, "start", role=w.old, ends="2027-01-04 20:00", sure=True)
    assert w.s.get("week.state") == OPEN and w.s.get("week.ends") == ENDS and looks(w) == {ANN, BOB, CAT}
    assert "not linked yet: 3" in command(w, "status")
    assert "Nothing has happened" in command(w, "end") and w.s.get("week.state") == OPEN
    command(w, "end", sure=True)
    assert w.s.get("week.state") == CLOSING and looks(w) == set()
    command(w, "undo")
    assert w.s.get("week.state") == REOPENING


def test_start_refuses_what_cannot_work(roles_with_positions):
    w = roles_with_positions
    for ends in ("tomorrow", "2026-12-28 20:00", "2028-01-01 20:00"):
        assert "one to 31 days" in command(w, "start", role=w.old, ends=ends, sure=True)
    w.s.set("gate.role", OLD)
    w.bot.intents.members = False
    w.old.position = 20
    text = command(w, "start", role=w.old, ends="2027-01-04 20:00", sure=True)
    assert "Not started" in text and "Server Members Intent" in text and "Verify" in text and "above" in text
    w.bot._links.set_verified_role(OLD)
    assert "role of their own" in command(w, "start", role=w.old, ends="2027-01-04 20:00", sure=True)
    assert w.s.get("week.state") is None


def test_the_buttons():
    assert [c.item.label for c in onboarding_ui.gate_view(True).children] == ["Verify", "Get my link code"]
    assert [c.item.label for c in openweek_ui.reminder_view().children] == ["Get my link code", "Stop reminding me"]
    assert openweek.parse_end(" 2027-01-04   20:00 ", TZ) == ENDS
    assert openweek.stage(ENDS, ENDS) == 0


def test_a_member_above_the_bot_keeps_their_name_and_gets_the_roles(world):
    w = world
    w.bot.guild.me = SimpleNamespace(top_role=5)
    w.p[ANN].top_role = 9
    link(w.bot._links, w.a, ANN, "P-ANN", "Ann One")
    assert asyncio.run(w.bot.sync_roles(ANN)) is None
    assert w.p[ANN].nick is None and "Verified" in w.p[ANN].names()
