"""Bot settings an admin changes in Discord (/setup ...), kept in the archive's `state` table.

Rule (docs/dev/archive/PLAN_COMMUNITY.md 5.5): config.toml keeps only secrets and what the process needs to start;
everything else is set live. A setting not made in Discord falls back to the given default (often config.toml).
Pure database logic, no Discord.
"""

from __future__ import annotations

import json
from typing import Any

from ..store import Archive

PREFIX = "setup."


class Settings:
    def __init__(self, archive: Archive):
        self.a = archive
        self._seen: dict[str, Any] = {}  # the last value read or written per key (cached())

    def get(self, key: str, default: Any = None) -> Any:
        v = self.a.get_state(PREFIX + key)
        if v is None or v == "":
            self._seen[key] = None
            return default
        try:
            value = json.loads(v)
        except ValueError:
            return default
        self._seen[key] = value
        return value

    def cached(self, key: str, default: Any = None) -> Any:
        """The value as last read or written, without touching the database (for a form that must open at
        once). The bot reads every setting at start (load_all), so this is current."""
        v = self._seen.get(key)
        return default if v is None else v

    def load_all(self) -> None:
        for k, v in self.all().items():
            self._seen[k] = v

    def set(self, key: str, value: Any) -> None:
        self.a.set_state(PREFIX + key, "" if value is None else json.dumps(value, sort_keys=True,
                                                                           ensure_ascii=False))
        self._seen[key] = value

    def get_int(self, key: str, default: int = 0) -> int:
        v = self.get(key, default)
        try:
            return int(v or 0)
        except (TypeError, ValueError):
            return default

    def get_bool(self, key: str, default: bool = False) -> bool:
        v = self.get(key, None)
        return default if v is None else bool(v)

    def all(self) -> dict[str, Any]:
        out = {}
        for r in self.a.db.execute("SELECT key, value FROM state WHERE key LIKE ? ORDER BY key", (PREFIX + "%",)):
            if r[1] == "":
                continue
            try:
                out[r[0][len(PREFIX):]] = json.loads(r[1])
            except ValueError:
                pass
        return out
