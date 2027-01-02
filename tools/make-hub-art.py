"""Textures for Amazing Hub's Forever look that the game has no art for (docs/dev/archive/ui-redesign-instructions.md 6.3).

Writes into addon/AmazingHub/Media/, beside the hub's own art:
    parchment.tga   512 x 512   dark parchment: the page under the tabs, wells and cards (tinted by the addon)
    paper.tga       256 x 256   light parchment: the page of the Open book look where the game's own is missing
    leather.tga     512 x 128   dark leather: title strips, tabs, header bars, the footer
    piece-*.tga                 containers with corners cut at 45 degrees, clear outside the cut, a thin bronze
                                line and a plain canvas fill: card (rest, hover, selected), well, button (rest,
                                hover, pressed, disabled), bar (a leather header bar). The addon draws them with
                                sliced margins (PIECES below: the margin is the cut plus 2) and a tiled middle,
                                so a piece of any size keeps its corners and its grain does not smear.

Both tile without a seam and have no light/dark drift across the tile (only detail smaller than a quarter of it),
so a repeat does not show; the addon gives every element its own offset into them. 32-bit uncompressed TGA, as
the hub's other art. This script is the source: the .tga files are build output and are committed.

    python tools/make-hub-art.py [--preview DIR]     (--preview also writes .png copies to look at)

Standard library only. The same seed gives the same files.
"""

from __future__ import annotations

import argparse
import math
import random
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "addon" / "AmazingHub" / "Media"


def smooth(t: float) -> float:
    return t * t * (3 - 2 * t)


def noise(w: int, h: int, cell: int, rng: random.Random) -> list[list[float]]:
    """Value noise in -1..1 that wraps at the tile's edges; `cell` px between lattice points."""
    gw, gh = w // cell, h // cell
    g = [[rng.uniform(-1, 1) for _ in range(gw)] for _ in range(gh)]
    out = [[0.0] * w for _ in range(h)]
    for y in range(h):
        gy, fy = divmod(y / cell, 1)
        y0, y1, sy = int(gy) % gh, (int(gy) + 1) % gh, smooth(fy)
        r0, r1, row = g[y0], g[y1], out[y]
        for x in range(w):
            gx, fx = divmod(x / cell, 1)
            x0, x1, sx = int(gx) % gw, (int(gx) + 1) % gw, smooth(fx)
            a = r0[x0] + (r0[x1] - r0[x0]) * sx
            b = r1[x0] + (r1[x1] - r1[x0]) * sx
            row[x] = a + (b - a) * sy
    return out


def add(buf, layer, k):
    for row, lrow in zip(buf, layer):
        for x, v in enumerate(lrow):
            row[x] += v * k


def stroke(buf, x, y, angle, length, k, rng, bend=0.0, width=1):
    """A line of brightness `k` drawn with wrap-around; `bend` turns it as it goes."""
    h, w = len(buf), len(buf[0])
    for i in range(int(length)):
        fade = math.sin(math.pi * (i + 0.5) / length)  # thin at both ends
        for d in range(width):
            buf[int(y + d) % h][int(x) % w] += k * fade
        x += math.cos(angle)
        y += math.sin(angle)
        angle += bend + rng.uniform(-0.04, 0.04)


def emboss(buf, k):
    """Light from the top left: brighter where the surface rises toward it."""
    h, w = len(buf), len(buf[0])
    src = [row[:] for row in buf]
    for y in range(h):
        for x in range(w):
            buf[y][x] += (src[y][x] - src[(y + 1) % h][(x + 1) % w]) * k


