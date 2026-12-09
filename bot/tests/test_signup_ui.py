"""Sign-up, phases F2 to F4: the conversation, the roles, where characters are shown. Discord is faked; every click
goes through a fresh button object, as after a restart. Synthetic data only."""

import asyncio
import re
from types import SimpleNamespace

import pytest

dpy = pytest.importorskip("discord")

from guildledger_bot.community import commands, onboarding_ui, roles, setup, signup_ui, titles  # noqa: E402
from guildledger_bot.community.directory import Directory  # noqa: E402
from guildledger_bot.community.link import Links  # noqa: E402
from guildledger_bot.community.onboarding import Gate  # noqa: E402
from guildledger_bot.community.rolemenus import RoleMenus  # noqa: E402
from guildledger_bot.community.settings import Settings  # noqa: E402
from guildledger_bot.community.signup import Signup  # noqa: E402
from guildledger_bot.store import Archive  # noqa: E402
from test_signup import ANN, BOB, CAT, G, ROSTER, T0, Clock, link, member  # noqa: E402

MEMBER, VERIFIED, GUEST, RANK = 10, 11, 12, 13
OFFICERS, DAY = 900, 86400


def http(kind, status):
    return kind(SimpleNamespace(status=status, reason="x"), "no")


class Role(SimpleNamespace):
    def __init__(self, rid, name, **kw):
        super().__init__(id=rid, name=name, permissions=dpy.Permissions.none(), members=[], **kw)

    async def delete(self, reason=None):
        self.guild.roles.remove(self)


class Guild:
    def __init__(self):
        self.roles, self.people, self.owner_id, self.chunked = [], {}, 1, True
        for rid, name in ((MEMBER, "Member"), (VERIFIED, "Verified"), (GUEST, "Guest"), (RANK, "Raider")):
            self.roles.append(Role(rid, name, guild=self))

    def get_role(self, i):
        return next((r for r in self.roles if r.id == i), None)

    def get_member(self, uid):
        return self.people.get(uid)

    async def fetch_member(self, uid):
        raise http(dpy.NotFound, 404)

    async def create_role(self, name, permissions, mentionable, reason, colour=None):
        assert permissions.value == 0 and mentionable is False
        r = Role(1000 + len(self.roles), name, guild=self, colour=colour)
        self.roles.append(r)
        return r


class Person:
    def __init__(self, guild, uid, dms=True):
        self.guild, self.id, self.roles, self.nick, self.dms, self.got = guild, uid, [], None, dms, []
        self.display_name, self.created_at = f"user{uid}", None
        guild.people[uid] = self

    async def add_roles(self, *rs, reason=None):
        self.roles += rs

    async def remove_roles(self, *rs, reason=None):
        self.roles = [r for r in self.roles if r not in rs]

    async def edit(self, nick=None, reason=None):
        self.nick = nick

    async def send(self, text, **kw):
        if not self.dms:
            raise http(dpy.Forbidden, 403)
        self.got.append(text)

    def names(self):
        return {r.name for r in self.roles}


class Channel:
    def __init__(self):
        self.sent = []

    async def send(self, text, view=None, allowed_mentions=None):
        self.sent.append((text, view))


class Bot:
    def __init__(self, a, clock):
        self.cfg = SimpleNamespace(server_id=1, grace_days=7, verified_role_id=VERIFIED, rank_roles={"Member": RANK},
                                   set_nickname=True)
        self._settings, self._menus, self._links = Settings(a), RoleMenus(a), Links(a, now=clock)
        self._signup, self._gate = Signup(a, now=clock), Gate(a, now=clock)
        self._titles, self._directory = titles.TitleRoles(a, now=clock), Directory(a, now=clock)
        self._settings.set("gate.role", MEMBER)
        self._settings.set("signup.on", True)
        self._settings.set("signup.guest_role", GUEST)
        self._settings.set("signup.officer_channel", OFFICERS)
        self._settings.set("signup.class_roles", True)
        self._owner_nick_logged, self._menu_refusal_logged = set(), False
        self.ops, self.guild, self.officers, self.db_calls, self.db = [], Guild(), Channel(), 0, a.db

    async def _db(self, fn, *args):
        self.db_calls += 1
        return fn(*args)

    async def ops_line(self, text):
        self.ops.append(text)

    async def setting(self, key, default=None):
        return self._settings.get(key, default)

    async def setting_bool(self, key, default=False):
        return self._settings.get_bool(key, default)

    async def sync_roles(self, uid):
        return await roles.sync_roles(self, uid)

    def get_guild(self, i):
        return self.guild

    def get_channel(self, i):
        return self.officers if i == OFFICERS else None

    def get_user(self, uid):
        return self.guild.people.get(uid)

    async def fetch_user(self, uid):
        raise http(dpy.NotFound, 404)


