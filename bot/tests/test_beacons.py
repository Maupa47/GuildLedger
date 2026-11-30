"""Addon error reports (shared/schema.md 9): collectors' GuildLedger files -> companion -> upload -> bot -> the daily
#gl-ops report. Two collectors that heard the same report give one row; members are counted, never named.
Synthetic data only; a fake transport stands in for Discord."""

import sys
from pathlib import Path

from guildledger import beacons, discord
from guildledger.store import Spool
from guildledger.svparse import parse
from guildledger.upload import Uploader
from guildledger_bot.collection.ops import build_report
from guildledger_bot.store import Archive

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "companion" / "tests"))
from test_merge import FakeIngest  # noqa: E402

T0 = 1794420000
GUILD = "100200300"


def lua(rows):
    body = ",\n".join(
        "{ [\"id\"] = \"%s|%s|%d\", [\"t\"] = %d, [\"sig\"] = \"%s\", [\"f\"] = \"%s\", [\"v\"] = \"0.8.0\","
        " [\"s\"] = \"0011aabb\", [\"x\"] = \"%s\", [\"w\"] = \"%s\" }" % (sig, w, t // 86400, t, sig, f, x, w)
        for sig, f, x, w, t in rows)
    return ("GuildLedgerDB = { [\"schema\"] = 3, [\"guilds\"] = { [\"%s\"] = { [\"name\"] = \"Synthetic Guild\","
            " [\"beacons\"] = { %s } } } }" % (GUILD, body))


ROWS_A = [("0a1b2c3d", "Minimap", "FarmHud", "11111111", T0), ("0a1b2c3d", "Minimap", "FarmHud,SexyMap", "22222222", T0 + 60),
          ("deadbeef", "GL.timer", "", "11111111", T0 + 90)]
ROWS_B = [("0a1b2c3d", "Minimap", "FarmHud", "22222222", T0 + 70), ("0a1b2c3d", "Minimap", "", "33333333", T0 + 80),
          ("0a1b2c3d", "Bad Feature With Spaces", "", "44444444", T0 + 81)]   # the last one is not a report


def upload(tmp_path, name, rows):
    s = Spool(tmp_path / f"{name}.db")
    res = s.import_sv(parse(lua(rows)), name)
    ingest = FakeIngest()
    Uploader(s, discord.Webhook("https://x/ingest", "ingest", ingest), name).run()
    return res, ingest.messages, s


def test_reports_travel_once_and_the_report_counts_members(tmp_path):
    a = Archive(tmp_path / "bot.db")
    mid = 1
    for name, rows in (("TestaCollector", ROWS_A), ("SecondOfficer", ROWS_B)):
        res, msgs, spool = upload(tmp_path, name, rows)
        assert res.beacons_new == len([r for r in rows if " " not in r[1]])
        assert spool.db.execute("SELECT COUNT(*) FROM beacons WHERE uploaded=0").fetchone()[0] == 0
        for _, content, data in msgs:
            out = a.process_upload(mid, name, content, data)
            assert out.status == "ok", out.reason
            mid += 1
    rows = a.db.execute("SELECT sig, sender FROM beacons ORDER BY sig, sender").fetchall()
    assert [(r[0], r[1]) for r in rows] == [("0a1b2c3d", "11111111"), ("0a1b2c3d", "22222222"),
                                           ("0a1b2c3d", "33333333"), ("deadbeef", "11111111")]
    lines = beacons.report_lines(a.db, GUILD, T0 - 10, T0 + 86400)
    assert lines[0].startswith("`0a1b2c3d` Minimap: **3** members, 2 of them with FarmHud; 1 of them with SexyMap")
    report = build_report(a, T0 - 10, T0 + 86400, None)
    assert "Addon errors reported by members:" in report and "`deadbeef` GL.timer: **1** member" in report
    # importing the same file again adds nothing
    s = Spool(tmp_path / "TestaCollector.db")
    assert s.import_sv(parse(lua(ROWS_A)), "TestaCollector").beacons_new == 0
