"""The hub's .tga art as .png, so a browser can draw it. Standard library only.

Reads the TGA kinds the hub's art uses: true colour (type 2) and run-length true colour (type 10), 24 or 32 bits,
either origin. Writes an RGBA PNG.
"""
from __future__ import annotations

import struct
import zlib
from pathlib import Path


def read_tga(path: Path) -> tuple[int, int, bytes]:
    """Width, height and RGBA rows from top to bottom."""
    data = Path(path).read_bytes()
    id_len, cmap_type, kind = data[0], data[1], data[2]
    w, h, bpp, desc = struct.unpack("<HHBB", data[12:18])
    if cmap_type or kind not in (2, 10) or bpp not in (24, 32):
        raise ValueError(f"{path}: TGA type {kind}, {bpp} bits is not supported")
    step = bpp // 8
    pos = 18 + id_len
    count = w * h
    pixels = bytearray()
    if kind == 2:
        raw = data[pos: pos + count * step]
        for i in range(count):
            p = raw[i * step: i * step + step]
            pixels += bytes((p[2], p[1], p[0], p[3] if step == 4 else 255))
    else:
        done = 0
        while done < count:
            head = data[pos]
            pos += 1
            n = (head & 0x7F) + 1
            if head & 0x80:
                p = data[pos: pos + step]
                pos += step
                pixels += bytes((p[2], p[1], p[0], p[3] if step == 4 else 255)) * n
            else:
                for _ in range(n):
                    p = data[pos: pos + step]
                    pos += step
                    pixels += bytes((p[2], p[1], p[0], p[3] if step == 4 else 255))
            done += n
    rows = [bytes(pixels[y * w * 4: (y + 1) * w * 4]) for y in range(h)]
    if not desc & 0x20:          # bottom-left origin: the first row in the file is the bottom one
        rows.reverse()
    return w, h, b"".join(rows)


def png_bytes(w: int, h: int, rgba: bytes) -> bytes:
    def chunk(kind: bytes, body: bytes) -> bytes:
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    raw = b"".join(b"\x00" + rgba[y * w * 4: (y + 1) * w * 4] for y in range(h))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def to_png(src: Path, dst: Path) -> Path:
    w, h, rgba = read_tga(src)
    dst.write_bytes(png_bytes(w, h, rgba))
    return dst