class Inter:
    """One interaction: what it answered ends up in text/view (the message) and followups."""

    def __init__(self, bot, user, values=(), officer=False):
        self.client, self.user, self.guild = bot, user, bot.guild
        self.data = {"values": list(values)}
        self.permissions = SimpleNamespace(manage_roles=officer, administrator=False)
        self.text = self.view = self.modal = None
        self.followups = []
        self.response, self.followup = self, SimpleNamespace(send=self._followup)
        self._done = False

    def is_done(self):
        return self._done

    async def defer(self, **kw):
        assert not self._done
        self._done = True

    async def send_modal(self, modal):
        assert not self._done
        self._done, self.modal = True, modal

    async def send_message(self, text, **kw):
        self._done = True
        self.followups.append(text)

    async def edit_original_response(self, content=None, view=None, allowed_mentions=None):
        assert self._done
        self.text, self.view = content, view

    async def _followup(self, text, view=None, **kw):
        self.followups.append(text)
        self.text, self.view = text, view


ITEMS = [signup_ui.SignupButton, signup_ui.Menu, signup_ui.PendingButton, onboarding_ui.VerifyButton,
         onboarding_ui.PickButton, onboarding_ui.CodeButton, commands.LinkButton]


class World:
    """One person talking to the bot."""

    def __init__(self, bot, uid, dms=True):
        self.bot, self.person = bot, bot.guild.get_member(uid) or Person(bot.guild, uid, dms)
        self.text, self.view, self.last = "", None, None

    def see(self, inter):
        self.last, self.text, self.view = inter, inter.text, inter.view
        for x in self.view.children if self.view else []:   # what Discord accepts
            assert len(x.item.custom_id) <= 100
        return self

    def ids(self):
        return [c.item.custom_id for c in self.view.children] if self.view else []

    def labels(self):
        return [getattr(c.item, "label", None) for c in self.view.children] if self.view else []

    async def _fresh(self, cid, inter):
        """The handler found by custom_id alone, as discord.py does it after a restart."""
        for cls in ITEMS:
            m = re.fullmatch(cls.__discord_ui_compiled_template__, cid)
            if m:
                shown = next((c.item for c in self.view.children if c.item.custom_id == cid), None) if self.view else None
                shown = shown or SimpleNamespace(label="?", placeholder="", options=[])
                return await cls.from_custom_id(inter, shown, m)
        raise AssertionError(f"nothing handles {cid}")

    async def verify(self):
        inter = Inter(self.bot, self.person)
        await onboarding_ui.VerifyButton().callback(inter)
        return self.see(inter)

    async def click(self, what, *values):
        cid = next((c.item.custom_id for c in self.view.children
                    if what in (c.item.custom_id, getattr(c.item, "label", None))), None)
        assert cid, f"no {what!r} in {self.labels()} {self.ids()}"
        inter = Inter(self.bot, self.person, values)
        await (await self._fresh(cid, inter)).callback(inter)
        return self.see(inter)

    async def name(self, button, text):
        """A button that opens the form, then the form comes back."""
        cid = next(c.item.custom_id for c in self.view.children if c.item.label == button)
        inter, before = Inter(self.bot, self.person), self.bot.db_calls
        await (await self._fresh(cid, inter)).callback(inter)
        assert inter.modal is not None and self.bot.db_calls == before, "no database call before the form"
        back = Inter(self.bot, self.person)
        inter.modal.name._value = text
        await inter.modal.on_submit(back)
        return self.see(back)

    async def bot_check(self):
        await self.verify()
        assert "press **the" in self.text
        i = self.bot.db.execute("SELECT answer FROM gate_tasks WHERE user_id=?", (self.person.id,)).fetchone()[0]
        return await self.click(f"gl:gate:pick:{i}")

    async def claim(self, button, text, token):
        await self.name(button, text)
        await self.click("gl:su:hit0")
        return await self.click("gl:sum:class", token)


