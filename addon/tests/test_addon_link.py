"""Link.lua: /gl link CODE travels member -> guild addon channel -> collector (simulated guild)."""

from game import ChatArchive, parse, take
from test_addon_relay import COLL, MEM, Guild

CODE = "ABCD2345"


def link_guild():
    guild = Guild([(COLL, "collector"), (MEM, "member")])
    guild.run(30)
    return guild


def sent(guild, who, kind):
    return [m for s, m in guild.addon_log if s == who and m.startswith(kind + "\t")]


def test_code_reaches_a_collector_is_acknowledged_and_stops_resending():
    guild = link_guild()
    mem = guild.g(MEM)
    out = mem.slash(f"link {CODE.lower()}")  # case does not matter
    assert "link code sent" in out
    guild.run(5)
    links = guild.g(COLL).guild().get("links") or []
    rows = links if isinstance(links, list) else list(links.values())
    assert len(rows) == 1 and rows[0]["code"] == CODE and rows[0]["k"] == "link"
    assert rows[0]["n"] == f"{MEM}-Forever"
    tag = mem.sv()["link"]["tag"]
    assert rows[0]["tag"] == tag and len(tag) == 10
    assert sent(guild, COLL, "Y") == [f"Y\t{CODE}"]
    assert mem.sv()["link"]["pending"]["acked"] is True and mem.sv()["link"]["requested"] is True
    guild.run(600)
    assert len(sent(guild, MEM, "L")) == 1  # acknowledged: no re-sending
    assert "reached a collector" in mem.slash("status")


def _chat(game):
    return "\n".join(str(v) for v in game.W.printed.values())


def test_the_later_confirmation_is_quiet_unless_messages_are_on():
    guild = link_guild()
    mem = guild.g(MEM)
    mem.slash(f"link {CODE}")  # resets the chat log; the answer to the command itself always shows
    guild.run(5)
    assert "collector received your link code" not in _chat(mem)  # default: nothing unasked in chat
    assert "Chat messages: |cff888888off|r" in mem.slash("status")
    assert "on" in mem.slash("messages on")
    assert mem.L.globals().GuildLedgerAPI.GetMessages() is True
    mem.L.globals().GuildLedgerAPI.SetMessages(False)
    assert mem.L.globals().GuildLedgerAPI.GetMessages() is False
    mem.slash("messages on")
    mem.L.execute("GuildLedgerDB.link.pending.acked = false")
    guild.run(200)  # re-sent, acknowledged again
    assert "collector received your link code" in _chat(mem)


def test_without_a_collector_the_code_is_resent_for_30_minutes_and_then_kept():
    guild = Guild([(MEM, "member")])
    guild.run(30)
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(1900)
    n = len(sent(guild, MEM, "L"))
    assert 9 <= n <= 11  # every 3 minutes for 30 minutes
    guild.run(600)
    assert len(sent(guild, MEM, "L")) == n
    assert "is kept until an officer's collector" in guild.g(MEM).slash("status")
    guild.run(7 * 86400)
    assert "expired" in guild.g(MEM).slash("status")


def test_bad_code_is_refused_locally():
    guild = link_guild()
    out = guild.g(MEM).slash("link 0O1I")
    assert "not a link code" in out
    guild.run(10)
    assert sent(guild, MEM, "L") == []


def test_alt_announces_itself_once_after_login_and_the_tag_stays():
    guild = link_guild()
    mem = guild.g(MEM)
    mem.slash(f"link {CODE}")
    guild.run(10)
    tag = mem.sv()["link"]["tag"]
    guild.logout(MEM)  # same account, next character (the account-wide file carries the tag)
    guild.run(5)
    guild.login(MEM)
    guild.run(120)
    assert sent(guild, MEM, "A") == [f"A\t{tag}"]
    assert mem.sv()["link"]["tag"] == tag
    rows = requests(guild)
    assert [r["k"] for r in rows] == ["link", "alt"]


