"""An officer's PC for the bot's tests: the real companion.py turns saved addon files into rows and uploads."""

import json

import companion
from companion import read_lua  # noqa: F401 - used by the tests
from guildledger_bot.archive import beacons, hubdata, loot
from guildledger_bot.archive.store import ImportResult


def parse(lua):
    return read_lua(lua.encode("utf-8"))


def parse_file(path):
    with open(path, "rb") as f:
        return read_lua(f.read())


def _by_guild(rows):
    """{guild: {kind: [row]}}, the rows as they arrive: once through JSON."""
    out = {}
    for guild, kind, row in rows:
        out.setdefault(guild, {}).setdefault(kind, []).append(json.loads(json.dumps(row)))
    return out


def take(archive, saved, name) -> ImportResult:
    """A GuildLedger.lua straight into an archive, without the way over Discord."""
    res, names = ImportResult(), companion.guild_names(saved)
    rows = _by_guild(companion.rows_from_guildledger(saved))
    for guild, guild_name in names.items():
        kinds = rows.get(guild, {})
        one = archive.import_rows(guild, guild_name, kinds.get("chat", []), kinds.get("event", []), name)
        with archive.db:
            for roster in kinds.get("roster", []):
                archive.import_roster(guild, roster["at"], roster["members"], one)
            archive.import_links(guild, kinds.get("link", []), name, one)
        one.beacons_new = beacons.merge(archive.db, guild, "beacon", kinds.get("beacon", []), name)
        for field, value in vars(one).items():
            if isinstance(value, int) and field != "min_ts":
                setattr(res, field, getattr(res, field) + value)
        res.guilds.append(guild)
    return res


def take_hub(db, saved, names, name, saved_at=1794425000):
    """An AmazingHub.lua straight into an archive: (what changed in hubdata's tables, what changed in loot's)."""
    hub, points = hubdata.HubResult(), loot.LootResult()
    for guild, kinds in _by_guild(companion.rows_from_amazing_hub(saved, names, saved_at)).items():
        for kind, rows in kinds.items():
            hub.add(hubdata.merge(db, guild, kind, rows, name))
            points.add(loot.merge(db, guild, kind, rows, name))
    return hub, points


def hub_rows(hub, saved_at=1794425000):
    """{kind: [row]} of one guild's part of AmazingHub.lua; every kind is there."""
    out = {kind: [] for kind in companion.SENT_FROM_AMAZING_HUB}
    for _, kind, row in companion.rows_from_amazing_hub({"AmazingHubDB": {"G-Realm": hub}}, {"1": "G"}, saved_at):
        out[kind].append(row)
    return out


def uploads(saved, name, hub=None, saved_at=1794425000, sent=()):
    """[(message, file)]: what an officer's companion posts, without the rows whose fingerprints are in `sent`."""
    names = companion.guild_names(saved)
    rows = companion.rows_from_guildledger(saved) + (companion.rows_from_amazing_hub(hub, names, saved_at) if hub else [])
    rows = [row for row in rows if companion.fingerprint(*row) not in sent]
    out, post = [], companion.post_to_discord
    companion.post_to_discord = lambda link, message, file: out.append((message, file))
    try:
        companion.upload(rows, names, companion.Settings(your_name=name), lambda part: None)
    finally:
        companion.post_to_discord = post
    return out
