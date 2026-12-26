"""The way back into the game (shared/schema.md 10): what the guild website holds for it goes into the hub's `Inbox.lua`.

Active only with a `website.toml` (the officer's personal key, from the website's Officers > Companion) in the
companion's folder. Every few minutes `GET <url>/api/drop`; the answer is written, as plain Lua data, into
`Interface/AddOns/AmazingHub/Inbox.lua`, which the game loads at login and /reload.

The game executes that file, so nothing of the answer is ever copied into it as it came: only numbers, booleans and
strings in lists and tables are written, and every character of a string that is not a letter, digit or one of a few
harmless signs becomes a number escape. The key is a secret: never logged.
"""

from __future__ import annotations

import json
import logging
import math
import os
import re
import subprocess
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Callable

log = logging.getLogger(__name__)

KEY_FILE = "website.toml"
EVERY = 300                    # s between two questions to the website
MAX_BYTES = 2 * 1024 * 1024
MAX_DEPTH = 10
HEADER = ("-- Written by the GuildLedger companion with what waits on the guild website (shared/schema.md 10).\n"
          "-- Data only: this file is executed by the game. Overwritten whenever something changes.\n")
EMPTY: dict[str, Any] = {"v": 1, "signups": [], "plans": [], "answers": [], "wishes": []}


class DropError(RuntimeError):
    pass


class Refused(DropError):
    """The website does not take this key (any more)."""


@dataclass
class Site:
    url: str
    key: str = field(repr=False)


def load_site(folder: Path) -> Site | None:
    path = folder / KEY_FILE
    try:
        raw = tomllib.loads(path.read_text(encoding="utf-8-sig"))
    except FileNotFoundError:
        return None
    except (OSError, UnicodeError, tomllib.TOMLDecodeError):
        raise DropError(f"{KEY_FILE} cannot be read; get a new one on the website (Officers > Companion)") from None
    url, key = str(raw.get("url", "")).rstrip("/"), str(raw.get("key", ""))
    p = urllib.parse.urlsplit(url)
    if not (p.scheme == "https" or p.scheme == "http" and p.hostname in ("127.0.0.1", "localhost")) or not p.hostname:
        raise DropError(f"{KEY_FILE}: the address must start with https://")
    if not re.fullmatch(r"[A-Za-z0-9_-]{20,100}", key):
        raise DropError(f"{KEY_FILE}: the key is damaged; get a new file on the website (Officers > Companion)")
    return Site(url, key)


# ---------------------------------------------------------------------- asking

class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **kw):  # noqa: ANN002, ANN003 - the key must not follow to another address
        return None


def fetch(site: Site) -> bytes:
    req = urllib.request.Request(site.url + "/api/drop", headers={
        "Authorization": f"Bearer {site.key}", "User-Agent": "GuildLedger-companion", "Accept": "application/json"})
    try:
        with urllib.request.build_opener(_NoRedirect).open(req, timeout=20) as r:
            return r.read(MAX_BYTES + 1)
    except urllib.error.HTTPError as e:
        if e.code in (401, 403):
            raise Refused("the website does not accept your key: " + (
                "it is for officers only" if e.code == 403 else "get a new website.toml there (Officers > Companion)")) from None
        raise DropError(f"the website answered {e.code}") from None
    except (urllib.error.URLError, OSError, ValueError) as e:
        raise DropError(f"the website is not reachable ({type(e).__name__})") from None


def read(data: bytes) -> dict[str, Any]:
    if len(data) > MAX_BYTES:
        raise DropError("the website's answer is too large")
    try:
        d = json.loads(data)
    except (ValueError, RecursionError):
        raise DropError("the website's answer is not readable") from None
    if not isinstance(d, dict) or d.get("v") != 1:
        raise DropError("the website speaks a newer format: the companion needs an update")
    if not isinstance(d.get("guild"), str) or not all(isinstance(d.get(k), list) for k in ("signups", "plans", "answers")):
        raise DropError("the website's answer is incomplete")
    if not isinstance(d.get("wishes", []), list):      # a website before the wishlists sends none
        raise DropError("the website's answer is incomplete")
    return {k: d[k] for k in ("v", "at", "guild", "signups", "plans", "answers", "wishes") if k in d}


# ---------------------------------------------------------------------- the Lua file

_PLAIN = re.compile(rb"[A-Za-z0-9 _.,:;/()'+-]")


def _string(s: str) -> str:
    return '"' + "".join(chr(b) if _PLAIN.match(bytes([b])) else f"\\{b:03d}" for b in s.encode("utf-8", "replace")) + '"'


