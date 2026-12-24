"""`python -m amazing_web serve | check | backup --dir <folder> | link <discord id> [name] | seed | demo <folder>`"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="amazing_web")
    ap.add_argument("--config", help="web.toml (default: $AMAZING_WEB_CONFIG or /etc/guildledger/web.toml)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("serve", help="run the website")
    p = sub.add_parser("link", help="print a one-time sign-in link for a Discord user id")
    p.add_argument("discord_id", type=int)
    p.add_argument("name", nargs="?", default="")
    p = sub.add_parser("demo", help="make a synthetic guild in a folder and run the website on it")
    p.add_argument("folder")
    p.add_argument("--port", type=int, default=8137)
    p.add_argument("--no-serve", action="store_true")
    sub.add_parser("seed", help="add the starting guides that are missing")
    sub.add_parser("check", help="read the settings, open both databases and say what is set up")
    p = sub.add_parser("backup", help="write a compressed copy of web.db into a folder")
    p.add_argument("--dir", required=True)
    p.add_argument("--keep-days", type=int, default=14)
    a = ap.parse_args(argv)

    from . import config
    if a.cmd == "demo":
        from . import catalog, demo
        from .db import DB
        folder = Path(a.folder).resolve()
        folder.mkdir(parents=True, exist_ok=True)
        cfg = config.Config(base_url=f"http://127.0.0.1:{a.port}", port=a.port, archive_db=str(folder / "archive.db"),
                            web_db=str(folder / "web.db"), files_dir=str(folder / "files"), demo_login=True,
                            admins=[demo.USERS["admin"][0]])
        catalog.configure(cfg.catalog_dirs())
        for d in ("gallery", "thumb", "site"):
            (folder / "files" / d).mkdir(parents=True, exist_ok=True)
        for old in ("web.db", "web.db-wal", "web.db-shm"):
            (folder / old).unlink(missing_ok=True)
        demo.build(cfg.archive_db, DB(cfg.archive_db, cfg.web_db), cfg)
        print(f"Synthetic guild written to {folder}")
        if a.no_serve:
            return 0
    else:
        cfg = config.load(a.config)

    if a.cmd == "link":
        from .auth import mint_link
        from .db import DB
        token = mint_link(DB(cfg.archive_db, cfg.web_db), a.discord_id, a.name)
        print(f"{cfg.base_url}/auth/link/{token}")
        print("Works once, for 15 minutes.")
        return 0
    if a.cmd == "seed":
        from . import seed
        from .db import DB
        print(f"{seed.guides(DB(cfg.archive_db, cfg.web_db))} guide(s) added")
        return 0

    if a.cmd == "check":
        return check(cfg)
    if a.cmd == "backup":
        return backup(cfg, Path(a.dir), a.keep_days)

    import uvicorn

    from .app import create_app
    uvicorn.run(create_app(cfg), host=cfg.host, port=cfg.port, proxy_headers=True, forwarded_allow_ips="127.0.0.1",
                log_level="info", access_log=False)
    return 0


def check(cfg) -> int:
    """What the setup script and the admin want to know before the service starts. Prints no secret."""
    from .archive import Guild
    from .db import DB
    problems = 0

    def line(ok: bool | None, text: str) -> None:
        nonlocal problems
        problems += ok is False
        print(("ok   " if ok else "note " if ok is None else "FAIL ") + text)

    line(cfg.base_url.startswith("https://") or cfg.demo_login, f"address {cfg.base_url}")
    line(not cfg.demo_login or "127.0.0.1" in cfg.base_url, "test sign-ins are off" if not cfg.demo_login else "test sign-ins are ON")
    line(bool(cfg.admins), f"{len(cfg.admins)} admin(s)" if cfg.admins else "no admin: put your Discord user id into admins")
    line(bool(cfg.discord_client_id and cfg.discord_client_secret), "Sign in with Discord: id and secret are set"
         if cfg.discord_client_id and cfg.discord_client_secret else "Sign in with Discord: [discord] client_id / client_secret missing")
    line(True if cfg.blizzard_client_id and cfg.blizzard_client_secret else None, "Blizzard key is set"
         if cfg.blizzard_client_id and cfg.blizzard_client_secret else "no Blizzard key: character pictures stay off")
    try:
        db = DB(cfg.archive_db, cfg.web_db)
        db.web().execute("SELECT COUNT(*) FROM users").fetchone()
        line(True, f"website data {cfg.web_db}")
    except Exception as e:                                  # noqa: BLE001
        line(False, f"website data {cfg.web_db}: {e}")
        return 1
    guild = Guild(db, cfg)
    if db.arc() is None:
        line(None, f"the bot's archive is not there yet ({cfg.archive_db}): pages stay empty until it is")
    else:
        line(bool(guild.key), f"archive: guild {guild.key or 'not found'}, {len(guild.members)} characters, {len(guild.links)} Discord links")
    try:
        probe = Path(cfg.files_dir, "site", ".probe")
        probe.parent.mkdir(parents=True, exist_ok=True)
        probe.write_text("x")
        probe.unlink()
        line(True, f"uploads folder {cfg.files_dir}")
    except OSError as e:
        line(False, f"uploads folder {cfg.files_dir}: {e}")
    from . import catalog
    catalog.configure(cfg.catalog_dirs())
    line(len(catalog.items()) > 1000, f"item catalog: {len(catalog.items())} items, {len(catalog.recipes())} recipes")
    return 1 if problems else 0


def backup(cfg, folder: Path, keep_days: int) -> int:
    """SQLite's online backup of web.db -> <folder>/web-<date>.db.gz; older copies than keep_days go."""
    import gzip
    import shutil
    import sqlite3
    import time
    folder.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y-%m-%d")
    tmp = folder / f"web-{stamp}.db.tmp"
    src = sqlite3.connect(f"file:{cfg.web_db}?mode=ro", uri=True)
    dst = sqlite3.connect(tmp)
    with dst:
        src.backup(dst)
    ok = dst.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
    dst.close()
    src.close()
    if not ok:
        tmp.unlink(missing_ok=True)
        print("backup failed the integrity check", file=sys.stderr)
        return 1
    out = folder / f"web-{stamp}.db.gz"
    with open(tmp, "rb") as f, gzip.open(out, "wb", compresslevel=6) as z:
        shutil.copyfileobj(f, z)
    tmp.unlink()
    out.chmod(0o600)
    for old in folder.glob("web-*.db.gz"):
        if old.stat().st_mtime < time.time() - keep_days * 86400:
            old.unlink()
    print(f"backup written: {out} ({out.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
