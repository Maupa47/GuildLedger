"""Beacon.lua: a member's addon error reaches the guild's collectors as a nameless report (kind E, shared/schema.md 5)."""

from test_addon_relay import COLL, MEM, Guild


def sent(guild, who, kind):
    return [m for s, m in guild.addon_log if s == who and m.startswith(kind + "\t")]


def beacons(game):
    rows = game.guild().get("beacons") or []
    return rows if isinstance(rows, list) else list(rows.values())


def test_a_member_error_reaches_the_collector_without_names_and_within_budget():
    guild = Guild([(COLL, "collector"), (MEM, "member")])
    guild.run(30)
    mem = guild.g(MEM)
    api = mem.L.eval("GuildLedgerAPI")
    # the hub reports an error it caught; the same signature twice is one report
    assert api.ReportError("0a1b2c3d", "Minimap", mem.L.table_from(["FarmHud", "SexyMap"])) is True
    assert api.ReportError("0a1b2c3d", "Minimap", mem.L.table_from(["FarmHud"])) is False
    # nothing that is not a signature, and nothing that could carry text
    assert api.ReportError("not a sig", "Minimap", None) is False
    assert api.ReportError("0a1b2c3e", "a feature with spaces", mem.L.table_from(["Bad Name With Spaces"])) is True
    guild.run(30)
    assert sent(guild, MEM, "E") == []               # waits a random 60-300 s
    guild.run(300)
    out = sent(guild, MEM, "E")
    assert len(out) == 2
    sig, feature, ver, setid, others = out[0].split("\t")[1:]
    assert (sig, feature, others) == ("0a1b2c3d", "Minimap", "FarmHud,SexyMap") and len(setid) == 8
    assert out[1].split("\t")[2] == "unknown" and out[1].split("\t")[5] == ""   # bad words dropped, not sent
    rows = beacons(guild.g(COLL))
    assert len(rows) == 2
    r = next(x for x in rows if x["sig"] == "0a1b2c3d")
    assert r["f"] == "Minimap" and r["x"] == "FarmHud,SexyMap" and len(r["w"]) == 8
    assert MEM not in str(rows)                      # a hash of the sender, never the name
    # at most three reports a session
    assert api.ReportError("0a1b2c40", "x", None) is True
    assert api.ReportError("0a1b2c41", "x", None) is False


def test_a_report_many_members_already_sent_is_not_sent_again():
    guild = Guild([(COLL, "collector"), (MEM, "member")])
    guild.run(30)
    mem = guild.g(MEM)
    for i in range(5):   # five other members reported the same error today
        mem.W.ns.Beacon.Receive(f"Other{i}-Forever", "E\t0a1b2c3d\tMinimap\t0.8.0\t0011aabb\tFarmHud")
    api = mem.L.eval("GuildLedgerAPI")
    assert api.ReportError("0a1b2c3d", "Minimap", None) is True
    guild.run(400)
    assert sent(guild, MEM, "E") == []
    assert mem.W.ns.Beacon.stats.suppressed == 1


def test_guildledger_keeps_its_own_errors_with_a_signature_and_tells_the_collector():
    guild = Guild([(COLL, "collector"), (MEM, "member")])
    guild.run(30)
    mem = guild.g(MEM)
    mem.W.ns.Safe("Test.step", mem.L.eval('function() error("broke at \\"Somebody\\" 7") end'))
    errs = mem.sv()["errs"]
    errs = errs if isinstance(errs, list) else list(errs.values())
    assert len(errs) == 1 and errs[0]["where"] == "Test.step" and "Somebody" not in errs[0]["msg"]
    assert len(errs[0]["sig"]) == 8 and errs[0]["n"] == 1
    mem.W.ns.Safe("Test.step", mem.L.eval('function() error("broke at \\"Another\\" 8") end'))
    errs = mem.sv()["errs"]
    errs = errs if isinstance(errs, list) else list(errs.values())
    assert len(errs) == 1 and errs[0]["n"] == 2        # the same kind of error, counted
    guild.run(400)
    assert any(r["f"] == "GL.Test.step" for r in beacons(guild.g(COLL)))
    assert "Problems: 2 error(s)" in mem.slash("status")
