"""Collectors set up from Discord (/collector invite): registry, personal package, first-upload notice."""

import asyncio
import hashlib
import io
import tomllib
import zipfile
from types import SimpleNamespace

import pytest

pytest.importorskip("discord")

import discord as dpy  # noqa: E402

import companion  # noqa: E402
from guildledger_bot.collection import collectors, ingest  # noqa: E402
from guildledger_bot.client import OK  # noqa: E402

from test_client import CHANNEL, Msg, make_bot, shutdown, upload_msg  # noqa: E402

OFFICER, ADMIN, INVITE_CHANNEL = 4242, 1, 888
SECRET = "https://discord.com/api/webhooks/7001/s3cr3t-token"


class FakeHook:
    def __init__(self, hid, token="s3cr3t-token"):
        self.id, self.token, self.deleted = hid, token, False

    @property
    def url(self):
        return f"https://discord.com/api/webhooks/{self.id}/{self.token}"

    async def delete(self, reason=None):
        self.deleted = True


class IngestChannel:
    def __init__(self, forbidden=False):
        self.created, self.forbidden = [], forbidden

    async def create_webhook(self, name, reason=None):
        if self.forbidden:
            raise dpy.Forbidden(SimpleNamespace(status=403, reason="Forbidden"), "Missing Permissions")
        hook = FakeHook(7001 + len(self.created))
        hook.name = name
        self.created.append(hook)
        return hook


class TextChannel:
    def __init__(self):
        self.sent = []

    async def send(self, text, **kw):
        assert kw["allowed_mentions"] is not None
        self.sent.append(text)


async def bot_with(tmp_path, ingest):
    bot = await make_bot(tmp_path)
    invite_channel = TextChannel()
    bot.get_channel = lambda cid: {CHANNEL: ingest, INVITE_CHANNEL: invite_channel}.get(cid)

    async def fetch_webhook(hid):
        for h in ingest.created:
            if h.id == hid and not h.deleted:
                return h
        raise dpy.NotFound(SimpleNamespace(status=404, reason="Not Found"), "Unknown Webhook")
    bot.fetch_webhook = fetch_webhook
    return bot, invite_channel


def unzip(file):
    with zipfile.ZipFile(io.BytesIO(file.fp.read())) as zf:
        return {n: zf.read(n) for n in zf.namelist()}


def test_invited_officer_gets_a_ready_package_and_is_registered(tmp_path, caplog):
    ingest = IngestChannel()
    caplog.set_level("DEBUG")

    async def go():
        bot, _ = await bot_with(tmp_path, ingest)
        none_text, none_file = await collectors.hand_out(bot, OFFICER)  # not invited
        await bot._db(bot._collectors.invite, OFFICER, "Offi Cer", ADMIN, INVITE_CHANNEL)
        text, file = await collectors.hand_out(bot, OFFICER)
        again_text, again = await collectors.hand_out(bot, OFFICER)  # pressed once more: same link, no new webhook
        hooks = dict(bot._hooks)
        await shutdown(bot)
        return none_text, none_file, text, file, again, hooks
    none_text, none_file, text, file, again, hooks = asyncio.run(go())
    assert none_file is None and "withdrawn" in none_text
    assert file.filename == "GuildLedger-collector-Offi-Cer.zip" and "start-companion.cmd" in text
    files = unzip(file)
    cfg = tomllib.loads(files["config.toml"].decode("utf-8"))
    assert cfg["upload_link"] == SECRET and cfg["your_name"] == "Offi Cer" and cfg["send_hub_data"] is True
    assert set(files) == {"companion.py", "start-companion.cmd", "README.md", "config.toml"}
    assert len(ingest.created) == 1 and ingest.created[0].name == "GL Offi Cer"
    newer = tomllib.loads(unzip(again)["config.toml"].decode("utf-8"))
    key = cfg["website_key"]
    assert cfg["website_address"] == "https://amazing-forever.com" and len(key) >= 40
    assert newer["website_key"] != key and {**newer, "website_key": key} == cfg
    assert key not in caplog.text and key not in text
    assert hooks[7001] == "Offi Cer" and hooks[11] == "Alpha", "registered beside the config file's collectors"
    assert "s3cr3t" not in caplog.text and "s3cr3t" not in text, "the upload link is never logged or shown"


