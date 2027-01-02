"""Raid channels and raid messages (raidweeks.py, raidrooms.py, raidrooms_ui.py, raidmessages.py): synthetic plans, a made-up
Discord server, and the website's own web.db format."""

import asyncio
import json
import re
import sqlite3
from pathlib import Path
from types import SimpleNamespace

import pytest

dpy = pytest.importorskip("discord")

from discord import app_commands  # noqa: E402
from guildledger_bot.community import raidmessages, raidping, raidrooms, raidrooms_ui  # noqa: E402
from guildledger_bot.community.link import Links  # noqa: E402
from guildledger_bot.community.raidmessages import Book, press  # noqa: E402
from guildledger_bot.community.raidpost import numbers, raids_of, when  # noqa: E402
from guildledger_bot.community.raidrooms import Rooms  # noqa: E402
from guildledger_bot.community.raidweeks import Weeks  # noqa: E402
from guildledger_bot.community.settings import Settings  # noqa: E402
from guildledger_bot.store import Archive  # noqa: E402
from test_raidpost import NOW, TZ, USUAL, WEEK, raid  # noqa: E402

ANN, BOB, CID, LEA, HAND = 1, 2, 3, 4, 9
CATEGORY, OFFICERS, CHANNEL = 50, 60, 70
ROOT = f"{WEEK}-20-0"
WEB = (Path(__file__).resolve().parents[2] / "web" / "amazing_web" / "db.py").read_text(encoding="utf-8")


def refuse(kind, status):
    return kind(SimpleNamespace(status=status, reason="x"), "no")


class Role:
    def __init__(self, server, rid, name):
        self.server, self.id, self.name, self.mention = server, rid, name, f"<@&{rid}>"

    @property
    def members(self):
        return [p for p in self.server.people.values() if self.id in p.roles]

    def is_default(self):
        return False

    async def edit(self, name, reason=None):
        self.name = name

    async def delete(self, reason=None):
        self.server.roles.pop(self.id)
        for m in self.server.people.values():
            m.roles.discard(self.id)


class Msg:
    def __init__(self, box, mid, text, view):
        self.box, self.id, self.text, self.view, self.pinned = box, mid, text, view, False

    async def edit(self, content, view="same", allowed_mentions=None):
        if self.id not in self.box:
            raise refuse(dpy.NotFound, 404)
        self.text = content
        if view != "same":
            self.view = view

    async def delete(self):
        self.box.pop(self.id)

    async def pin(self, reason=None):
        self.pinned = True


class Channel:
    def __init__(self, server, cid, name, category=None, overwrites=None):
        self.server, self.id, self.name, self.category, self.overwrites = server, cid, name, category, overwrites
        self.box, self.members, self.mentions, self.voice = {}, [], [], False

    async def send(self, text, view=None, allowed_mentions=None):
        assert len(text) <= 2000 and allowed_mentions is not None
        m = Msg(self.box, self.id * 1000 + len(self.box) + 1, text, view)
        self.box[m.id] = m
        self.mentions.append(allowed_mentions)
        return m

    def get_partial_message(self, mid):
        return self.box.get(mid) or Msg({}, mid, "", None)

    async def edit(self, name, reason=None):
        self.name = name

    async def delete(self, reason=None):
        self.server.deleted.append(self.id)
        self.server.channels.pop(self.id)

    def texts(self):
        return [m.text for m in self.box.values()]


class Category(Channel):
    may = dpy.Permissions.all()

    def permissions_for(self, me):
        return self.may

    @property
    def channels(self):
        return [c for c in self.server.channels.values() if c.category is self]


class Person:
    def __init__(self, server, uid):
        self.server, self.id, self.roles, self.dms = server, uid, set(), True
        self.dm_channel = Channel(server, 9000 + uid, "dm")
        server.people[uid] = self

    async def add_roles(self, role, reason=None):
        self.roles.add(role.id)

    async def remove_roles(self, role, reason=None):
        self.roles.discard(role.id)

    async def send(self, text, **kw):
        if not self.dms:
            raise refuse(dpy.Forbidden, 403)
        return await self.dm_channel.send(text, **kw)

    def got(self):
        return self.dm_channel.texts()