@pytest.fixture
def env(tmp_path):
    a = Archive(tmp_path / "a.db")
    clock = Clock()
    bot = Bot(a, clock)
    with a.db:
        a.import_roster(G, T0, ROSTER)
    yield a, bot, clock
    a.close()


def roster(a, rows, t):
    with a.db:
        a.import_roster(G, t, rows)


# ------------------------------------------------------------------ F2: the conversation

def test_the_whole_way_in(env):
    a, bot, clock = env

    async def go():
        w = World(bot, ANN)
        bot._menus.preset("languages")
        bot._menus.preset("interests")
        await w.bot_check()
        assert "Who are you?" in w.text and w.labels() == ["I play in the guild", "I am a guest"]
        assert w.person.roles == [], "the check gives no role"
        await w.name("I play in the guild", "ann")
        assert w.labels()[0] == "Ann One (level 30)" and "Not on the list" in w.labels()
        assert "mage" not in (w.text + "".join(filter(None, w.labels()))).lower(), "never the class"
        await w.click("Ann One (level 30)")
        assert "which class" in w.text
        options = [o.label for o in w.view.children[0].item.options]
        assert options == sorted(options) and "Mage" in options
        await w.click("gl:sum:class", "MAGE")
        assert "is yours" in w.text and w.labels() == ["Continue", "Add another character"]
        await w.claim("Add another character", "bob", "WARLOCK")
        assert "Bob Seven" in w.text and "Ann One** (main)" in w.text
        await w.click("Continue")
        assert w.ids() == ["gl:sum:rm-languages", "gl:sum:rm-interests", "gl:su:finish"]
        await w.click("gl:sum:rm-languages", "Deutsch")
        assert [o.value for o in w.view.children[0].item.options if o.default] == ["Deutsch"]
        assert w.person.names() == {"Deutsch"}
        await w.click("Finish")
        assert "You are in" in w.text and "Discord guild chat" in w.text
        assert w.person.names() == {"Deutsch", "Member", "Mage"}
        assert w.person.nick == "Ann One" and "/gl link" in w.person.got[0]
        assert bot.guild.roles[-1].colour.value == 0x3FC7EB
        # Verify again: the summary
        await w.verify()
        assert "not verified" in w.text
        assert w.labels() == ["Add a character", "Change main", "Change roles", "Get my link code"]
        await w.click("Change main")
        await w.click("gl:sum:main", "Bob Seven")
        assert "Main character: Bob Seven" in w.text
        assert w.person.names() == {"Deutsch", "Member", "Warlock"} and w.person.nick == "Bob Seven"
        await w.click("Change roles")
        await w.click("Done")
        assert "Your characters" in w.text and len(w.person.got) == 1, "the welcome goes out once"
        await w.claim("Add a character", "hanna", "SHAMAN")
        assert "Hanna Six" in w.text and "Change main" in w.labels()
    asyncio.run(go())


def test_verify_continues_at_every_step(env):
    a, bot, clock = env

    async def go():
        bot._menus.preset("interests")
        w = World(bot, ANN)
        await w.bot_check()
        for step in (lambda: w.name("I play in the guild", "ann"), lambda: w.click("gl:su:hit0"),
                     lambda: w.click("gl:sum:class", "MAGE"), lambda: w.click("Continue"), lambda: w.click("Finish")):
            before = w.labels(), w.ids()
            await World.verify(w)
            assert (w.labels(), w.ids()) == before
            await step()
    asyncio.run(go())


def test_guest_path_and_coming_back(env):
    a, bot, clock = env

    async def go():
        w = World(bot, CAT)
        await w.bot_check()
        await w.click("I am a guest")
        assert w.person.names() == {"Guest"} and w.labels() == ["I play in the guild now"]
        await w.claim("I play in the guild now", "hanna", "SHAMAN")
        await w.click("Continue")   # no menus set up: straight to the end
        assert w.person.names() == {"Member", "Shaman"}, "Guest goes when Member comes"
        assert not bot._signup.is_guest(CAT)
    asyncio.run(go())


def test_closed_messages_show_the_welcome_in_place(env):
    a, bot, clock = env

    async def go():
        w = World(bot, ANN, dms=False)
        await w.bot_check()
        await w.claim("I play in the guild", "ann", "MAGE")
        await w.click("Continue")
        assert any("/gl link" in t for t in w.last.followups)
    asyncio.run(go())