def parchment(size: int = 512) -> tuple[int, int, list]:
    rng = random.Random(1601)
    b = [[0.0] * size for _ in range(size)]
    add(b, noise(size, size, 64, rng), 2.2)   # the largest detail: an eighth of the tile
    add(b, noise(size, size, 32, rng), 2.0)
    add(b, noise(size, size, 8, rng), 1.6)
    add(b, noise(size, size, 2, rng), 1.4)    # tooth
    for _ in range(1500):                     # fibres, in three directions
        a = rng.choice((0.15, 1.2, 2.3)) + rng.uniform(-0.25, 0.25)
        stroke(b, rng.uniform(0, size), rng.uniform(0, size), a, rng.uniform(6, 26), rng.uniform(1.0, 3.2), rng,
               bend=rng.uniform(-0.03, 0.03))
    for _ in range(26):                       # creases: long, faint, a dark line beside a light one
        x, y, a, n = rng.uniform(0, size), rng.uniform(0, size), rng.uniform(0, math.pi), rng.uniform(60, 120)
        stroke(b, x, y, a, n, -3.0, random.Random(7), bend=0.004)        # the same seed: the same path
        stroke(b, x + 1, y + 1, a, n, 2.0, random.Random(7), bend=0.004)
    for _ in range(18):                       # stain rims
        cx, cy, r = rng.uniform(0, size), rng.uniform(0, size), rng.uniform(10, 34)
        for i in range(int(2 * math.pi * r)):
            t = i / r + rng.uniform(-0.02, 0.02)
            rr = r + 2.5 * math.sin(3 * t) + rng.uniform(-0.6, 0.6)
            b[int(cy + rr * math.sin(t)) % size][int(cx + rr * math.cos(t)) % size] -= 2.2
    for _ in range(900):                      # specks
        b[rng.randrange(size)][rng.randrange(size)] -= rng.uniform(3, 9)
    emboss(b, 0.5)
    base = (46, 37, 28)                       # the lightest depth (a card); the addon tints page and well darker
    px = [[tuple(max(0, min(255, round(c + v * (0.75 + 0.25 * i)))) for i, c in enumerate(base)) for v in row]
          for row in b]
    return size, size, px


def leather(w: int = 512, h: int = 128) -> tuple[int, int, list]:
    rng = random.Random(1602)
    b = [[0.0] * w for _ in range(h)]
    add(b, noise(w, h, 4, rng), 7.0)          # pebbled grain
    add(b, noise(w, h, 8, rng), 4.0)
    add(b, noise(w, h, 2, rng), 3.0)
    add(b, noise(w, h, 32, rng), 2.5)
    for _ in range(70):                       # wrinkles
        stroke(b, rng.uniform(0, w), rng.uniform(0, h), rng.uniform(-0.5, 0.5) + rng.choice((0, math.pi / 2)),
               rng.uniform(18, 60), -7.0, rng, bend=rng.uniform(-0.05, 0.05))
    for _ in range(160):                      # scuffs
        stroke(b, rng.uniform(0, w), rng.uniform(0, h), rng.uniform(-0.3, 0.3), rng.uniform(4, 16),
               rng.uniform(3, 8), rng)
    emboss(b, 1.1)
    base = (58, 38, 24)
    px = [[tuple(max(0, min(255, round(c + v * (1.0 - 0.18 * i)))) for i, c in enumerate(base)) for v in row]
          for row in b]
    return w, h, px


# name: (width, height, cut, margin, fill, line, light, dark, grain). `cut` is the corner's 45 degree cut in px;
# `margin` is what the addon keeps unstretched at each side (SF.PIECES in StyleKit.lua must say the same).
# `light` and `dark` are the 1 px bevel inside the line (lit from the top left); None for no bevel.
# Sizes minus twice the margin divide by 4 (the grain's cells).
PIECES = {
    "card":            (128, 128, 8, 12, (46, 37, 28), (92, 74, 46), None, None, 1.6),
    "card-hover":      (128, 128, 8, 12, (52, 42, 32), (150, 121, 72), None, None, 1.6),
    "card-selected":   (128, 128, 8, 12, (54, 43, 28), (226, 184, 58), None, None, 1.6),
    "well":            (128, 128, 8, 12, (24, 19, 15), (74, 60, 38), (36, 29, 22), (10, 8, 6), 1.2),
    "button":          (64, 32, 5, 8, (54, 46, 38), (122, 100, 62), (84, 73, 60), (30, 25, 20), 2.0),
    "button-hover":    (64, 32, 5, 8, (70, 60, 49), (166, 135, 80), (104, 91, 74), (38, 32, 26), 2.0),
    "button-pressed":  (64, 32, 5, 8, (30, 26, 22), (122, 100, 62), (14, 12, 10), (48, 41, 34), 2.0),
    "button-disabled": (64, 32, 5, 8, (40, 37, 34), (72, 64, 52), None, None, 1.2),
    "bar":             (128, 32, 5, 8, (60, 40, 25), (122, 100, 62), (88, 62, 42), (30, 19, 11), 5.0),
}