class Server:
    unavailable = False

    def __init__(self):
        self.channels, self.roles, self.people, self.deleted, self.next = {}, {}, {}, [], 100
        self.me, self.default_role = Role(self, 999, "bot"), Role(self, 0, "everyone")

    def get_channel(self, cid):
        return self.channels.get(cid)

    async def fetch_channel(self, cid):
        raise refuse(dpy.NotFound, 404)

    def get_role(self, rid):
        return self.roles.get(rid)

    def get_member(self, uid):
        return self.people.get(uid)

    async def fetch_member(self, uid):
        raise refuse(dpy.NotFound, 404)

    def _id(self):
        self.next += 1
        return self.next

    async def create_role(self, name, permissions, mentionable, reason):
        assert permissions.value == 0
        r = Role(self, self._id(), name)
        self.roles[r.id] = r
        return r

    async def create_text_channel(self, name, category, overwrites, reason):
        c = Channel(self, self._id(), name, category, overwrites)
        self.channels[c.id] = c
        return c

    async def create_voice_channel(self, name, category, overwrites, reason):
        c = await self.create_text_channel(name, category, overwrites, reason)
        c.voice = True
        return c


class Clock:
    t = NOW

    def __call__(self):
        return self.t


class World:
    """The bot, its archive, the website's data and a Discord server."""

    def __init__(self, tmp_path):
        self.a, self.clock, self.server = Archive(tmp_path / "bot.db"), Clock(), Server()
        self.web = sqlite3.connect(tmp_path / "web.db")
        self.web.executescript(re.search(r'DDL = """(.*?)"""', WEB, re.S)[1])
        self.web.commit()
        Links(self.a)                    # its tables
        s = self.server
        for uid, name in ((ANN, "Ann"), (BOB, "Bob"), (CID, "Cid"), (LEA, "Lea Der")):
            Person(s, uid)
            with self.a.db:
                self.a.db.execute("INSERT INTO links VALUES('g',?,?,?,NULL,0,'t')", (f"P-{uid}", name, uid))
        s.channels[CATEGORY] = Category(s, CATEGORY, "RAIDS")
        s.channels[CHANNEL] = Channel(s, CHANNEL, "officers")
        s.roles[OFFICERS] = Role(s, OFFICERS, "Officer")
        self.officers = s.channels[CHANNEL]
        self.settings = Settings(self.a)
        for k, v in {"raidrooms.category": CATEGORY, "raidrooms.officers": OFFICERS, "raidrooms.mode": "on",
                     "raidrooms.messages": "on", "signup.officer_channel": CHANNEL}.items():
            self.settings.set(k, v)

        async def db(fn, *args):
            return fn(*args)

        async def setting(key, default=None):
            return self.settings.get(key, default)

        async def fetch_user(uid):
            raise refuse(dpy.NotFound, 404)
        self.bot = SimpleNamespace(
            cfg=SimpleNamespace(server_id=1), _db=db, setting=setting, _settings=self.settings, get_guild=lambda i: s,
            get_channel=s.get_channel, get_user=s.people.get, fetch_user=fetch_user, _rooms_absent={},
            _weeks=Weeks(self.a, TZ, tmp_path / "web.db", now=self.clock), _rooms=Rooms(self.a, now=self.clock),
            _raid_book=Book(self.a, now=self.clock))

    def publish(self, raids, rev=1, answers=None, week=WEEK):
        with self.a.db:
            self.a.db.execute("INSERT OR REPLACE INTO raid_plans(guild, week, rev, at, by, plan, answers) VALUES('g',?,?,?,'Offi',?,?)",
                              (week, rev, NOW + rev, json.dumps({"week": week, "raids": raids}), json.dumps(answers or {})))

    def rounds(self, n=1):
        for _ in range(n):
            asyncio.run(raidrooms_ui.rooms_round(self.bot))

    def press(self, uid, act, rid=ROOT):
        return asyncio.run(press(self.bot, uid, act, WEEK, rid))

    def room(self, root=ROOT):
        return self.bot._rooms.row(root)

    def text(self, root=ROOT):
        return self.server.channels.get(self.room(root)["text_id"])

    def inside(self, root=ROOT):
        rid = self.room(root)["role_id"]
        return {p.id for p in self.server.people.values() if rid in p.roles}

    def web_answer(self):
        return [tuple(r) for r in self.web.execute("SELECT week, raid, member, a FROM answers ORDER BY member")]


