"""The companion as a zip for one person: the program and a config.toml with their name, upload link and website key.
The bot hands it to that person only (collectors.py). The zip that installed companions update from has no config.toml;
tools/build-companion-release.py makes it.
"""

from __future__ import annotations

import importlib.util
import io
import os
import zipfile
from pathlib import Path
from types import ModuleType

_FIXED_TIME = (2026, 1, 1, 0, 0, 0)  # same content -> same zip -> same checksum


class PackageError(RuntimeError):
    pass


def find_companion() -> Path:
    """The repository's companion/ folder: in a checkout, or where the server keeps its copy (deploy/setup.sh, Dockerfile)."""
    places = [os.environ.get("GUILDLEDGER_COMPANION_DIR"), Path(__file__).resolve().parents[3] / "companion",
              "/opt/guildledger/src/companion", "/app/companion"]
    for place in places:
        if place and (Path(place) / "companion.py").is_file():
            return Path(place)
    raise PackageError("companion.py was not found (set GUILDLEDGER_COMPANION_DIR to the repository's companion folder)")


def load_companion(folder: Path) -> ModuleType:
    """companion.py as a module: it knows its own files, version and settings."""
    spec = importlib.util.spec_from_file_location("companion", folder / "companion.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def program_files(folder: Path) -> dict[str, bytes]:
    files = {name: (folder / name).read_bytes() for name in load_companion(folder).PROGRAM_FILES}
    for name in files:
        if name.endswith(".cmd"):  # Windows needs its own line endings here, whatever git checked out
            files[name] = files[name].replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
    return files


def make_zip(files: dict[str, bytes]) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        for name, content in files.items():
            info = zipfile.ZipInfo(name, _FIXED_TIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            zf.writestr(info, content)
    return buf.getvalue()


def personal_zip(name: str, upload_link: str, website_address: str = "", website_key: str = "") -> bytes:
    folder = find_companion()
    companion = load_companion(folder)
    config = companion.change_config(companion.EMPTY_CONFIG, your_name=name, upload_link=upload_link,
                                     website_address=website_address, website_key=website_key)
    config = config.replace("\n", "\r\n")  # for Notepad
    return make_zip({**program_files(folder), "config.toml": config.encode("utf-8")})


def member_zip(name: str, upload_link: str) -> bytes:
    """For a member: without the addon's collector role and with Amazing Hub switched off, only guild chat is sent."""
    folder = find_companion()
    companion = load_companion(folder)
    config = companion.change_config(companion.EMPTY_CONFIG, your_name=name, upload_link=upload_link, send_hub_data=False)
    return make_zip({**program_files(folder), "config.toml": config.replace("\n", "\r\n").encode("utf-8")})