# The three extra looks (Looks.lua, 2027-01-02): the same pieces in bronze and for a light page. "paper-*" are see-through
# (FILL_ALPHA), so the page's own paper shows under a card or a list.
PIECES.update({
    "bar-bronze":          (128, 32, 2, 8, (74, 47, 24), (146, 104, 54), (108, 74, 41), (42, 26, 13), 4.0),
    "card-bronze":         (128, 128, 8, 12, (22, 15, 11), (128, 96, 58), (72, 54, 33), (40, 29, 18), 1.6),
    "card-bronze-hover":   (128, 128, 8, 12, (31, 22, 15), (190, 144, 80), (96, 72, 42), (52, 38, 23), 1.6),
    "card-bronze-selected": (128, 128, 8, 12, (38, 27, 16), (232, 186, 60), (120, 90, 40), (60, 44, 20), 1.6),
    "well-bronze":         (128, 128, 8, 12, (12, 9, 7), (96, 71, 41), (24, 18, 13), (5, 4, 3), 1.2),
    "low-bronze":          (64, 32, 5, 8, (22, 15, 11), (128, 96, 58), None, None, 1.6),
    "low-bronze-hover":    (64, 32, 5, 8, (36, 25, 16), (190, 144, 80), None, None, 1.6),
    "paper-low":           (64, 32, 5, 8, (255, 238, 196), (122, 82, 40), None, None, 1.2),
    "paper-low-hover":     (64, 32, 5, 8, (255, 244, 212), (122, 42, 16), None, None, 1.2),
    "paper-card":          (128, 128, 8, 12, (255, 238, 196), (122, 82, 40), None, None, 1.2),
    "paper-card-hover":    (128, 128, 8, 12, (255, 244, 212), (122, 42, 16), None, None, 1.2),
    "paper-card-selected": (128, 128, 8, 12, (255, 246, 216), (150, 30, 10), (150, 30, 10), (150, 30, 10), 1.2),
    "paper-well":          (128, 128, 8, 12, (150, 104, 54), (122, 82, 40), None, None, 1.2),
})
FILL_ALPHA = {"paper-low": 70, "paper-low-hover": 120, "paper-card": 70, "paper-card-hover": 120, "paper-card-selected": 120, "paper-well": 46}


