"""A screenshot of an HTML page with the Chrome or Edge already on the PC (headless). Standard library only.

Looked for, in order: the UI_PREVIEW_BROWSER environment variable (a full path), Edge and Chrome in their usual
Windows folders, then chrome, chromium and msedge on the PATH.
"""
from __future__ import annotations

import os
import shutil
import struct
import subprocess
import tempfile
import zlib
from pathlib import Path

WINDOWS = [
    r"%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe",
    r"%ProgramFiles%\Microsoft\Edge\Application\msedge.exe",
    r"%ProgramFiles%\Google\Chrome\Application\chrome.exe",
    r"%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe",
    r"%LocalAppData%\Google\Chrome\Application\chrome.exe",
]
ON_PATH = ["google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "chrome", "msedge",
           "microsoft-edge"]


def find() -> str | None:
    env = os.environ.get("UI_PREVIEW_BROWSER")
    if env and Path(env).is_file():
        return env
    for p in WINDOWS:
        full = os.path.expandvars(p)
        if "%" not in full and Path(full).is_file():
            return full
    for name in ON_PATH:
        found = shutil.which(name)
        if found:
            return found
    return None


def crop(png: Path, w: int, h: int) -> None:
    """Keep the top left w x h pixels. Cut from the right and the bottom only, a PNG's rows need no decoding."""
    data, pos, idat, head = png.read_bytes(), 8, b"", b""
    while pos < len(data):
        (size,), kind = struct.unpack(">I", data[pos: pos + 4]), data[pos + 4: pos + 8]
        body = data[pos + 8: pos + 8 + size]
        if kind == b"IHDR":
            head = body
        elif kind == b"IDAT":
            idat += body
        pos += 12 + size
    W, H, depth, colour = struct.unpack(">IIBB", head[:10])
    step = {2: 3, 6: 4}.get(colour)
    if depth != 8 or not step or head[12] or (w >= W and h >= H):
        return
    w, h, raw, row = min(w, W), min(h, H), zlib.decompress(idat), 1 + W * step
    rows = b"".join(raw[y * row: y * row + 1 + w * step] for y in range(h))

    def chunk(kind: bytes, body: bytes) -> bytes:
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    png.write_bytes(data[:8] + chunk(b"IHDR", struct.pack(">II", w, h) + head[8:]) + chunk(b"IDAT", zlib.compress(rows, 6))
                    + chunk(b"IEND", b""))


def screenshot(page: Path, png: Path, size: tuple[int, int], exe: str | None = None, scale: float = 1) -> None:
    """`size` in the page's units; the picture has `scale` pixels for each."""
    exe = exe or find()
    if not exe:
        raise FileNotFoundError("no Chrome or Edge found: set UI_PREVIEW_BROWSER to the browser's full path")
    png.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory() as profile:   # its own profile: never touches the person's browser
        cmd = [exe, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
               "--no-default-browser-check", "--disable-extensions", f"--user-data-dir={profile}",
               "--allow-file-access-from-files", "--virtual-time-budget=1500", f"--force-device-scale-factor={scale:g}",
               # larger than the page: headless Edge takes its (unseen) window edges off the size; cropped below
               f"--window-size={size[0] + 120},{size[1] + 200}", f"--screenshot={png.resolve()}", page.resolve().as_uri()]
        if hasattr(os, "geteuid") and os.geteuid() == 0:
            cmd.insert(1, "--no-sandbox")               # Chrome refuses to run as root otherwise (Linux containers)
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120, check=False)
    if not png.is_file():
        raise RuntimeError(f"the browser made no screenshot ({exe})")
    crop(png, round(size[0] * scale), round(size[1] * scale))