def test_missing_permission_is_explained(tmp_path):
    async def go():
        bot, _ = await bot_with(tmp_path, IngestChannel(forbidden=True))
        await bot._db(bot._collectors.invite, OFFICER, "Offi Cer", ADMIN, INVITE_CHANNEL)
        out = await collectors.hand_out(bot, OFFICER)
        await shutdown(bot)
        return out
    text, file = asyncio.run(go())
    assert file is None and "Manage Webhooks" in text


def test_first_upload_is_announced_once_and_removal_stops_uploads(tmp_path):
    ingest = IngestChannel()

    async def go():
        bot, invite_channel = await bot_with(tmp_path, ingest)
        await bot._db(bot._collectors.invite, OFFICER, "Offi Cer", ADMIN, INVITE_CHANNEL)
        await collectors.hand_out(bot, OFFICER)
        hello = Msg(1, *companion.pack([], None, "Offi Cer"), webhook_id=7001)  # the test upload at the first start
        await bot.on_message(hello)
        real = upload_msg(2, "hello", webhook_id=7001)
        await bot.on_message(real)
        who = await bot._db(lambda: bot._archive.db.execute("SELECT first_collector FROM chat").fetchone()[0])
        # revoke
        webhook_id = await bot._db(bot._collectors.remove, OFFICER)
        await bot.refresh_collectors()
        late = upload_msg(3, "after removal", webhook_id=7001)
        await bot.on_message(late)
        n = await bot._db(lambda: bot._archive.db.execute("SELECT COUNT(*) FROM chat").fetchone()[0])
        reg, cfg, open_ = await bot._db(bot._collectors.overview, bot.cfg.collectors)
        await shutdown(bot)
        return hello, real, late, invite_channel.sent, who, webhook_id, n, (reg, cfg, open_)
    hello, real, late, sent, who, webhook_id, n, overview = asyncio.run(go())
    assert hello.reactions == [OK] and real.reactions == [OK]
    assert len(sent) == 1 and "is connected" in sent[0] and f"<@{OFFICER}>" in sent[0]
    assert who == "Offi Cer", "the archive names the collector from the registry, not from the file"
    assert webhook_id == 7001 and late.reactions == [] and n == 1
    assert overview == ([], [("Alpha", None)], [])


def test_registry_survives_a_restart_and_reinvite_renames(tmp_path):
    ingest = IngestChannel()

    async def first():
        bot, _ = await bot_with(tmp_path, ingest)
        await bot._db(bot._collectors.invite, OFFICER, "Offi Cer", ADMIN, INVITE_CHANNEL)
        await collectors.hand_out(bot, OFFICER)
        await shutdown(bot)

    async def second():
        bot, _ = await bot_with(tmp_path, ingest)
        hooks = dict(bot._hooks)
        await bot._db(bot._collectors.invite, OFFICER, "New Name", ADMIN, INVITE_CHANNEL)
        await bot.refresh_collectors()
        _, file = await collectors.hand_out(bot, OFFICER)
        renamed = dict(bot._hooks)
        reg, _, open_ = await bot._db(bot._collectors.overview, bot.cfg.collectors)
        await shutdown(bot)
        return hooks, renamed, file, reg, open_
    asyncio.run(first())
    hooks, renamed, file, reg, open_ = asyncio.run(second())
    assert hooks[7001] == "Offi Cer" and renamed[7001] == "New Name"
    assert len(ingest.created) == 1, "the same webhook is reused"
    assert tomllib.loads(unzip(file)["config.toml"].decode())["your_name"] == "New Name"
    assert [c.name for c in reg] == ["New Name"] and open_ == []


def test_names_are_made_safe():
    assert collectors.clean_name("  Offi\n`Cer`\t ") == "Offi Cer"
    assert collectors.zip_name("Öffi Cér!") == "GuildLedger-collector-ffi-C-r.zip"
    assert collectors.webhook_name("Discord Fan") == "GL collector"


def test_commands_register(tmp_path):
    async def go():
        bot = await make_bot(tmp_path)
        names = {c.name for c in bot.tree.get_commands()}
        sub = {c.name for c in bot.tree.get_command("collector").commands}
        await shutdown(bot)
        return names, sub
    names, sub = asyncio.run(go())
    assert "collector" in names and sub == {"panel", "invite", "remove", "list"}


class Room:
    """A text channel; `open_` = @everyone can see it."""
    mention = "<#5>"

    def __init__(self, open_=False):
        self.open_, self.sent = open_, []

    def permissions_for(self, role):
        assert role == "everyone"
        return SimpleNamespace(view_channel=self.open_)

    async def send(self, text, **kw):
        self.sent.append((text, kw))