@pytest.fixture
def w(tmp_path):
    w = World(tmp_path)
    yield w
    w.a.close()
    w.web.close()


GROUP = [("Ann", "T"), ("Bob", "H"), ("Cid", "D"), ("Not Linked", "D")]
START = when(WEEK, 3, None, USUAL, TZ)
END = START + 3 * 3600


# ------------------------------------------------------------------ the weeks

def test_one_count_for_the_week_by_date():
    second = raid(20, 5, [], id=f"{ROOT}-2", second=True, of=ROOT)
    plan = {"raids": [raid(10, 6, []), raid(20, 3, []), second, raid(10, 4, [], gid=1), raid(40, 3, [])]}
    assert numbers(raids_of(plan), USUAL) == {f"{WEEK}-40-0": 1, ROOT: 2, f"{ROOT}-2": 2, f"{WEEK}-10-1": 3, f"{WEEK}-10-0": 4}


def test_the_newer_plan_and_the_newer_answer_count(w):
    w.publish([raid(20, 3, GROUP)], answers={ROOT: {"Ann-Forever": {"a": "yes", "t": 50}, "Bob-Forever": {"a": "yes", "t": 50}}})
    w.web.executemany("INSERT INTO answers VALUES(?,?,?,?,?)", [(WEEK, ROOT, "ann", "no", 60), (WEEK, ROOT, "bob", "no", 40)])
    w.web.execute("INSERT INTO plans(week, state, at, plan) VALUES(?, 'published', ?, ?)", (WEEK, NOW, json.dumps({"raids": []})))
    w.web.commit()
    [n] = w.bot._weeks.nights(USUAL)[WEEK]
    assert (n.answers, n.start, n.end, n.title) == ({"Ann-Forever": "no", "Bob-Forever": "yes"}, START, END, "Raid 1, Hyjal Summit (20)")
    w.web.execute("UPDATE plans SET at=?", (NOW + 99,))
    w.web.commit()
    assert w.bot._weeks.nights(USUAL)[WEEK] == []


def test_an_alt_belongs_to_the_players_account(w):
    with w.a.db:
        w.a.db.executemany("INSERT INTO alt_links(guild, alt, main) VALUES('g',?,?)", [("ann alt-Forever", "ann-Forever"), ("bob", "bobmain"), ("bob two", "bobmain")])
    w.publish([])
    who = w.bot._weeks.accounts()
    assert who["ann alt"] == ANN and who["bobmain"] == who["bob two"] == BOB and "not linked" not in who


# ------------------------------------------------------------------ the channels

def test_a_published_raid_gets_its_channel_and_only_its_people(w):
    w.publish([raid(20, 3, GROUP)])
    w.rounds()
    ch = w.text()
    assert ch.name == f"⚔️〡raid1〡{raidrooms.dt.datetime.fromtimestamp(START, TZ):%a}〡hyjal".lower()
    assert ch.category.id == CATEGORY and w.inside() == {ANN, BOB, CID}
    rights = {getattr(k, "id", None): v for k, v in ch.overwrites.items()}
    assert rights[0].view_channel is False and rights[OFFICERS].view_channel and rights[w.room()["role_id"]].send_messages
    assert not rights[w.room()["role_id"]].manage_channels and set(rights) == {0, OFFICERS, 999, w.room()["role_id"]}
    first = next(iter(ch.box.values()))
    assert first.pinned and "❔ Ann" in first.text and "Lea Der" in first.text and "16 seats open" in first.text and len(first.view.children) == 2
    assert w.room()["voice_id"] is None and len(ch.box) == 2 and "`/raidping`" in ch.texts()[1]
    assert sum("Not Linked" in t for t in w.officers.texts()) == 1
    w.rounds(3)
    assert len(w.officers.box) == 1 and len(ch.box) == 2, "nothing is said twice"


def test_a_changed_week(w):
    w.publish([raid(20, 3, GROUP)])
    w.rounds()
    asyncio.run(w.server.people[LEA].add_roles(w.server.roles[w.room()["role_id"]]))     # an officer let somebody in by hand
    w.publish([raid(20, 4, [("Ann", "T"), ("Bob", "H")])], rev=2)
    w.rounds()
    news = w.text().texts()[-1]
    assert "New time" in news and "No longer in the raid: Cid" in news and "Ann" not in news
    assert w.inside() == {ANN, BOB, LEA}, "a role given by hand stays"
    assert w.text().name == f"⚔️〡raid1〡{raidrooms.dt.datetime.fromtimestamp(START + 86400, TZ):%a}〡hyjal".lower()