def test_members_do_not_record_link_requests():
    guild = Guild([(MEM, "member"), ("Oth Er", "member")])
    guild.run(30)
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(10)
    assert not guild.g("Oth Er").guild().get("links")
    assert sent(guild, "Oth Er", "Y") == []


def test_link_request_reaches_companion_and_bot_archive(tmp_path):
    guild = link_guild()
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(10)
    data = parse(guild.g(COLL).sv_text())
    with ChatArchive(tmp_path / "s.db") as spool:
        res = take(spool, data, "c1")
        assert res.links_new == 1
        assert take(spool, data, "c1").links_new == 0
        row = spool.db.execute("SELECT code, kind FROM link_rows").fetchone()
        assert row["code"] == CODE and row["kind"] == "link"


def test_collector_sees_waiting_link_requests_until_the_file_is_saved():
    """G3 (0.7.0): GetLinkQueue lists requests recorded since the last save; members get an empty list."""
    guild = link_guild()
    coll, mem = guild.g(COLL), guild.g(MEM)
    api = coll.L.globals().GuildLedgerAPI
    assert len(list(api.GetLinkQueue().values())) == 0
    mem.slash(f"link {CODE}")
    guild.run(5)
    queue = list(api.GetLinkQueue().values())
    assert len(queue) == 1 and queue[0]["name"] == f"{MEM}-Forever" and queue[0]["kind"] == "link"
    guild.run(400)  # no re-sending after the ack; the member's alt announcement may follow
    assert [q["kind"] for q in api.GetLinkQueue().values()].count("link") == 1
    assert len(list(mem.L.globals().GuildLedgerAPI.GetLinkQueue().values())) == 0
    coll.reload()
    assert len(list(coll.L.globals().GuildLedgerAPI.GetLinkQueue().values())) == 0, "saved: nothing waits"
    assert coll.errors == 0, coll.last_error()


# ---- 0.15.0: requests are kept while no collector is online --------------------------------------------------------

MEM2 = "Sec Ond"


def rows_of(table):
    return table if isinstance(table, list) else list((table or {}).values())


def requests(guild, name=COLL):
    """What the collector recorded, without the weekly guild key (test_addon_key.py)."""
    return [r for r in rows_of(guild.g(name).guild().get("links")) if r["k"] != "key"]


def set_rank(guild, name, rank):
    """`name` is in the collector's member list with this rank index."""
    guild.g(COLL).L.execute(f"W.addMember([[{name}]], 'Player-1111-{len(name):08d}', {{online = true}});"
                            f" W.roster[#W.roster].rankIndex = {rank}")


def without_collector(rank=5, bystander=True):
    names = [(COLL, "collector"), (MEM, "member")] + ([(MEM2, "member")] if bystander else [])
    guild = Guild(names)
    set_rank(guild, MEM, rank)
    guild.run(60)
    guild.logout(COLL)
    guild.run(10)
    return guild


def no_errors(guild):
    for name in guild.online:
        assert guild.g(name).errors == 0, guild.g(name).last_error()


def test_a_bystander_keeps_the_request_and_delivers_it_with_the_time_it_was_typed():
    guild = without_collector()
    guild.g(MEM).slash(f"link {CODE}")
    typed = guild.g(MEM).sv()["link"]["pending"]["at"]
    guild.run(10)
    guild.logout(MEM)  # who typed it is gone, and no officer was there
    guild.run(4000)  # longer than the code lives
    guild.login(COLL)
    guild.run(120)
    (row,) = requests(guild)
    assert row["code"] == CODE and row["n"] == f"{MEM}-Forever" and row["by"] == f"{MEM2}-Forever"
    assert abs(row["t"] - typed) <= 3 and row["g"]
    assert sent(guild, COLL, "Y") and not rows_of(guild.g(MEM2).guild().get("linkKeep"))
    guild.run(2000)
    assert len(sent(guild, MEM2, "K")) == 1
    guild.login(MEM)  # not told yet that it arrived: asks once more, then rests
    guild.run(2000)
    assert guild.g(MEM).sv()["link"]["pending"]["acked"] is True
    # the request as the bystander kept it, then from the character's own game, and maybe the alt offer after it
    assert [r["id"].split("|")[0] for r in requests(guild) if r["k"] == "link"] == ["kept", "link"]
    no_errors(guild)


