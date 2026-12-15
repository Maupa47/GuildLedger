"""Text widths from a TrueType file, as the game measures a font string: the sum of the glyphs' advance widths.

Standard library only: reads the font's `cmap` (format 4 and 12), `hmtx`, `hhea` and `head` tables. No kerning, as
a simple width; the game's own renderer may differ by a pixel or two on long lines.
"""
from __future__ import annotations

import re
import struct
from functools import lru_cache
from pathlib import Path

# |cAARRGGBB, |r, |T...|t (inline texture), |H...|h (link), |n: the game draws none of them as text
ESCAPES = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|H[^|]*\|h|\|h|\|n")
ICON = re.compile(r"\|T[^|]*\|t")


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

    def width(self, text: str, size: float) -> float:
        """Pixels of the widest line of `text` at `size` px (the game's sizes are pixel heights of the em)."""
        widest = 0.0
        for line in text.split("\n"):
            widest = max(widest, sum(self.advance(c) for c in line) * size / self.units)
        return widest


@lru_cache(maxsize=None)
def load(path: str) -> Font:
    return Font(Path(path))


def visible_text(text: str) -> str:
    """The text the game draws: colour codes, links and textures taken out (an inline texture counts as an M)."""
    return ESCAPES.sub("", ICON.sub("M", text or "")).replace("||", "|")


def measure(path: str, size: float, text: str) -> float:
    return load(path).width(visible_text(text), size or 12)