def test_cannot_make_it_and_back(w):
    w.publish([raid(20, 3, GROUP)])
    w.rounds(3)
    said, view = w.press(CID, "no")
    assert "can't make it" in said and view is not None and w.web_answer() == [(WEEK, ROOT, "cid", "no")]
    w.rounds()
    assert w.inside() == {ANN, BOB} and "Can't make it: Cid. 17 seats open." in w.text().texts()[-1]
    assert "Can't make it: Cid" in w.text().texts()[0] and any("Cid can't make it" in t for t in w.server.people[LEA].got())
    w.clock.t += 60
    assert "you'll be there" in w.press(CID, "yes")[0]
    w.rounds()
    assert w.inside() == {ANN, BOB, CID} and "Can come after all: Cid" in w.text().texts()[-1]
    assert len(w.server.people[LEA].got()) == 1


def test_who_may_answer(w):
    w.publish([raid(20, 3, GROUP)])
    assert "no seat" in w.press(LEA, "yes")[0] and "no seat" in w.press(ANN, "yes", "nothing")[0]
    w.clock.t = START + 1
    assert "already begun" in w.press(ANN, "no")[0]
    assert w.web_answer() == []


def test_voice_room_and_the_end(w):
    w.publish([raid(20, 3, GROUP)])
    w.rounds()
    w.clock.t = START - 3700
    w.rounds()
    assert w.room()["voice_id"] is None
    w.clock.t = START - 3500
    w.rounds(2)
    voice, ch, role = w.server.channels[w.room()["voice_id"]], w.text(), w.room()["role_id"]
    assert voice.voice and sum(f"<@&{role}>" in t for t in ch.texts()) == 1 and [r.id for r in ch.mentions[-1].roles] == [role]
    voice.members = [ANN]
    w.clock.t = END + 2 * 3600 + 1
    w.rounds()
    assert voice.id in w.server.channels, "not while somebody is in it"
    voice.members = []
    w.rounds(2)
    assert voice.id not in w.server.channels and ch.id in w.server.channels
    w.clock.t = END + 2 * 86400 - 60
    w.rounds()
    assert ch.id in w.server.channels
    w.clock.t += 120
    w.rounds(2)
    assert w.server.deleted == [voice.id, ch.id] and role not in w.server.roles
    assert set(w.server.channels) == {CATEGORY, CHANNEL}, "only what the bot made"


def test_a_raid_with_its_own_time(w):
    """A start set by an officer (admin, 2027-01-01): the post, the voice room and the end follow it."""
    w.publish([raid(20, 3, GROUP, st=17)])
    start = START - 3 * 3600
    w.clock.t = start - 3700
    w.rounds()
    assert f"<t:{start}:F>" in w.text().texts()[0] and w.room()["voice_id"] is None
    w.clock.t = start - 3500
    w.rounds(2)
    assert w.room()["voice_id"] in w.server.channels and w.room()["until"] == start + 3 * 3600 + 2 * 86400


def test_a_second_night_shares_the_channel(w):
    second = raid(20, 5, GROUP[:2], id=f"{ROOT}-2", second=True, of=ROOT)
    w.publish([raid(20, 3, GROUP), second])
    w.rounds()
    assert len(w.server.channels) == 3 and "second night" in w.text().texts()[0] and len(next(iter(w.text().box.values())).view.children) == 4
    w.press(ANN, "no")
    w.rounds()
    assert ANN in w.inside(), "still in the second night"
    w.press(ANN, "no", f"{ROOT}-2")
    w.rounds()
    assert ANN not in w.inside()
    assert w.room()["until"] == when(WEEK, 5, None, USUAL, TZ) + 3 * 3600 + 2 * 86400