def test_wrong_class_taken_protected(env):
    a, bot, clock = env

    async def go():
        w = World(bot, ANN)
        await w.bot_check()
        await w.claim("I play in the guild", "ann", "ROGUE")
        assert "one more try" in w.text and "gl:sum:class" in w.ids() and "Mage" not in w.text
        await w.click("gl:sum:class", "DRUID")
        assert "24 hours" in w.text and "wrong class twice" in bot.officers.sent[-1][0]
        await w.click("gl:su:hit0")
        assert "closed for you" in w.text
        await w.name("Search again", "gilda")
        await w.click("gl:su:hit0")
        assert "needs the in-game link" in w.text and "Get my link code" in w.labels()
        b = World(bot, BOB)
        await b.bot_check()
        await b.claim("I play in the guild", "bob", "WARLOCK")
        await w.name("Search again", "bob")
        await w.click("gl:su:hit0")
        assert "already taken" in w.text
        for who in ("hanna", "andy"):
            await w.claim("Search again", who, "MAGE")
            await w.click("gl:sum:class", "MAGE")
        assert "closed for you for a day" in w.text and "Search again" not in w.labels()
        await w.verify()
        assert "closed for you for a day" in w.text
        clock.t += DAY + 60
        await w.verify()
        assert "closed" not in w.text
    asyncio.run(go())


def test_not_on_the_list_and_the_officers(env):
    a, bot, clock = env

    async def press(view, i, officer):
        inter = Inter(bot, Person(bot.guild, 5), officer=officer)
        await view.children[i].callback(inter)
        return inter

    async def go():
        w = World(bot, CAT)
        await w.bot_check()
        await w.name("I play in the guild", "Newcomer Nine")
        assert "Nobody called" in w.text
        await w.click("Not on the list")
        await w.click("gl:sum:new", "MAGE")
        assert "waits for an officer" in w.text and w.person.names() == {"Guest"}
        text, view = bot.officers.sent[-1]
        assert "Newcomer Nine" in text and "Mage" in text
        inter = await press(view, 0, officer=False)
        assert "Only officers" in inter.followups[0] and w.person.names() == {"Guest"}
        inter = await press(view, 0, officer=True)
        assert "Approved" in inter.text and w.person.names() == {"Member"} and "you are in" in w.person.got[-1]
        assert "settled" in (await press(view, 1, officer=True)).followups[0]
        await w.verify()
        assert "approved, waits" in w.text
        roster(a, ROSTER + [member("P-NEW", "Newcomer Nine", "MAGE")], T0 + 60)
        await signup_ui.after_upload(bot)
        assert w.person.names() == {"Member", "Mage"}
        # a second one, declined: stays a guest
        d = World(bot, BOB)
        await d.bot_check()
        await d.name("I play in the guild", "Invented Ten")
        await d.click("Not on the list")
        await d.click("gl:sum:new", "MAGE")
        await press(bot.officers.sent[-1][1], 1, officer=True)
        assert d.person.names() == {"Guest"}
        await d.verify()
        assert d.labels() == ["I play in the guild now"]
    asyncio.run(go())


def test_not_on_the_list_cannot_get_round_the_class_question(env):
    a, bot, clock = env

    async def go():
        w = World(bot, ANN)
        await w.bot_check()
        await w.name("I play in the guild", "Otto  Officer")
        await w.click("Not on the list")
        assert "press its name" in w.text
        assert bot._signup.ask_pending(ANN, "otto officer", "PRIEST")[0] is None
    asyncio.run(go())
    s = bot._signup
    s.add_pending(ANN, "Otto Officer", "PRIEST")        # even if it were there: a protected rank needs the link
    s._lock(ANN, G, "P-ANN")
    s.add_pending(ANN, "Ann One", "MAGE")               # closed after two wrong answers
    assert s.resolve_pending() == []
    assert [s.ask_pending(BOB, f"New {i} Name", "MAGE")[0] is not None for i in range(4)] == [True] * 3 + [False]


