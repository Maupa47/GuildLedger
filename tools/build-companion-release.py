#!/usr/bin/env python3
"""Build the files that installed companions update from (.github/workflows/release.yml puts them on GitHub).

    python tools/build-companion-release.py dist

  companion.zip, companion-update.txt            what companion.py asks for: the program, and its version and checksum
  GuildLedger-companion.zip, companion-version.txt   the same under the names that versions up to 0.16 ask for

Those old versions accept no "companion.py": only files in a folder "guildledger". So they get it there, together with a
small program that puts it in its place and starts it; companion.py then takes over the settings and removes the rest.
The second pair can go once every officer has the new version. Nothing personal is in any of these files.
"""

from __future__ import annotations

import hashlib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "bot"))
from guildledger_bot.collection.package import load_companion, make_zip, program_files  # noqa: E402

STEP_INTO_NEW_VERSION = '''"""Puts the new companion.py in its place and starts it. The new version then removes this folder."""

import os
import subprocess
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
new = here.parent / "companion.py.new"
new.write_bytes((here / "companion.py").read_bytes())
os.replace(new, here.parent / "companion.py")
try:
    sys.exit(subprocess.call([sys.executable, str(here.parent / "companion.py"), "--just-updated"]))
except KeyboardInterrupt:
    pass
'''


def build(out: Path) -> None:
    files, version = program_files(ROOT / "companion"), load_companion(ROOT / "companion").__version__
    # The order counts: if an old version stops halfway, the program is there before the new start file asks for it.
    for_old = {"guildledger/companion.py": files["companion.py"], "guildledger/__main__.py": STEP_INTO_NEW_VERSION.encode(),
               "guildledger/__init__.py": f'__version__ = "{version}"\n'.encode(), "README.md": files["README.md"],
               "start-companion.cmd": files["start-companion.cmd"]}
    out.mkdir(parents=True, exist_ok=True)
    for zip_name, version_name, content in (("companion.zip", "companion-update.txt", files),
                                            ("GuildLedger-companion.zip", "companion-version.txt", for_old)):
        data = make_zip(content)
        (out / zip_name).write_bytes(data)
        (out / version_name).write_text(f"{version} {hashlib.sha256(data).hexdigest()}\n", encoding="utf-8")
        print(f"{out / zip_name}: version {version}, {len(data) // 1024} KB")


if __name__ == "__main__":
    build(Path(sys.argv[1] if len(sys.argv) > 1 else "dist"))
