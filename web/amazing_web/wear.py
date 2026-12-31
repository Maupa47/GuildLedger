"""Which class can wear what, and the groups of the wishlist's slot filter (admin, 2026-12-31). The same rules as the
addon's Features/Wishes/WearRules.lua, where the sources stand; addon/tests/test_hub_wishes.py compares the two. What is
not known (recipes, shards, quest items) counts as wearable, so that nothing is hidden wrongly."""

from __future__ import annotations

import re

ARMOUR = {"cloth": 1, "leather": 2, "mail": 3, "plate": 4}
WEARS = {"MAGE": 1, "PRIEST": 1, "WARLOCK": 1, "DRUID": 2, "ROGUE": 2, "HUNTER": 3, "SHAMAN": 3, "PALADIN": 4, "WARRIOR": 4}
WEAPONS = {c: set(w.split(",")) for c, w in {
    "WARRIOR": "dagger,1h sword,1h mace,1h axe,fist weapon,2h sword,2h mace,2h axe,polearm,staff,bow,gun,crossbow,thrown",
    "PALADIN": "1h sword,1h mace,1h axe,2h sword,2h mace,2h axe,polearm",
    "HUNTER": "dagger,1h sword,1h axe,fist weapon,2h sword,2h axe,polearm,staff,bow,gun,crossbow,thrown",
    "ROGUE": "dagger,1h sword,1h mace,1h axe,fist weapon,bow,gun,crossbow,thrown",
    "PRIEST": "dagger,1h mace,staff,wand",
    "SHAMAN": "dagger,1h mace,1h axe,fist weapon,2h mace,2h axe,staff",
    "MAGE": "dagger,1h sword,staff,wand",
    "WARLOCK": "dagger,1h sword,staff,wand",
    "DRUID": "dagger,1h mace,fist weapon,2h mace,polearm,staff",
}.items()}
OTHER = {"dagger", "fist weapon", "polearm", "staff", "bow", "gun", "crossbow", "thrown", "wand"}
SHIELD = {"WARRIOR", "PALADIN", "SHAMAN"}
OFF_HAND = {"WARRIOR", "HUNTER", "ROGUE", "SHAMAN"}
RELICS = {"Libram": "PALADIN", "Totem": "SHAMAN", "Idol": "DRUID"}
NAMES = [(re.compile(p), set(c.split(","))) for p, c in (
    (r"Corrupted .* of the Harbinger$", "WARRIOR,SHAMAN,WARLOCK"), (r"Corrupted .* of the Sentinel$", "PALADIN,ROGUE,PRIEST"),
    (r"Corrupted .* of the Warden$", "HUNTER,MAGE,DRUID"), (r"Book: Gift of the Wild", "DRUID"), (r"Codex: ", "PRIEST"),
    (r"Grimoire of ", "WARLOCK"), (r"Tome of Frost Ward", "MAGE"), (r"Tome of Tranquilizing Shot", "HUNTER"))]


def can_wear(cls: str | None, item: dict) -> bool:
    slot, kind, name = item.get("slot") or "", item.get("kind") or "", item.get("name") or ""
    if cls not in WEARS:
        return True
    if not slot:
        return next((cls in classes for pattern, classes in NAMES if pattern.match(name)), True)
    if slot == "shield":
        return cls in SHIELD
    if slot == "relic":
        return next((who == cls for start, who in RELICS.items() if name.startswith(start)), True)
    if slot == "back":
        return True
    if kind in ARMOUR:
        return ARMOUR[kind] <= WEARS[cls]
    if slot == "off hand" and cls not in OFF_HAND:
        return False
    if kind in ("sword", "mace", "axe"):
        return ("2h " if slot == "two-hand" else "1h ") + kind in WEAPONS[cls]
    return kind in WEAPONS[cls] if kind in OTHER else True


SLOTS = [("head", "Head", ["head"]), ("neck", "Neck", ["neck"]), ("shoulder", "Shoulder", ["shoulder"]), ("back", "Back", ["back"]),
         ("chest", "Chest", ["chest"]), ("wrist", "Wrist", ["wrist"]), ("hands", "Hands", ["hands"]), ("waist", "Waist", ["waist"]),
         ("legs", "Legs", ["legs"]), ("feet", "Feet", ["feet"]), ("finger", "Rings", ["finger"]), ("trinket", "Trinkets", ["trinket"]),
         ("one", "One-hand weapons", ["one-hand", "main hand", "off hand"]), ("two", "Two-hand weapons", ["two-hand"]),
         ("off", "Shields, off hand", ["shield", "held in off hand"]), ("ranged", "Ranged, relics", ["ranged", "thrown", "relic"]),
         ("other", "Everything else", [])]
_GROUP = {slot: group for group, _, slots in SLOTS for slot in slots}
_TOKENS = {"Helm": "head", "Pauldrons": "shoulder", "Chestguard": "chest", "Gloves": "hands", "Leggings": "legs", "Boots": "feet"}


def slot_group(item: dict) -> str:
    """The filter's group of an item; a tier token is found under the slot of the piece it becomes."""
    piece = None if item.get("slot") else re.match(r"Corrupted ([A-Za-z]+) of the ", item.get("name") or "")
    return _TOKENS.get(piece[1] if piece else "") or _GROUP.get(item.get("slot") or "", "other")