def press(bot, room, uid, name="Offi Cer", officer=True):
    told = []

    async def quiet(*a, **kw):
        return None

    async def send(text, **kw):
        assert kw["ephemeral"] is True
        told.append((text, kw.get("file")))
    rights = SimpleNamespace(manage_roles=officer, administrator=False)
    inter = SimpleNamespace(client=bot, permissions=rights, user=SimpleNamespace(id=uid, display_name=name), channel=room, channel_id=INVITE_CHANNEL,
                            guild=SimpleNamespace(default_role="everyone"), response=SimpleNamespace(defer=quiet),
                            followup=SimpleNamespace(send=send))
    return inter, told


def test_the_panel_gives_every_officer_their_own_package(tmp_path):
    ingest = IngestChannel()

    async def go():
        bot, _ = await bot_with(tmp_path, ingest)
        out = []
        for uid, name in ((OFFICER, "Offi Cer"), (OFFICER, "Offi Cer"), (77, "Other One")):
            inter, told = press(bot, Room(), uid, name)
            await collectors.PanelButton().callback(inter)
            out.append(unzip(told[0][1]))
        hooks = dict(bot._hooks)
        rows = await bot._db(lambda: [tuple(r) for r in bot._archive.db.execute("SELECT user_id, hash FROM website_keys")])
        await bot._db(bot._collectors.remove, OFFICER)
        left = await bot._db(lambda: [r[0] for r in bot._archive.db.execute("SELECT user_id FROM website_keys")])
        await shutdown(bot)
        return out, hooks, rows, left
    (one, again, other), hooks, rows, left = asyncio.run(go())
    configs = [tomllib.loads(z["config.toml"].decode()) for z in (one, again, other)]
    assert configs[0]["upload_link"] == configs[1]["upload_link"] != configs[2]["upload_link"]
    assert len(ingest.created) == 2 and {"Offi Cer", "Other One"} <= set(hooks.values())
    keys = [config["website_key"] for config in configs[1:]]
    assert dict(rows) == {u: hashlib.sha256(k.encode()).hexdigest() for u, k in zip((OFFICER, 77), keys)}
    assert left == [77], "/collector remove takes the website key too"


def test_the_panel_hands_out_nothing_where_everybody_can_see_it(tmp_path):
    ingest = IngestChannel()

    async def go():
        bot, _ = await bot_with(tmp_path, ingest)
        inter, told = press(bot, Room(open_=True), OFFICER)
        await collectors.PanelButton().callback(inter)
        panel = bot.tree.get_command("collector").get_command("panel").callback
        refused, posted = Room(open_=True), Room()
        await panel(inter, refused)
        await panel(inter, posted)
        await shutdown(bot)
        return told, refused.sent, posted.sent
    told, refused, posted = asyncio.run(go())
    assert told[0][1] is None and "open to everybody" in told[0][0] and ingest.created == [] and refused == []
    assert len(posted) == 1 and "Never share the zip" in posted[0][0]


def rows_of_a_tampered_file():
    chat = {"t": 1_800_000_000, "a": "Vic Tim-Realm", "g": "Player-1-1"}
    return [("9", "chat", {**chat, "id": "1", "s": "g", "m": "hello", "src": "live"}),
            ("9", "chat", {**chat, "id": "2", "s": "g", "m": " !LINK ABC123", "src": "live"}),
            ("9", "chat", {**chat, "id": "3", "s": "o", "m": "officer talk", "src": "live"}),
            ("9", "chat", {**chat, "id": "4", "s": "g", "src": "meta"}),
            ("9", "event", {"id": "e1", "t": 1_800_000_000, "k": "kick", "n": "Vic Tim-Realm", "src": "sys"}),
            ("9", "link", {"id": "l1", "t": 1_800_000_000, "k": "key", "code": "made-up", "tag": "x", "n": "Vic Tim-Realm"}),
            ("9", "roster", {"at": 1_900_000_000, "members": [{"g": "Player-6-6", "n": "Fake-Realm", "r": 0}]})]