def test_raidping(w, monkeypatch):
    monkeypatch.setattr(raidping, "PAUSE", 0)
    w.publish([raid(20, 3, GROUP)])
    w.rounds()
    ch, role = w.text(), w.room()["role_id"]
    ch.guild = w.server

    def ping(uid, officer=False, channel=ch, roles=()):
        user = SimpleNamespace(id=uid, display_name="Me*", roles=roles)
        return asyncio.run(raidping.ping(w.bot, channel, user, officer, "Invites at 19:45 @everyone"))
    before = len(ch.box)
    assert "Only this raid's lead" in ping(ANN) and "raid's text channel" in ping(LEA, channel=w.officers) and len(ch.box) == before
    said = ping(LEA)                                                     # the raid lead
    assert "Sent" in said and "Not Linked" in said and "Ann" not in said
    assert ch.texts()[-1] == f"📣 <@&{role}> **Me\\*:** Invites at 19:45 @everyone"
    allowed = ch.mentions[-1]
    assert [r.id for r in allowed.roles] == [role] and allowed.everyone is False and allowed.users is False
    assert "Sent" in ping(HAND, officer=True) and "Sent" in ping(HAND, roles=[SimpleNamespace(id=OFFICERS)])
    assert len(ch.box) == before + 3


def test_raidping_writes_to_everybody_in_the_raid(w, monkeypatch):
    monkeypatch.setattr(raidping, "PAUSE", 0)
    w.publish([raid(20, 3, [*GROUP, ("Lea Der", "D")])])
    w.rounds(6)
    ch = w.text()
    ch.guild = w.server
    guest = Person(w.server, HAND)
    guest.roles.add(w.room()["role_id"])                                 # a guest who got the role by hand
    w.press(BOB, "stop")
    w.server.people[CID].dms = False

    def ping():
        had = {u: len(p.got()) for u, p in w.server.people.items()}
        said = asyncio.run(raidping.ping(w.bot, ch, SimpleNamespace(id=LEA, display_name="Me", roles=()), False, "Bring flasks"))
        return said, {u for u, p in w.server.people.items() if len(p.got()) > had[u]}
    said, got = ping()
    assert got == {ANN, LEA, HAND} and "3 got it, 1 take none from this server, 1 stopped my raid messages." in said
    assert w.server.people[ANN].got()[-1] == f"📣 **Me** in <#{ch.id}> (Raid 1 Hyjal Summit):\nBring flasks"
    w.settings.set("raidrooms.messages", "me")
    w.settings.set("raidrooms.messages_to", ANN)
    assert ping()[1] == {ANN}
    w.settings.set("raidrooms.messages", "off")
    said, got = ping()
    assert got == set() and "switched off" in said
    w.settings.set("raidrooms.messages", "on")

    async def busy(*a, **kw):
        raise refuse(dpy.HTTPException, 429)
    w.server.people[LEA].send = busy
    said, got = ping()
    assert got == {ANN} and "1 got it, then Discord stopped me; 2 did not get it" in said


def test_the_note_gets_commands_to_click_and_comes_into_old_channels(w):
    w.publish([raid(20, 3, GROUP)])
    w.rounds()
    ch = w.text()
    last = max(ch.box)
    ch.box.pop(last)                                                     # a channel from before the note
    w.bot._rooms.put(ROOT, message_ids=json.dumps([min(ch.box)]), hash="old")
    w.bot._command_ids = {"raidping": 77}
    w.rounds(2)
    assert len(ch.box) == 2 and "</raidping:77>" in ch.texts()[1] and "`/dkp`" in ch.texts()[1]


def test_both_nights_share_the_voice_room(w):
    first, second = raid(20, 3, GROUP), raid(20, 5, GROUP[:2], id=f"{ROOT}-2", second=True, of=ROOT)
    w.publish([first])
    w.clock.t = START - 3500
    w.rounds()
    voice, one = w.server.channels[w.room()["voice_id"]], w.text().name
    role = w.server.roles[w.room()["role_id"]]
    w.publish([first, second], rev=2)                    # extended while the first night runs
    w.clock.t = START + 60
    w.rounds(2)
    assert one.count("〡") == 3 and w.text().name.count("〡") == 4 and "-" not in w.text().name and " + " in voice.name and " + " in role.name
    pings = lambda: sum(role.mention in t for t in w.text().texts())  # noqa: E731
    later = when(WEEK, 5, None, USUAL, TZ)
    w.clock.t = later - 86400
    w.rounds()
    assert voice.id in w.server.channels and pings() == 1, "it stays between the nights"
    w.clock.t = later - 3500
    w.rounds(2)
    assert w.room()["voice_id"] == voice.id and pings() == 2
    assert sum(c.voice for c in w.server.channels.values()) == 1
    w.clock.t = later + 3 * 3600 + 2 * 3600 + 1
    w.rounds()
    assert voice.id not in w.server.channels and w.text()


