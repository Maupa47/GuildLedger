"""Text widths as the game measures a font string, for the hub's font files and for the game's own font.

The rule, measured on the admin's screenshots of 2026-12-15 (README.md, "Calibrated against the game"): the font's
size in screen pixels is rounded to a whole number, then every letter takes its width rounded down plus one pixel.
So text is 2 to 10 % wider than the font file says, most at small sizes and on small screens.

Standard library only: reads the font's `cmap` (format 4 and 12), `hmtx`, `hhea` and `head` tables. No kerning. The
game's own font is not in the repository: GAME_WIDTHS holds its letters' widths, worked out from the same screenshots.
"""
from __future__ import annotations

import re
import struct
from functools import lru_cache
from pathlib import Path

# |cAARRGGBB, |r, |T...|t (inline texture), |H...|h (link), |n: the game draws none of them as text
ESCAPES = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|H[^|]*\|h|\|h|\|n")
ICON = re.compile(r"\|T[^|]*\|t")


GAME_FONT = "game"           # stands for the game's own font (Friz Quadrata) where a font file's path is expected
SCALE = 1.98                 # screen pixels per unit in the hub's window on the admin's PC (2160 px high, hub at 110 %)

# The game font's letter widths as a share of its size, fitted to 123 labels and lines (mean error 0.8 px a line).
GAME_WIDTHS = {
    ' ': 0.255, '%': 0.760, "'": 0.423, '(': 0.399, ')': 0.298, '+': 0.600, ',': 0.254, '-': 0.488, '.': 0.256,
    '/': 0.476, '0': 0.637, '1': 0.577, '2': 0.642, '3': 0.606, '4': 0.586, '5': 0.634, '6': 0.643, '7': 0.553,
    '8': 0.640, '9': 0.648, ':': 0.260, ';': 0.298, '=': 0.593, 'A': 0.766, 'B': 0.633, 'C': 0.637, 'D': 0.728,
    'E': 0.644, 'F': 0.417, 'G': 0.788, 'H': 0.818, 'I': 0.366, 'L': 0.567, 'M': 1.051, 'N': 0.734, 'O': 0.895,
    'P': 0.538, 'R': 0.586, 'S': 0.616, 'T': 0.464, 'U': 0.686, 'W': 1.004, 'Y': 0.691, 'a': 0.506, 'b': 0.586,
    'c': 0.524, 'd': 0.608, 'e': 0.580, 'f': 0.320, 'g': 0.594, 'h': 0.585, 'i': 0.261, 'j': 0.215, 'k': 0.506,
    'l': 0.256, 'm': 0.950, 'n': 0.619, 'o': 0.632, 'p': 0.629, 'r': 0.353, 's': 0.479, 't': 0.354, 'u': 0.585,
    'v': 0.566, 'w': 0.820, 'x': 0.584, 'y': 0.552, 'z': 0.543,
}
GAME_OTHER = 1.08            # a letter not in the table: IBM Plex Sans times this (the table's mean against it)


class Font:
    def __init__(self, path: Path):
        data = Path(path).read_bytes()
        tables = {}
        (count,) = struct.unpack(">H", data[4:6])
        for i in range(count):
            tag, _, offset, length = struct.unpack(">4sIII", data[12 + 16 * i: 28 + 16 * i])
            tables[tag.decode("latin-1")] = data[offset: offset + length]
        (self.units,) = struct.unpack(">H", tables["head"][18:20])
        (metrics,) = struct.unpack(">H", tables["hhea"][34:36])
        hmtx = tables["hmtx"]
        self.advances = [struct.unpack(">H", hmtx[4 * i: 4 * i + 2])[0] for i in range(metrics)]
        self.cmap = self._cmap(tables["cmap"])

    @staticmethod
    def _cmap(table: bytes) -> dict[int, int]:
        (n,) = struct.unpack(">H", table[2:4])
        best = None
        for i in range(n):
            pid, eid, off = struct.unpack(">HHI", table[4 + 8 * i: 12 + 8 * i])
            fmt = struct.unpack(">H", table[off: off + 2])[0]
            if pid in (0, 3) and fmt in (4, 12) and (best is None or fmt > best[0]):
                best = (fmt, off)
        if best is None:
            return {}
        fmt, off = best
        out: dict[int, int] = {}
        if fmt == 12:
            (groups,) = struct.unpack(">I", table[off + 12: off + 16])
            for g in range(groups):
                start, end, glyph = struct.unpack(">III", table[off + 16 + 12 * g: off + 28 + 12 * g])
                for c in range(start, end + 1):
                    out[c] = glyph + c - start
            return out
        (segx2,) = struct.unpack(">H", table[off + 6: off + 8])
        seg = segx2 // 2
        ends = struct.unpack(f">{seg}H", table[off + 14: off + 14 + segx2])
        starts = struct.unpack(f">{seg}H", table[off + 16 + segx2: off + 16 + 2 * segx2])
        deltas = struct.unpack(f">{seg}h", table[off + 16 + 2 * segx2: off + 16 + 3 * segx2])
        range_at = off + 16 + 3 * segx2
        ranges = struct.unpack(f">{seg}H", table[range_at: range_at + segx2])
        for i in range(seg):
            for c in range(starts[i], ends[i] + 1):
                if c == 0xFFFF:
                    continue
                if ranges[i] == 0:
                    glyph = (c + deltas[i]) & 0xFFFF
                else:
                    at = range_at + 2 * i + ranges[i] + 2 * (c - starts[i])
                    glyph = struct.unpack(">H", table[at: at + 2])[0]
                    if glyph:
                        glyph = (glyph + deltas[i]) & 0xFFFF
                out[c] = glyph
        return out

    def advance(self, char: str) -> int:
        glyph = self.cmap.get(ord(char), 0)
        return self.advances[min(glyph, len(self.advances) - 1)]

    def share(self, char: str) -> float:
        """A letter's width as a share of the font's size."""
        return self.advance(char) / self.units


