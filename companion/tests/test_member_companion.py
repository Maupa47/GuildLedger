"""A member's companion: no upload link, much less is sent, and it goes to the guild's website. Synthetic data only."""

import gzip
import json

import companion
import pytest
from hub_fixture import hubdata_lua, write_old

KEY, SITE = "k" * 43, "https://guild.example"
DROP, UPLOAD = SITE + "/api/drop", SITE + "/api/upload"
WAITING = {"v": 1, "at": 1796900000, "guild": "Synthetic Guild", "answers": [], "plans": [], "signups": []}


def member(wow, **more):
    return companion.Companion(companion.Settings(website_address=SITE, website_key=KEY, wow_folder=str(wow),
                                                  update_automatically=False, **more))


def says(web, status=200, **more):
    web.answers[DROP] = companion.Answer(status, {}, json.dumps({**WAITING, **more}).encode())


def sent(web):
    return [json.loads(line) for address, body, _ in web.sent if address == UPLOAD for line in gzip.decompress(body).splitlines()]


def rounds(program, monkeypatch, times=40):
    now = [companion.time.monotonic()]
    monkeypatch.setattr(companion.time, "monotonic", lambda: now[0])
    for _ in range(times):
        program.look()
        now[0] += 10


def test_only_guild_chat_and_the_members_own_characters_leave_the_pc(web, game, capsys, monkeypatch):
    wow, saved, box = game
    write_old(saved.with_name("AmazingHub.lua"), hubdata_lua())
    says(web, characters=["Alia Testwood"])
    rounds(member(wow), monkeypatch)
    rows = [r for r in sent(web) if r["type"] != "guild"]
    kinds = {r["type"] for r in rows}
    assert {"chat", "prof", "bank_tab"} <= kinds <= {*companion.SENT_BY_MEMBERS_ABOUT_THE_GUILD, *companion.SENT_BY_MEMBERS_ABOUT_THEMSELVES}
    assert {r["s"] for r in rows if r["type"] == "chat"} == {"g"}
    assert {r["member"] for r in rows if r["type"] == "prof"} == {"alia testwood"}
    assert {address for address, _, _ in web.sent} == {DROP, UPLOAD}, "nothing goes to Discord"
    assert all(headers["Authorization"] == f"Bearer {KEY}" for _, _, headers in web.sent)
    assert "characters" not in box.read_text("utf-8")
    shown = capsys.readouterr().out
    assert "sent to our website" in shown and KEY not in shown and "Alia" not in shown


def test_without_knowing_the_characters_nothing_about_anybody_is_sent(web, game, monkeypatch):
    says(web)
    rounds(member(game[0]), monkeypatch)
    assert {r["type"] for r in sent(web)} <= {"guild", *companion.SENT_BY_MEMBERS_ABOUT_THE_GUILD}


@pytest.mark.parametrize("status,words", [(401, "companion-setup"), (403, "linked"), (429, "too many"), (500, "500")])
def test_a_refused_upload_is_tried_again_and_told_once(web, game, capsys, monkeypatch, status, words):
    says(web, characters=[])
    web.answers[UPLOAD] = companion.Answer(status, {}, b"{}")
    program = member(game[0])
    rounds(program, monkeypatch)
    assert capsys.readouterr().out.count(words) == 1 and any(program.waiting.values())
    web.answers[UPLOAD] = companion.Answer(200, {}, b"{}")
    program.send()
    assert not any(program.waiting.values())


def test_whoever_becomes_an_officer_sends_everything_again(web, game):
    wow = game[0]
    says(web, characters=[])
    member(wow).look()
    before = len(sent(web))
    link = "https://discord.com/api/webhooks/1/tok"
    program = companion.Companion(companion.Settings(upload_link=link, wow_folder=str(wow)))
    assert before and not program.memory["sent"]


def test_a_config_without_a_link_works_only_with_a_key(capsys):
    companion.write_file(companion.CONFIG, companion.change_config(companion.EMPTY_CONFIG, website_address=SITE, website_key=KEY))
    settings = companion.load_settings()
    assert settings.is_member
    companion.tell_what_is_sent(settings)
    shown = capsys.readouterr().out
    assert "your own characters" in shown and "never officer chat" in shown and "loot points" not in shown


def test_every_kind_a_member_sends_is_explained():
    kinds = {*companion.SENT_BY_MEMBERS_ABOUT_THE_GUILD, *companion.SENT_BY_MEMBERS_ABOUT_THEMSELVES}
    assert kinds <= {*companion.SENT_FROM_GUILDLEDGER, *companion.SENT_FROM_AMAZING_HUB}