def test_a_member_gets_a_chat_only_companion_and_the_bot_takes_nothing_else(tmp_path):
    ingest = IngestChannel()

    async def go():
        bot, room = await bot_with(tmp_path, ingest)

        def q(sql):
            return bot._db(lambda: [tuple(r) for r in bot._archive.db.execute(sql)])
        await bot._db(bot._archive.import_roster, "9", 1_700_000_000, [{"g": "Player-1-1", "n": "Vic Tim-Realm", "r": 5}])
        inter, told = press(bot, Room(), 77, "Mem Ber", officer=False)
        await collectors.PanelButton().callback(inter)
        await bot.on_message(Msg(1, *companion.pack(rows_of_a_tampered_file(), None, "Mem Ber"), webhook_id=7001))
        got = {t: await q(f"SELECT * FROM {t}") for t in ("events", "link_rows", "website_keys")}
        got["chat"] = await q("SELECT guild, id, text FROM chat")
        got["members"] = await q("SELECT name, in_guild FROM members")
        inter, promoted = press(bot, Room(), 77, "Mem Ber")          # an officer now: the same link, everything counts
        await collectors.PanelButton().callback(inter)
        await bot.on_message(Msg(2, *companion.pack(rows_of_a_tampered_file(), None, "Mem Ber"), webhook_id=7001))
        events = len(await q("SELECT * FROM events"))
        inter, demoted = press(bot, Room(), 77, "Mem Ber", officer=False)
        await collectors.PanelButton().callback(inter)
        after = set(bot._chat_only), await q("SELECT * FROM website_keys")
        await shutdown(bot)
        return told, room.sent, got, promoted, events, demoted, after
    told, announced, got, promoted, events, demoted, after = asyncio.run(go())
    text, file = told[0]
    config = tomllib.loads(unzip(file)["config.toml"].decode())
    assert config["send_hub_data"] is False and config["website_key"] == "" and config["upload_link"] == SECRET
    assert text == collectors.MEMBER_STEPS and announced == []
    assert got == {"events": [], "link_rows": [], "website_keys": [], "chat": [("9", "1", "hello")],
                   "members": [("Vic Tim-Realm", 1)]}
    assert events == 1 and tomllib.loads(unzip(promoted[0][1])["config.toml"].decode())["website_key"]
    assert demoted[0][0] == collectors.MEMBER_STEPS and after == ({7001}, []) and len(ingest.created) == 1


def test_lines_for_an_unknown_guild_and_marks_on_a_line_are_dropped():
    line = {"id": "1", "t": 5, "a": "A-Realm", "s": "g", "m": "hi", "src": "live"}
    made_up = {"pd": True, "del": True, "ed": True, "rb": "Some Body"}
    got = ingest.guild_chat_only({"9": ingest.GuildRows(chat=[{**line, **made_up}]), "8": ingest.GuildRows(chat=[line])}, {"9"})
    assert got == {"9": ingest.GuildRows(chat=[line])}


def test_an_invited_member_keeps_the_full_companion(tmp_path):
    async def go():
        bot, _ = await bot_with(tmp_path, IngestChannel())
        await bot._db(bot._collectors.invite, 77, "Trus Ted", ADMIN, INVITE_CHANNEL)
        inter, told = press(bot, Room(), 77, officer=False)
        await collectors.PanelButton().callback(inter)
        out = told[0][0], set(bot._chat_only)
        await shutdown(bot)
        return out
    assert asyncio.run(go()) == (collectors.STEPS, set())


def test_members_places_are_limited_and_discords_own_limit_is_explained(tmp_path, monkeypatch):
    monkeypatch.setattr(collectors, "MEMBER_PLACES", 1)
    ingest = IngestChannel()

    async def go():
        bot, _ = await bot_with(tmp_path, ingest)
        out = []

        async def one(uid, officer):
            inter, told = press(bot, Room(), uid, officer=officer)
            await collectors.PanelButton().callback(inter)
            out.append(told[0])
        await one(1, False)
        await one(2, False)     # no place left
        await one(1, False)     # who has one can fetch it again
        open_ = (await bot._db(bot._collectors.overview, {}))[2]
        assert open_ == [], "whoever got no place leaves no open invitation"
        await one(3, True)      # officers are not counted
        for uid in (1, 3):      # both leave Discord: the member's link goes by itself, the officer's by command
            await collectors.left_server(bot, uid)
        assert [h.deleted for h in ingest.created] == [True, False] and 7001 not in bot._hooks

        async def full(name, reason=None):
            raise dpy.HTTPException(SimpleNamespace(status=400, reason="Bad Request"), {"code": 30007, "message": "full"})
        ingest.create_webhook = full
        await one(4, True)
        await shutdown(bot)
        return out
    out = asyncio.run(go())
    assert [file is not None for _, file in out] == [True, False, True, True, False]
    assert out[1][0] == collectors.MEMBERS_FULL and "/collector remove" in out[4][0]