def test_cancelled_and_deleted_by_hand(w):
    other = f"{WEEK}-10-0"
    w.publish([raid(20, 3, GROUP), raid(10, 4, GROUP[:1])])
    w.rounds()
    w.server.channels.pop(w.room(other)["text_id"])                # an officer deletes the channel
    w.publish([raid(10, 4, GROUP[:1])], rev=2)
    w.rounds(3)
    assert w.room(other)["state"] == "closed" and len(w.server.channels) == 3, "not made again"
    assert sum("cancelled" in t for t in w.text().texts()) == 1
    w.clock.t += 2 * 86400 + 1
    w.rounds()
    assert set(w.server.channels) == {CATEGORY, CHANNEL}


def test_the_switches(w):
    w.publish([raid(20, 3, GROUP), raid(10, 4, GROUP[:1])])
    w.settings.set("raidrooms.mode", "off")
    w.settings.set("raidrooms.messages", "off")
    w.rounds()
    assert len(w.server.channels) == 2 and not w.officers.box
    w.settings.set("raidrooms.mode", "preview")
    w.rounds(2)
    assert len(w.server.channels) == 2 and len(w.officers.box) == 1 and "3 of 4 raiders" in w.officers.texts()[0]
    w.settings.set("raidrooms.mode", "one")
    w.settings.set("raidrooms.only", ROOT)
    w.rounds()
    assert len(w.server.channels) == 3 and w.room() and not any(p.got() for p in w.server.people.values())
    w.settings.set("raidrooms.mode", "off")                          # what exists is still removed after its raid
    w.clock.t = END + 2 * 86400 + 1
    w.rounds()
    assert len(w.server.channels) == 2


def test_missing_rights_stop_everything(w):
    Category.may = dpy.Permissions(view_channel=True)
    try:
        w.publish([raid(20, 3, GROUP)])
        w.rounds(3)
    finally:
        Category.may = dpy.Permissions.all()
    assert len(w.server.channels) == 2 and not w.server.people[ANN].roles
    assert len(w.officers.box) == 1 and "Manage Channels" in w.officers.texts()[0]


def test_an_unreadable_website_changes_nothing(w, tmp_path):
    w.publish([raid(20, 3, GROUP)])
    w.rounds()
    (tmp_path / "web.db").write_bytes(b"not a database" * 100)
    with pytest.raises(sqlite3.DatabaseError):
        w.rounds()
    assert w.text() is not None and w.inside() == {ANN, BOB, CID}


# ------------------------------------------------------------------ the private messages

def test_one_message_with_all_raids_sent_slowly(w):
    w.publish([raid(20, 3, GROUP), raid(10, 5, [("Ann", "D")])])
    w.rounds()
    assert sum(len(p.got()) for p in w.server.people.values()) == raidmessages.PER_ROUND
    w.rounds(3)
    [text] = w.server.people[ANN].got()
    assert "Raid 1, Hyjal Summit (20)" in text and "Raid 2, Barrow Deeps (10)" in text and "as Tank with Ann, lead Lea Der" in text
    assert f"<#{w.room()['text_id']}>" in text and w.server.people[LEA].got() == []
    labels = [c.item.label for c in next(iter(w.server.people[ANN].dm_channel.box.values())).view.children]
    assert labels == ["Raid 1: I'll be there", "Raid 1: Can't make it", "Raid 2: I'll be there", "Raid 2: Can't make it", "Stop these messages"]
    w.press(ANN, "yes")
    [text] = w.server.people[ANN].got()
    assert "✅ you'll be there" in text and "❔ no answer yet" in text, "the same message, edited"


def test_only_whose_raid_changed_hears_of_it(w):
    w.publish([raid(20, 3, GROUP)])
    w.rounds(4)
    w.press(BOB, "no")
    w.publish([raid(20, 3, [("Ann", "T")])], rev=2)                   # Bob gave the seat up himself, Cid did not
    w.rounds(4)
    got = {u: len(w.server.people[u].got()) for u in (ANN, BOB, CID)}
    assert got == {ANN: 1, BOB: 1, CID: 2} and "no seat this week any more" in w.server.people[CID].got()[1]
    w.publish([raid(20, 3, [("Ann", "T")], st=21)], rev=3)
    w.rounds(4)
    assert "Your raids changed" in w.server.people[ANN].got()[1] and len(w.server.people[CID].got()) == 2


