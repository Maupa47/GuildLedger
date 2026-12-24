"""Settings of the website: one TOML file (never the bot's or the companion's config.toml)."""

from __future__ import annotations

import os
import tomllib
from dataclasses import dataclass, field
from pathlib import Path
from zoneinfo import ZoneInfo

DEFAULT_PATH = "/etc/guildledger/web.toml"


@dataclass
class Config:
    base_url: str = "http://127.0.0.1:8137"
    host: str = "127.0.0.1"
    port: int = 8137
    archive_db: str = "/var/lib/guildledger/guildledger.db"
    web_db: str = "/var/lib/guildledger/web.db"
    files_dir: str = "/var/lib/guildledger/web-files"
    catalog_dir: str = ""
    guild_name: str = "Amazing"
    guild_slug: str = "amazing"
    region: str = "eu"
    timezone: str = "Europe/Paris"          # the game server's clock (raid times)
    raid_start: str = "20:00"
    admins: list[int] = field(default_factory=list)
    officer_max_rank: int = 3
    demo_login: bool = False               # test sign-ins without Discord: never on the real site
    gallery_cap_mb: int = 2000
    discord_client_id: str = ""
    discord_client_secret: str = ""
    discord_invite: str = ""
    blizzard_client_id: str = ""
    blizzard_client_secret: str = ""

    @property
    def tz(self) -> ZoneInfo:
        return ZoneInfo(self.timezone)

    @property
    def secure(self) -> bool:
        return self.base_url.startswith("https://")

    def catalog_dirs(self) -> list[Path]:
        here = Path(__file__).resolve()
        out = [Path(self.catalog_dir)] if self.catalog_dir else []
        if os.environ.get("GUILDLEDGER_CATALOG"):
            out.append(Path(os.environ["GUILDLEDGER_CATALOG"]))
        out += [here.parents[2] / "shared" / "catalog", Path("/opt/guildledger/src/shared/catalog")]
        return out


def load(path: str | None = None) -> Config:
    path = path or os.environ.get("AMAZING_WEB_CONFIG") or DEFAULT_PATH
    with open(path, "rb") as f:
        raw = tomllib.load(f)
    flat: dict = {}
    for k, v in raw.items():
        if isinstance(v, dict):          # [discord] client_id -> discord_client_id
            flat.update({f"{k}_{k2}": v2 for k2, v2 in v.items()})
        else:
            flat[k] = v
    known = Config.__dataclass_fields__
    cfg = Config(**{k: v for k, v in flat.items() if k in known})
    cfg.admins = [int(a) for a in cfg.admins]
    cfg.base_url = cfg.base_url.rstrip("/")
    return cfg