def to_lua(v: Any, depth: int = 0) -> str:
    if depth > MAX_DEPTH:
        raise DropError("the website's answer is nested too deeply")
    if v is True or v is False:
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        if not math.isfinite(v) or abs(v) > 2**53:
            raise DropError("the website's answer holds an impossible number")
        return repr(int(v)) if v == int(v) else repr(float(v))
    if isinstance(v, str):
        return _string(v)
    if isinstance(v, list):
        return "{" + ",".join(to_lua(x, depth + 1) for x in v if x is not None) + "}"
    if isinstance(v, dict):
        return "{" + ",".join(f"[{_string(str(k))}]={to_lua(x, depth + 1)}" for k, x in v.items() if x is not None) + "}"
    raise DropError("the website's answer holds something unexpected")


def render(drop: dict[str, Any]) -> str:
    parts = []
    for k, v in drop.items():
        if isinstance(v, list) and v:            # one entry a line: a person can read the file
            parts.append(f"  {k} = {{\n" + "".join(f"    {to_lua(x)},\n" for x in v) + "  },\n")
        else:
            parts.append(f"  {k} = {to_lua(v)},\n")
    return HEADER + "AmazingHubInbox = {\n" + "".join(parts) + "}\n"


def _content(text: str) -> str:
    """The file without its time stamp: a new time alone is no reason to write."""
    return re.sub(r"(?m)^  at = \d+,\n", "", text)


def inbox_for(sv: Path) -> Path | None:
    """`<game version>/Interface/AddOns/AmazingHub/Inbox.lua` for one account's data file; None without the hub."""
    for up in sv.parents:
        if up.name.upper() == "WTF":
            hub = up.parent / "Interface" / "AddOns" / "AmazingHub"
            return hub / "Inbox.lua" if (hub / "AmazingHub.toc").is_file() else None
    return None


def _keep_out_of_git(path: Path, run: Callable = subprocess.run) -> bool:
    """The admin's AddOns folder links into the repository: git must never see the names in this file (CLAUDE.md
    rule 8). True when it is safe to write."""
    real = path.resolve()
    root = next((p for p in real.parents if (p / ".git").exists()), None)
    if root is None:
        return True
    try:
        r = run(["git", "-C", str(root), "update-index", "--skip-worktree", real.relative_to(root).as_posix()],
                capture_output=True, timeout=20)
        return r.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def write(path: Path, drop: dict[str, Any]) -> bool:
    """Write the file if its content changed. True when it was written."""
    text = render(drop)
    try:
        old = path.read_text(encoding="utf-8")
    except (OSError, UnicodeError):
        old = ""
    if _content(old) == _content(text):
        return False
    if not _keep_out_of_git(path):
        raise DropError("the hub's folder belongs to a git repository and git did not answer: nothing written")
    tmp = path.with_name("Inbox.lua.new")
    try:
        tmp.write_bytes(text.encode("ascii"))
        os.replace(tmp, path)
    except OSError as e:
        tmp.unlink(missing_ok=True)
        raise DropError(f"could not write the hub's Inbox.lua ({type(e).__name__})") from None
    return True


# ---------------------------------------------------------------------- the companion's loop

class Drop:
    """Called on every round of the watch loop; asks the website at most every EVERY seconds. Never fatal."""

    def __init__(self, folder: Path, fetcher: Callable[[Site], bytes] = fetch, clock: Callable[[], float] = time.monotonic):
        self.folder, self.fetch, self.clock = folder, fetcher, clock
        self.next = 0.0
        self.said = ""

    def _say(self, level: int, text: str) -> None:
        if text != self.said:                    # the same trouble is told once, not every five minutes
            self.said = text
            log.log(level, "%s", text)

    def tick(self, svs: list[Path]) -> int:
        """Returns how many files were written."""
        if self.clock() < self.next:
            return 0
        self.next = self.clock() + EVERY
        try:
            site = load_site(self.folder)
            if site is None:
                self.said = ""
                self.next = self.clock() + 30    # the officer may just be putting the file there
                return 0
            trouble = None
            try:
                drop = read(self.fetch(site))
            except Refused as e:
                drop, trouble = EMPTY, e         # a key that was taken back leaves nothing behind
            boxes = {p.resolve(): p for p in map(inbox_for, svs) if p}
            n = sum(write(p, drop) for p in boxes.values())
            if trouble:
                raise trouble
        except DropError as e:
            self._say(logging.WARNING, f"website: {e}")
            return 0
        if not boxes:
            self._say(logging.WARNING, "website: connected, but the Amazing Hub addon was not found beside your WoW data")
            return 0
        self._say(logging.INFO, "connected to the website: its sign-ups and raid weeks go into the game")
        if n:
            log.info("from the website: %d sign-up(s), %d raid week(s), %d answer(s), %d wishlist(s) wait for your next login or"
                     " /reload", *(len(drop.get(k, [])) for k in ("signups", "plans", "answers", "wishes")))
        return n