def test_a_kept_request_survives_the_bystanders_logout():
    guild = without_collector()
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(10)
    guild.logout(MEM)
    guild.logout(MEM2)
    guild.run(600)
    guild.login(COLL)
    guild.login(MEM2)
    guild.run(1000)
    assert [r["code"] for r in requests(guild)] == [CODE]
    no_errors(guild)


def test_alone_online_the_member_delivers_the_request_itself_later():
    guild = without_collector(bystander=False)
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(10)
    guild.logout(MEM)
    guild.run(5000)
    guild.login(MEM)
    guild.login(COLL)
    guild.run(120)
    (row,) = [r for r in requests(guild) if r["k"] == "link"]
    assert row["n"] == f"{MEM}-Forever" and "by" not in row
    assert guild.g(MEM).sv()["link"]["pending"]["acked"] is True
    no_errors(guild)


def test_many_bystanders_do_not_all_send_it():
    others = [f"By Stander{c}" for c in "abcdefgh"]
    guild = Guild([(COLL, "collector"), (MEM, "member")] + [(o, "member") for o in others])
    set_rank(guild, MEM, 5)
    guild.run(60)
    guild.logout(COLL)
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(10)
    guild.logout(MEM)
    guild.run(100)
    guild.login(COLL)
    guild.run(1500)
    assert 1 <= len(guild.sent("K")) <= 3
    assert not any(rows_of(guild.g(o).guild().get("linkKeep")) for o in others)


def test_nobody_can_pass_on_a_request_in_an_officers_name():
    guild = without_collector(rank=2)
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(10)
    guild.logout(MEM)
    guild.run(100)
    guild.login(COLL)
    guild.run(1000)
    assert sent(guild, MEM2, "K") and not requests(guild)
    guild.login(MEM)  # the officer's own client can
    guild.run(1000)
    assert [r["n"] for r in requests(guild) if r["k"] == "link"] == [f"{MEM}-Forever"]


def test_a_kept_request_for_a_stranger_or_from_long_ago_is_refused():
    guild = link_guild()
    coll = guild.g(COLL)
    set_rank(guild, MEM, 5)
    coll.run(400)
    now = int(coll.W.server)
    for t, name in ((now, "No Body-Forever"), (now - 8 * 86400, f"{MEM}-Forever"), (now + 3600, f"{MEM}-Forever")):
        coll.W.fire("CHAT_MSG_ADDON", "GuildLedger", f"K\t{CODE}\tTAG\t{t}\t{name}", "GUILD", "Sec Ond-Forever",
                    "", 0, 0, "Sec Ond", 0)
    assert not requests(guild) and coll.errors == 0


def test_an_older_collector_is_not_sent_kept_requests():
    guild = without_collector()
    guild.g(MEM).slash(f"link {CODE}")
    guild.run(10)
    guild.logout(MEM)
    mem2 = guild.g(MEM2)
    mem2.W.fire("CHAT_MSG_ADDON", "GuildLedger", "H\t0.14.0\tc\t0\t0\t0", "GUILD", "Old Coll-Forever", "", 0, 0,
                "Old Coll", 0)
    guild.run(100)
    assert sent(guild, MEM2, "K") == []


def test_a_collector_records_its_own_request():
    guild = Guild([(COLL, "collector")])
    guild.run(30)
    out = guild.g(COLL).slash(f"link {CODE}")
    assert "This PC is a collector" in out
    guild.run(10)
    (row,) = requests(guild)
    assert row["n"] == f"{COLL}-Forever" and guild.g(COLL).sv()["link"]["pending"]["acked"] is True
    guild.run(1000)
    assert len(sent(guild, COLL, "L")) == 1
