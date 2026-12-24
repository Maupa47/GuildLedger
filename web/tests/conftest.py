"""The website's tests run on a synthetic guild (amazing_web/demo.py): never on real data (CLAUDE.md rule 8)."""

from __future__ import annotations

import shutil
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
for p in (ROOT / "web" / "tests", ROOT / "web", ROOT / "bot", ROOT / "companion"):      # also when run from the repository's root
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))

from site_helpers import Site, cfg_for  # noqa: E402

from amazing_web import catalog, core, demo  # noqa: E402
from amazing_web.db import DB  # noqa: E402


@pytest.fixture(scope="session")
def built(tmp_path_factory) -> Path:
    folder = tmp_path_factory.mktemp("guild")
    cfg = cfg_for(folder)
    catalog.configure(cfg.catalog_dirs())
    for d in ("gallery", "thumb", "site"):
        (folder / "files" / d).mkdir(parents=True)
    db = DB(cfg.archive_db, cfg.web_db)
    demo.build(cfg.archive_db, db, cfg)
    db.web().execute("PRAGMA wal_checkpoint(TRUNCATE)")
    return folder


@pytest.fixture
def site(built, tmp_path) -> Site:
    folder = tmp_path / "g"
    shutil.copytree(built, folder)
    core._hits.clear()
    return Site(folder)


@pytest.fixture
def make_site(built, tmp_path):
    def make(**more) -> Site:
        folder = tmp_path / f"g{len(list(tmp_path.iterdir()))}"
        shutil.copytree(built, folder)
        core._hits.clear()
        return Site(folder, **more)
    return make
