"""The website's Classic look uses the hub's own art: this copies it as .png into the website's static folder.

    python tools/web-art.py            write web/amazing_web/static/img/classic/*.png
    python tools/web-art.py --check    exit 1 when a .png is not what the .tga gives (a test runs this)

Only art that is ours goes over: parchment, leather and the cut-corner pieces of tools/make-hub-art.py. Blizzard's
own frame art and font are the game's and stay in the game; the website draws look-alikes for those in CSS
(docs/dev/DECISIONS.md, 2026-12-25). Run it again after make-hub-art.py changed a texture. Standard library only.
"""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "addon" / "AmazingHub" / "Media"
OUT = ROOT / "web" / "amazing_web" / "static" / "img" / "classic"
ART = ["parchment", "leather", "piece-card", "piece-card-hover", "piece-card-selected", "piece-well", "piece-button",
       "piece-button-hover", "piece-button-pressed", "piece-button-disabled", "piece-bar"]

_spec = importlib.util.spec_from_file_location("hub_tga", ROOT / "tools" / "ui-preview" / "tga.py")
tga = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tga)


def png_of(name: str) -> bytes:
    w, h, rgba = tga.read_tga(MEDIA / f"{name}.tga")
    return tga.png_bytes(w, h, rgba)


def stale() -> list[str]:
    """The names whose .png is missing or differs from its .tga."""
    return [n for n in ART if not (OUT / f"{n}.png").is_file() or (OUT / f"{n}.png").read_bytes() != png_of(n)]


def main(argv: list[str]) -> int:
    if "--check" in argv:
        bad = stale()
        for n in bad:
            print(f"web art out of date: {n}.png (run: python tools/web-art.py)")
        return 1 if bad else 0
    OUT.mkdir(parents=True, exist_ok=True)
    for n in ART:
        (OUT / f"{n}.png").write_bytes(png_of(n))
        print(f"{n}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