def test_old_buttons_do_no_harm(env):
    a, bot, clock = env

    async def go():
        w = World(bot, ANN)
        await w.bot_check()
        old = w.view
        await w.claim("I play in the guild", "ann", "MAGE")
        await w.click("Continue")
        w.view = old
        await w.click("I am a guest")
        assert w.person.names() == {"Member", "Mage"} and not bot._signup.is_guest(ANN)
        for act in ("hit4", "new", "back", "again", "next", "finish", "main", "roles"):
            inter = Inter(bot, w.person)
            await signup_ui.SignupButton(act).callback(inter)
            assert inter.text
        x = World(bot, CAT)
        for act in ("hit4", "new", "back", "again", "next", "finish", "main", "roles"):
            inter = Inter(bot, x.person)
            await signup_ui.SignupButton(act).callback(inter)
            assert "Who are you" in inter.text
        assert x.person.roles == []
    asyncio.run(go())


def test_a_member_from_before_sees_the_question_and_a_linked_one_the_summary(env):
    a, bot, clock = env

    async def go():
        w = World(bot, ANN)
        w.person.roles.append(bot.guild.get_role(MEMBER))
        await bot.sync_roles(ANN)
        assert w.person.names() == {"Member"}, "rule 7: no record, untouched"
        await w.verify()
        assert "Who are you" in w.text
        link(bot._links, a, BOB, "P-BOB", "Bob Seven")
        b = World(bot, BOB)
        bot._links._notice(BOB, "Your code was late.")
        bot._links.mark_notice(1, False)
        with a.db:
            bot._links._open_confirm(BOB, G, "P-HAN", "Hanna Six", None, "X", "c")
        await b.verify()
        assert "verified" in b.text and "Your code was late." in b.text and "Hanna Six" in b.text
        assert {"Confirm", "Not me"} <= set(b.labels())
    asyncio.run(go())


def test_role_that_cannot_be_given_is_told(env):
    a, bot, clock = env
    bot._settings.set("gate.role", 4711)

    async def go():
        w = World(bot, ANN)
        await w.bot_check()
        await w.claim("I play in the guild", "ann", "MAGE")
        await w.click("Continue")
        assert "could not set your roles" in w.text and "no longer exists" in bot.officers.sent[-1][0]
    asyncio.run(go())


def test_setup_line():
    assert "no role set" in setup.signup_line({}) and "index 0 to 1" in setup.signup_line({})
    assert "none" in setup.signup_line({"signup.protected_rank_index": -1, "signup.guest_role": 5})


# ------------------------------------------------------------------ F3: roles

def test_the_role_table(env):
    a, bot, clock = env
    s = bot._signup

    def run(uid):
        asyncio.run(bot.sync_roles(uid))
        return bot.guild.people[uid].names()
    for u in (ANN, BOB, CAT):
        Person(bot.guild, u)
    link(bot._links, a, ANN, "P-ANN", "Ann One")
    assert run(ANN) == {"Member", "Verified", "Raider", "Mage"}
    s.answer_class(BOB, G, "P-BOB", "WARLOCK")
    assert run(BOB) == {"Member", "Warlock"}, "a claim gives no rank and no Verified (rule 1)"
    s.add_pending(CAT, "Someone New", "MAGE")
    assert run(CAT) == {"Guest"}
    # everybody leaves the guild
    roster(a, [m for m in ROSTER if m["g"] not in ("P-ANN", "P-BOB")], T0 + 60)
    clock.t = T0 + 100
    assert run(ANN) == {"Member", "Verified", "Raider", "Mage"} and run(BOB) == {"Member", "Warlock"}, "grace period"
    clock.t += 8 * DAY
    assert run(ANN) == {"Guest"} and run(BOB) == {"Guest"}
    run(ANN)
    assert len(bot.guild.people[ANN].got) == 1, "told once"
    # back again
    roster(a, ROSTER, int(clock.t))
    assert run(ANN) == {"Member", "Verified", "Raider", "Mage"}


def test_without_a_guest_role_nobody_loses_the_member_role(env):
    a, bot, clock = env
    bot._settings.set("signup.guest_role", None)
    p = Person(bot.guild, ANN)
    link(bot._links, a, ANN, "P-ANN", "Ann One")
    asyncio.run(bot.sync_roles(ANN))
    roster(a, ROSTER[:2] + ROSTER[3:], T0 + 60)
    asyncio.run(bot.sync_roles(ANN))
    clock.t += 8 * DAY
    asyncio.run(bot.sync_roles(ANN))
    assert p.names() == {"Member"} and p.got == []