def test_reminder_only_without_an_answer(w):
    w.publish([raid(20, 3, GROUP)])
    w.rounds(4)
    w.press(ANN, "yes")
    w.clock.t = START - 23 * 3600
    w.rounds(4)
    assert len(w.server.people[ANN].got()) == 1
    assert len(w.server.people[BOB].got()) == 2 and "no answer from you yet" in w.server.people[BOB].got()[1]


def test_messages_off(w):
    w.server.people[BOB].dms = False
    w.web.execute("INSERT INTO users(id, created, notify) VALUES(?, 0, ?)", (CID, json.dumps({"dm": False})))
    w.web.commit()
    w.press(ANN, "stop")
    w.publish([raid(20, 3, GROUP)])
    w.rounds(4)
    assert w.server.people[ANN].got() == w.server.people[CID].got() == []
    assert sum(f"<@{BOB}> I cannot write to you privately" in t for t in w.text().texts()) == 1
    w.press(ANN, "start")
    w.rounds()
    assert len(w.server.people[ANN].got()) == 1


def test_messages_only_to_me(w):
    w.settings.set("raidrooms.messages", "me")
    w.settings.set("raidrooms.messages_to", ANN)
    w.publish([raid(20, 3, GROUP)])
    w.rounds(4)
    assert [len(w.server.people[u].got()) for u in (ANN, BOB, CID)] == [1, 0, 0]


def test_when_discord_is_busy_nothing_is_written_down(w):
    async def busy(*a, **k):
        raise refuse(dpy.HTTPException, 500)
    w.publish([raid(20, 3, GROUP[:1])])
    good, w.server.people[ANN].send = w.server.people[ANN].send, busy
    w.rounds(2)
    w.server.people[ANN].send = good
    w.rounds(2)
    assert len(w.server.people[ANN].got()) == 1


def test_without_a_website_no_buttons(w, tmp_path):
    w.bot._weeks.web_path = tmp_path / "none.db"
    w.publish([raid(20, 3, GROUP[:1])])
    w.rounds(2)
    [m] = w.server.people[ANN].dm_channel.box.values()
    assert m.view is None and "answer in game" in w.press(ANN, "yes")[0]


def test_the_button_survives_a_restart():
    async def go():
        b = raidmessages.RaidButton("yes", WEEK, f"{ROOT}-2")
        m = re.fullmatch(raidmessages.RaidButton.__discord_ui_compiled_template__, b.item.custom_id)
        return m["act"], int(m["week"]), m["raid"]
    assert asyncio.run(go()) == ("yes", WEEK, f"{ROOT}-2")


# ------------------------------------------------------------------ the command

def command(w, **kw):
    setup, said = app_commands.Group(name="setup", description="x"), []
    raidrooms_ui.register_raidrooms(w.bot, setup)

    async def send(text, **k):
        said.append(text)
    inter = SimpleNamespace(guild=w.server, user=SimpleNamespace(id=ANN), response=SimpleNamespace(is_done=lambda: True), followup=SimpleNamespace(send=send))
    asyncio.run(next(iter(setup.walk_commands())).callback(inter, **kw))
    return said[0]


def test_the_command(w):
    w.publish([raid(20, 3, GROUP)])
    w.settings.set("raidrooms.mode", "off")
    w.settings.set("raidrooms.officers", None)
    assert "stays where it is" in command(w, state="on") and w.settings.get("raidrooms.mode") == "off"
    assert "is on" in command(w, officers=w.server.roles[OFFICERS], state="preview") and w.settings.get("raidrooms.mode") == "preview"
    assert "no raid ahead" in command(w, state="one raid", raid=7)
    assert "Raid 1 Hyjal Summit" in command(w, state="one raid", raid=1) and w.settings.get("raidrooms.only") == ROOT
    w.web.execute("INSERT INTO settings VALUES('sw_plan_to_game', '1')")
    w.web.commit()
    said = command(w, state="on", messages="me")
    assert "**on** for every" in said and f"only to <@{ANN}>" in said and "Careful" not in said
