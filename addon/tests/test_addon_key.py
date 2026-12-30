"""Key.lua: the weekly guild key and the matching key that links a character at once (simulated guild)."""

import hashlib
import re

from game import Game, ChatArchive, parse, take
from test_addon_link import rows_of, sent
from test_addon_relay import COLL, MEM, MEM2, Guild

CODE = "ABCD2345"
ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def keys_of(guild, name):
    return rows_of(guild.g(name).guild().get("linkKeys"))


def handed_out(*members):
    """A collector made a key, reloaded, and gave it to everybody online."""
    guild = Guild([(COLL, "collector")] + [(m, "member") for m in members])
    guild.run(200)
    assert sent(guild, COLL, "J") == [], "not before it is on the disk"
    guild.logout(COLL)
    guild.run(5)
    guild.login(COLL)
    guild.run(150)
    return guild


def reference(secret, code, name):
    d = hashlib.sha256(f"gl1|{secret}|{code}|{name}".encode()).digest()
    k = "".join(ALPHABET[b % 32] for b in d[:8])
    return f"{k[:4]}-{k[4:]}"


def test_sha256_is_the_real_one():
    game = Game(role="member")
    for text in ("", "abc", "x" * 55, "x" * 56, "x" * 64, "Grüße an Zoë " * 9):
        got = bytes(int(v) for v in game.W.ns.Key.Sha256(text).values())
        assert got == hashlib.sha256(text.encode()).digest(), text


def test_the_key_goes_from_the_collector_to_the_members_after_a_save():
    guild = handed_out(MEM, MEM2)
    (coll,), (mem,), (mem2,) = (keys_of(guild, n) for n in (COLL, MEM, MEM2))
    assert coll["s"] == mem["s"] == mem2["s"] and len(coll["s"]) == 20 and "fresh" not in coll
    (row,) = rows_of(guild.g(COLL).guild()["links"])
    assert row["k"] == "key" and row["code"] == coll["s"] and row["tag"] == coll["id"]
    n = len(guild.sent("J"))
    guild.run(3600)
    assert len(guild.sent("J")) == n and len(keys_of(guild, COLL)) == 1
    for name in guild.games:
        assert guild.g(name).errors == 0, guild.g(name).last_error()


def test_link_answers_with_the_matching_key_at_once():
    guild = handed_out(MEM)
    out = guild.g(MEM).slash(f"link {CODE.lower()}")
    (key,) = re.findall(r"[A-Z2-9]{4}-[A-Z2-9]{4}", out)
    assert key == reference(keys_of(guild, MEM)[0]["s"], CODE, MEM)
    assert guild.g(MEM).L.globals().GuildLedgerAPI.GetLink()["key"] == key
    guild.run(5)
    assert sent(guild, MEM, "L"), "the request goes to the collectors as before"


def test_a_member_without_the_key_gets_it_from_another_member_and_then_the_answer():
    guild = handed_out(MEM, MEM2)
    guild.logout(COLL)
    guild.g(MEM).L.execute("GuildLedgerDB.guilds['42'].linkKeys = {}")
    guild.run(200)
    guild.addon_log.clear()
    out = guild.g(MEM).slash(f"link {CODE}")
    assert "link code sent" in out and "matching key" not in out
    guild.run(40)
    printed = "\n".join(str(v) for v in guild.g(MEM).W.printed.values())
    assert reference(keys_of(guild, MEM2)[0]["s"], CODE, MEM) in printed
    assert len(sent(guild, MEM2, "J")) == 1


def test_without_a_guild_key_everything_is_as_before():
    guild = Guild([(MEM, "member"), (MEM2, "member")])
    guild.run(100)
    assert "link code sent" in guild.g(MEM).slash(f"link {CODE}")
    guild.run(3600)
    assert guild.sent("J") == [] and len(guild.sent("I")) <= 20
    assert "not here yet" in guild.g(MEM).slash("status")


def test_a_new_key_every_week_and_old_ones_go():
    guild = handed_out(MEM)
    first = keys_of(guild, COLL)[0]["id"]
    for name in guild.games:   # a week later
        guild.g(name).L.execute(f"for _, k in ipairs(GuildLedgerDB.guilds['42'].linkKeys) do k.t = k.t - {8 * 86400} end")
    guild.run(1000)
    guild.logout(COLL)
    guild.login(COLL)
    guild.run(150)
    ids = [k["id"] for k in keys_of(guild, MEM)]
    assert len(ids) == 2 and ids[1] == first
    assert [k["id"] for k in keys_of(guild, COLL)] == ids


def test_wrong_and_too_many_keys_are_not_taken():
    guild = Guild([(MEM, "member")])
    mem = guild.g(MEM)
    now = int(mem.W.server)

    def hear(text):
        mem.W.fire("CHAT_MSG_ADDON", "GuildLedger", text, "GUILD", "Sec Ond-Forever", "", 0, 0, "Sec Ond", 0)
    secret = "A" * 20
    for text in (f"J\tAAAAAA\tSHORT\t{now}", f"J\tAAAAAA\t{secret}\t{now + 9999}",
                 f"J\tAAAAAA\t{secret}\t{now - 40 * 86400}", "J\tx", "I\tx"):
        hear(text)
    assert keys_of(guild, MEM) == []
    for i in range(20):
        hear(f"J\tAAAA{ALPHABET[i]}A\t{secret}\t{now}")
    assert len(keys_of(guild, MEM)) == 4
    assert mem.errors == 0, mem.last_error()


def test_the_companion_takes_the_key_from_the_saved_file(tmp_path):
    guild = handed_out(MEM)
    with ChatArchive(tmp_path / "s.db") as spool:
        assert take(spool, parse(guild.g(COLL).sv_text()), "c1").links_new == 1
        row = spool.db.execute("SELECT code, kind FROM link_rows").fetchone()
        assert row["kind"] == "key" and row["code"] == keys_of(guild, COLL)[0]["s"]