def test_a_link_takes_a_named_character(env):
    a, bot, clock = env
    for u in (ANN, BOB):
        Person(bot.guild, u)
    bot._signup.answer_class(BOB, G, "P-ANN", "MAGE")
    asyncio.run(bot.sync_roles(BOB))
    link(bot._links, a, ANN, "P-ANN", "Ann One")
    asyncio.run(commands.after_link(bot, ANN))
    assert bot.guild.people[ANN].names() == {"Member", "Verified", "Raider", "Mage"}
    assert bot.guild.people[BOB].names() == {"Guest"}
    assert "no longer yours" in bot.guild.people[BOB].got[0] and "lost it" in bot.officers.sent[0][0]


def test_unlinking_everything_makes_a_guest(env):
    a, bot, clock = env
    p = Person(bot.guild, ANN)
    link(bot._links, a, ANN, "P-ANN", "Ann One")
    bot._signup.answer_class(ANN, G, "P-BOB", "WARLOCK")
    asyncio.run(bot.sync_roles(ANN))
    assert bot._links.unlink(ANN) == 2
    commands.left_with_nothing(bot, ANN)
    asyncio.run(bot.sync_roles(ANN))
    assert p.names() == {"Guest"}


def test_title_roles_go_after_seven_unused_days_but_never_hand_made_ones(env):
    a, bot, clock = env
    Person(bot.guild, ANN)
    hand = Role(77, "Warlock", guild=bot.guild)
    bot.guild.roles.append(hand)
    s = bot._signup
    s.answer_class(ANN, G, "P-ANN", "MAGE")
    s.answer_class(ANN, G, "P-BOB", "WARLOCK")
    asyncio.run(bot.sync_roles(ANN))
    mage = dpy.utils.get(bot.guild.roles, name="Mage")
    bot._links.set_main(ANN, "Bob Seven")
    asyncio.run(bot.sync_roles(ANN))
    assert bot.guild.people[ANN].names() == {"Member", "Warlock"} and hand in bot.guild.people[ANN].roles
    run = lambda: asyncio.run(titles.tidy(bot, bot.guild))  # noqa: E731
    assert run() == 0
    clock.t += 6 * DAY
    mage.members = [1]
    assert run() == 0                # somebody has it: the count starts again
    mage.members = []
    assert run() == 0
    clock.t += 7 * DAY
    bot.guild.chunked = False
    assert run() == 0, "without the whole member list nothing is deleted"
    bot.guild.chunked = True
    assert run() == 1 and mage not in bot.guild.roles and hand in bot.guild.roles
    assert bot._titles.all() == []


def test_a_class_named_role_with_powers_is_never_given(env):
    a, bot, clock = env
    p = Person(bot.guild, ANN)
    boss = Role(78, "Mage", guild=bot.guild)
    boss.permissions = dpy.Permissions(manage_roles=True)
    bot.guild.roles.append(boss)
    bot._signup.answer_class(ANN, G, "P-ANN", "MAGE")
    asyncio.run(bot.sync_roles(ANN))
    assert p.names() == {"Member"}


def test_leaving_the_server_releases_after_a_week(env):
    a, bot, clock = env
    bot._signup.answer_class(ANN, G, "P-ANN", "MAGE")
    asyncio.run(bot.sync_roles(ANN))         # not on the server: noted
    clock.t += 3 * DAY
    asyncio.run(bot.sync_roles(ANN))         # the week does not start again
    clock.t += 4 * DAY
    asyncio.run(roles.release_left(bot))
    assert not bot._signup.has_record(ANN) and "released: Ann One" in bot.officers.sent[-1][0]
    bot._signup.answer_class(BOB, G, "P-BOB", "WARLOCK")
    bot._signup.left_server(BOB)
    Person(bot.guild, BOB)                   # came back in time
    clock.t += 8 * DAY
    asyncio.run(roles.release_left(bot))
    assert bot._signup.has_record(BOB) and bot._signup.due_for_release() == []


# ------------------------------------------------------------------ F4: where characters are shown