def piece(name: str) -> tuple[int, int, list]:
    w, h, cut, m, fill, line, light, dark, grain = PIECES[name]
    cw, ch = w - 2 * m, h - 2 * m
    rng = random.Random(sum(map(ord, name)))
    g = [[0.0] * cw for _ in range(ch)]
    add(g, noise(cw, ch, 2, rng), grain)
    add(g, noise(cw, ch, 4, rng), grain * 0.7)

    def inside(x: int, y: int) -> bool:
        if x < 0 or y < 0 or x >= w or y >= h:
            return False
        dx, dy = min(x, w - 1 - x), min(y, h - 1 - y)
        return dx + dy >= cut

    def ring(x: int, y: int) -> int:
        """1 on the outline, 2 just inside it, 0 deeper in."""
        if not all(inside(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
            return 1
        if not all(inside(x + i, y + j) for i in (-2, 0, 2) for j in (-2, 0, 2)):
            return 2
        return 0

    px = []
    for y in range(h):
        row = []
        for x in range(w):
            if not inside(x, y):
                # clear, but in the line's colour: a black clear pixel bleeds into the line when the game
                # smooths the texture, and shows as a dark square corner behind the cut
                row.append((*line, 0))
                continue
            r = ring(x, y)
            if r == 1:
                row.append((*line, 255))
            elif r == 2 and light:
                # nearer the top or the left edge than the bottom or the right one. (Half the bottom edge was
                # lit before: tiled along a button, it read as stitches.)
                lit = min(x, y) < min(w - 1 - x, h - 1 - y)
                row.append((*(light if lit else dark), 255))
            else:
                v = g[(y - m) % ch][(x - m) % cw]   # the same grain in the middle and along the edges: they tile
                row.append((*(max(0, min(255, round(c + v))) for c in fill), FILL_ALPHA.get(name, 255)))
        px.append(row)
    return w, h, px


# A window tab, 64 x 32, margin 8: round shoulders, open at the foot, lit from above. (top fill, foot fill, line, the
# lighter line inside it). Drawn stretched, not tiled: the shade runs from top to foot.
TABS = {
    "tab-dark":         ((38, 28, 20), (20, 15, 11), (104, 78, 46), (62, 47, 31)),
    "tab-dark-hover":   ((66, 46, 29), (36, 26, 17), (160, 118, 64), (98, 72, 43)),
    "tab-bronze":       ((186, 112, 40), (96, 54, 20), (236, 182, 92), (222, 152, 74)),
    "tab-leather":      ((88, 54, 29), (58, 35, 19), (122, 84, 46), (112, 74, 42)),
    "tab-leather-hover": ((118, 74, 40), (80, 49, 26), (176, 126, 70), (146, 98, 56)),
    "tab-paper":        ((250, 226, 168), (226, 190, 122), (150, 110, 58), (255, 244, 206)),
}


def tab_piece(name: str) -> tuple[int, int, list]:
    w, h, r = 64, 32, 6
    top, foot, line, inner = TABS[name]

    def inside(x: float, y: float) -> bool:
        if x < 0 or x > w - 1 or y < 0:
            return False
        dx, dy = max(0, r - min(x, w - 1 - x)), max(0, r - y)
        return dx * dx + dy * dy <= r * r + 2

    px = []
    for y in range(h):
        row = []
        for x in range(w):
            if not inside(x, y):
                row.append((*line, 0))
            elif not all(inside(x + i, y + j) for i, j in ((-1, 0), (1, 0), (0, -1))):
                row.append((*line, 255))
            elif not all(inside(x + i, y + j) for i, j in ((-2, 0), (2, 0), (0, -2))):
                row.append((*inner, 255))
            else:
                t = y / (h - 1)
                row.append((*(round(a + (b - a) * t) for a, b in zip(top, foot)), 255))
        px.append(row)
    return w, h, px


def paper(size: int = 256) -> tuple[int, int, list]:
    """Light parchment that tiles: the Open book's page on a client without the game's own book page."""
    rng = random.Random(1603)
    b = [[0.0] * size for _ in range(size)]
    for cell, k in ((64, 5.0), (32, 4.0), (8, 2.2), (2, 2.0)):
        add(b, noise(size, size, cell, rng), k)
    for _ in range(420):
        a = rng.choice((0.15, 1.2, 2.3)) + rng.uniform(-0.25, 0.25)
        stroke(b, rng.uniform(0, size), rng.uniform(0, size), a, rng.uniform(6, 26), rng.uniform(-6, 5), rng)
    base = (214, 180, 122)
    px = [[tuple(max(0, min(255, round(c + v * (0.8 + 0.3 * i)))) for i, c in enumerate(base)) for v in row] for row in b]
    return size, size, px

def write_tga(path: Path, w: int, h: int, px) -> None:
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)   # bottom-left origin, 8 alpha bits
    body = bytearray()
    for row in reversed(px):
        for p in row:
            body += bytes((p[2], p[1], p[0], p[3] if len(p) > 3 else 255))
    path.write_bytes(head + bytes(body))


def write_png(path: Path, w: int, h: int, px) -> None:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    raw = b"".join(b"\x00" + bytes(c for p in row for c in p[:3]) for row in px)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--preview", type=Path, help="also write .png copies into this folder")
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make in (("parchment", parchment), ("leather", leather), ("paper", paper)):
        w, h, px = make()
        write_tga(OUT / f"{name}.tga", w, h, px)
        if a.preview:
            a.preview.mkdir(parents=True, exist_ok=True)
            # two tiles side by side, so a seam or a repeat would show
            write_png(a.preview / f"{name}.png", 2 * w, h, [row + row for row in px])
        print(f"{name}.tga {w}x{h}")
    sheet = []
    for name in [*PIECES, *TABS]:
        w, h, px = tab_piece(name) if name in TABS else piece(name)
        write_tga(OUT / f"piece-{name}.tga", w, h, px)
        # on the preview sheet over a mid grey, so the clear corners show
        sheet += [[(p[:3] if p[3] else (90, 90, 90)) for p in row] + [(90, 90, 90)] * (128 - w) for row in px]
        sheet += [[(90, 90, 90)] * 128 for _ in range(4)]
        print(f"piece-{name}.tga {w}x{h}")
    if a.preview:
        write_png(a.preview / "pieces.png", 128, len(sheet), sheet)


if __name__ == "__main__":
    main()
