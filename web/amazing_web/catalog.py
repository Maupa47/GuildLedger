"""The item and recipe catalog (shared/catalog/*.json, generated; loaded once, never edited here)."""

from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path

_dirs: list[Path] = []
QUALITY = {0: "poor", 1: "common", 2: "uncommon", 3: "rare", 4: "epic", 5: "legendary"}


def configure(dirs: list[Path]) -> None:
    global _dirs
    _dirs = list(dirs)
    for f in (_load, items, recipes, names, instances, recipes_by_item, _item_words, uses, listed):
        f.cache_clear()


@lru_cache(maxsize=None)
def _load(name: str) -> dict:
    for d in _dirs:
        p = d / name
        if p.is_file():
            try:
                return json.loads(p.read_text(encoding="utf-8"))
            except (OSError, ValueError):
                return {}
    return {}


@lru_cache(maxsize=None)
def items() -> dict[int, dict]:
    return {int(i["id"]): i for i in _load("items.json").get("items", [])}


@lru_cache(maxsize=None)
def recipes() -> dict[int, dict]:
    return {int(r["spell"]): r for r in _load("recipes.json").get("recipes", [])}


@lru_cache(maxsize=None)
def names() -> dict[int, str]:
    return {int(k): v for k, v in _load("names.json").get("names", {}).items()}


@lru_cache(maxsize=None)
def qualities() -> dict[int, int]:
    """Of raid drops that cannot be worn (tokens, recipes, quest items): they are in names.json only."""
    return {int(k): v for k, v in _load("names.json").get("quality", {}).items()}


@lru_cache(maxsize=None)
def instances() -> dict[int, dict]:
    return {int(i["id"]): i for i in _load("instances.json").get("instances", [])}


@lru_cache(maxsize=None)
def recipes_by_item() -> dict[int, list[dict]]:
    out: dict[int, list[dict]] = {}
    for r in recipes().values():
        if r.get("item"):
            out.setdefault(int(r["item"]), []).append(r)
    return out


@lru_cache(maxsize=None)
def uses() -> dict[int, list[dict]]:
    """item id -> the recipes that need it."""
    out: dict[int, list[dict]] = {}
    for r in recipes().values():
        for m in r.get("materials") or []:
            out.setdefault(int(m[0]), []).append(r)
    return out


@lru_cache(maxsize=None)
def listed() -> list[dict]:
    """What the public loot lists say (listed.json): {instance, instance_name, encounter, encounter_name, item}, in boss order."""
    out = []
    for d in _load("listed.json").get("drops", []):
        inst = instances().get(int(d["instance"])) or {}
        bosses = {int(b["id"]): (n, b["name"]) for n, b in enumerate(inst.get("bosses") or [])}
        order, boss = bosses.get(int(d["encounter"]), (999, ""))
        out += [{"instance": int(d["instance"]), "instance_name": inst.get("name") or "?", "encounter": int(d["encounter"]),
                 "encounter_name": boss, "order": order, "item": int(i["id"])} for i in d["items"]]
    return sorted(out, key=lambda r: (r["instance_name"], r["order"]))


def name_of(item_id: int | None, fallback: str | None = None) -> str:
    if not item_id:
        return fallback or "?"
    it = items().get(int(item_id))
    return (it and it.get("name")) or names().get(int(item_id)) or fallback or f"Item {item_id}"


def quality_of(item_id: int | None, fallback: int | None = None) -> int:
    it = items().get(int(item_id or 0))
    q = it.get("quality") if it else qualities().get(int(item_id or 0), fallback)
    return q if isinstance(q, int) else 1


@lru_cache(maxsize=None)
def _item_words() -> list[tuple[str, int]]:
    seen = {i: it.get("name", "") for i, it in items().items()}
    for i, n in names().items():
        seen.setdefault(i, n)
    return sorted((n.lower(), i) for i, n in seen.items() if n)


def find_items(text: str, limit: int = 20) -> list[int]:
    t = text.strip().lower()
    if len(t) < 2:
        return []
    starts = [i for n, i in _item_words() if n.startswith(t)]
    inside = [i for n, i in _item_words() if t in n and not n.startswith(t)]
    known = items()
    out = starts + inside
    out.sort(key=lambda i: (i not in known, -(known.get(i, {}).get("quality") or 0)))
    return out[:limit]


def find_recipes(text: str, limit: int = 20) -> list[dict]:
    t = text.strip().lower()
    if len(t) < 2:
        return []
    out = [r for r in recipes().values() if t in (r.get("name") or "").lower()]
    out.sort(key=lambda r: (not (r.get("name") or "").lower().startswith(t), r.get("name") or ""))
    return out[:limit]