def test_named_characters_are_shown_as_not_verified(env):
    a, bot, clock = env
    p = Person(bot.guild, BOB)
    bot._signup.answer_class(BOB, G, "P-BOB", "WARLOCK")
    link(bot._links, a, BOB, "P-HAN", "Hanna Six")
    text = asyncio.run(commands.characters_text(bot, p))
    lines = {("Bob" in x, "not verified" in x) for x in text.splitlines()[1:]}
    assert lines == {(True, True), (False, False)}
    r = bot._links.lookup("bob seven")[0]
    assert r["uid"] is None and r["claimed_by"] == BOB
    st = bot._links.status()
    assert (st["linked"], st["claimed"], len(st["unlinked"])) == (1, 1, len(ROSTER) - 2)
    posts = bot._directory.wanted(None, 7)
    user = next(x for x in posts if x.kind == "user")
    assert user.title == "Hanna Six", "a verified character before a named one"
    assert "Bob Seven** · 44 Warlock · Member · not verified" in user.messages[0]
    assert not any("Bob Seven" in m for x in posts if x.kind == "index" for m in x.messages)


# ------------------------------------------------------------------ the switch (/setup signup state)

def test_switched_off_everything_is_as_before(env):
    a, bot, clock = env
    bot._settings.set("signup.on", False)

    async def go():
        w = World(bot, ANN)
        await w.bot_check()
        assert w.person.names() == {"Member"} and "/gl link" in w.person.got[0], "the check gives the role at once"
        await w.verify()
        assert "already verified" in w.text
        # linked before: rank and verified only, no class, no member role
        p = Person(bot.guild, BOB)
        link(bot._links, a, BOB, "P-BOB", "Bob Seven")
        await bot.sync_roles(BOB)
        assert "Verified" in p.names() and not p.names() & {"Member", "Guest", "Warlock"}
        # named while it was on: nobody loses or gets anything
        c = Person(bot.guild, CAT)
        bot._signup.set_guest(CAT)
        await bot.sync_roles(CAT)
        assert c.roles == []
        # all characters left the guild, after the grace period: rank and verified go, nothing else comes
        roster(a, [m for m in ROSTER if m["g"] != "P-BOB"], T0 + 60)
        p.roles.append(bot.guild.get_role(MEMBER))
        await bot.sync_roles(BOB)
        clock.t += 8 * DAY
        await bot.sync_roles(BOB)
        assert p.names() == {"Member"} and p.got == []
        # unlinking makes no guest
        commands.left_with_nothing(bot, 4711)
        assert not bot._signup.has_record(4711)
    asyncio.run(go())


def test_switching_on_names_what_is_missing(env):
    a, bot, clock = env
    bot._settings.set("signup.on", False)
    tree = {}

    class Tree:
        def add_command(self, group):
            tree[group.name] = group
    bot.tree, bot._crafts, bot._bank = Tree(), None, None
    bot.intents = SimpleNamespace(members=False)
    setup.register_setup(bot)
    cmd = tree["setup"].get_command("signup")

    async def say(**kw):
        inter = Inter(bot, Person(bot.guild, 77))
        inter.guild = None
        await cmd.callback(inter, **kw)
        return inter.followups[-1]
    out = asyncio.run(say(state="on"))
    assert "stays off" in out and "Server Members Intent" in out and not bot._settings.get_bool("signup.on", False)
    bot.intents.members = True
    bot._settings.set("signup.guest_role", None)
    assert "guest_role" in asyncio.run(say(state="on"))
    bot._settings.set("signup.guest_role", GUEST)
    assert "**on**" in asyncio.run(say(state="on")) and bot._settings.get_bool("signup.on", False)
    assert "**off**" in asyncio.run(say(state="off")) and not bot._settings.get_bool("signup.on", False)


def test_the_bot_starts_without_the_members_intent(monkeypatch):
    from guildledger_bot import __main__ as main_mod, client
    tried = []

    class Fake:
        def __init__(self, cfg, once=False, members=True):
            self.members = members

        def run(self, token, log_handler=None):
            tried.append(self.members)
            if self.members or Fake.broken:
                raise dpy.PrivilegedIntentsRequired(None)
    monkeypatch.setattr(client, "LedgerBot", Fake)
    monkeypatch.setattr(main_mod.config_mod, "load", lambda p: SimpleNamespace(token="x"))
    Fake.broken = False
    assert main_mod.main(["run"]) == 0 and tried == [True, False]
    Fake.broken = True
    assert main_mod.main(["run"]) == 3