class GameFont:
    """The game's own font, known by its widths only."""

    def __init__(self, stand_in: Font):
        self.stand_in = stand_in

    def share(self, char: str) -> float:
        return GAME_WIDTHS.get(char) or self.stand_in.share(char) * GAME_OTHER


@lru_cache(maxsize=None)
def load(path: str) -> Font | GameFont:
    if path == GAME_FONT:
        here = Path(__file__).resolve().parents[2] / "addon" / "AmazingHub" / "Media" / "Fonts"
        return GameFont(Font(here / "IBMPlexSans-Regular.ttf"))
    return Font(Path(path))


def pixel_size(size: float, scale: float = SCALE) -> int:
    """The whole number of screen pixels the game draws a font size at."""
    return max(1, int((size or 12) * scale + 0.5))


def line_height(size: float, scale: float = SCALE) -> float:
    """A line of text is as high as its font size, with nothing added (measured on wrapped texts)."""
    return pixel_size(size, scale) / scale


@lru_cache(maxsize=100_000)
def _line(path: str, px: int, line: str) -> int:
    font = load(path)
    return sum(int(font.share(c) * px + 1e-6) + 1 for c in line)


def visible_text(text: str) -> str:
    """The text the game draws: colour codes, links and textures taken out (an inline texture shows as an M)."""
    return ESCAPES.sub("", ICON.sub("M", text or "")).replace("||", "|")


def icon_size(token: str, size: float) -> tuple[float, float]:
    """Width and height in units of an inline texture, |Tfile:height:width:...|t; as high as the text without them."""
    given = [float(n) if re.fullmatch(r"\d+(\.\d+)?", n) else 0.0 for n in token[2:-2].split(":")[1:3]]
    high = (given[0] if given else 0) or size
    return (given[1] if len(given) > 1 else 0) or high, high


def _width(path: str, size: float, px: int, line: str, scale: float) -> int:
    """A line's pixels: its letters, and its inline textures at the size they ask for."""
    icons = sum(round(icon_size(t, size)[0] * scale) for t in ICON.findall(line))
    return icons + _line(path, px, ESCAPES.sub("", line).replace("||", "|"))


def measure(path: str, size: float, text: str, scale: float = SCALE) -> float:
    """Units the widest line of `text` takes in the game."""
    px = pixel_size(size, scale)
    widest = max(_width(path, size, px, line, scale) for line in (text or "").replace("|n", "\n").split("\n"))
    return max(0, widest - 1) / scale          # the pixel after the last letter does not count


TOKEN = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|H[^|]*\|h|\|h|\|n|\|\||\n|.", re.S)


def wrap(path: str, size: float, text: str, width: float, scale: float = SCALE) -> list[str]:
    """`text` as the lines the game breaks it into at `width` units: at spaces, a word too long for a line inside it.
    Colour codes stay where they are (they may open on one line and close on a later one)."""
    px, room = pixel_size(size, scale), width * scale + 1
    lines: list[str] = []
    cur, used = "", 0             # the line being filled, and its width in pixels
    space = None                  # where its last space is: (index after it in cur, width up to and with it)
    for tok in TOKEN.findall(text or ""):
        if tok in ("\n", "|n"):
            lines.append(cur)
            cur, used, space = "", 0, None
            continue
        if tok[0] == "|" and tok != "||" and not tok.startswith("|T"):
            cur += tok
            continue
        step = _width(path, size, px, tok, scale) if tok.startswith("|T") else _line(path, px, tok[-1])
        if tok != " " and used + step > room and used:
            if space:
                head, rest, used = cur[:space[0]].rstrip(" "), cur[space[0]:], used - space[1]
            else:
                head, rest, used = cur, "", 0
            lines.append(head)
            cur, space = rest, None
        cur += tok
        used += step
        if tok == " ":
            space = (len(cur), used)
    lines.append(cur)
    return lines
