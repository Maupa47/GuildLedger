----------------------------------------------------------------------
-- Amazing Hub - wishlists: which class can wear what, and the groups of slots (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-31: "wishlist filterable by only items u can wear with character u lookin at", "filter for wished items for
-- like item slots". Armour, weapons and the tier tokens' classes from public guides for WoW: Forever, 2026-12-31 (not
-- measured in game). What is not known (recipes, shards, quest items) counts as wearable, so that nothing is hidden wrongly.
-- The website has the same rules: web/amazing_web/wear.py (addon/tests/test_hub_wishes.py compares the two).
----------------------------------------------------------------------
local W = AmazingHub.Wishes
if not (W and W.Raids) then return end

local function set(text)
    local out = {}
    for word in text:gmatch("[^,]+") do out[word] = true end
    return out
end
-- What the item database calls the kind of an item, by class. Lighter armour can be worn too.
local ARMOUR = { cloth = 1, leather = 2, mail = 3, plate = 4 }
local WEARS = { MAGE = 1, PRIEST = 1, WARLOCK = 1, DRUID = 2, ROGUE = 2, HUNTER = 3, SHAMAN = 3, PALADIN = 4, WARRIOR = 4 }
-- "2h sword" is a two-hand sword only, "1h sword" the others.
local WEAPONS = {
    WARRIOR = set("dagger,1h sword,1h mace,1h axe,fist weapon,2h sword,2h mace,2h axe,polearm,staff,bow,gun,crossbow,thrown"),
    PALADIN = set("1h sword,1h mace,1h axe,2h sword,2h mace,2h axe,polearm"),
    HUNTER = set("dagger,1h sword,1h axe,fist weapon,2h sword,2h axe,polearm,staff,bow,gun,crossbow,thrown"),
    ROGUE = set("dagger,1h sword,1h mace,1h axe,fist weapon,bow,gun,crossbow,thrown"),
    PRIEST = set("dagger,1h mace,staff,wand"),
    SHAMAN = set("dagger,1h mace,1h axe,fist weapon,2h mace,2h axe,staff"),
    MAGE = set("dagger,1h sword,staff,wand"),
    WARLOCK = set("dagger,1h sword,staff,wand"),
    DRUID = set("dagger,1h mace,fist weapon,2h mace,polearm,staff"),
}
local HANDS = { sword = true, mace = true, axe = true }
local OTHER = set("dagger,fist weapon,polearm,staff,bow,gun,crossbow,thrown,wand")
local SHIELD = set("WARRIOR,PALADIN,SHAMAN")
local OFF_HAND = set("WARRIOR,HUNTER,ROGUE,SHAMAN")   -- a second weapon
local RELICS = { ["^Libram"] = "PALADIN", ["^Totem"] = "SHAMAN", ["^Idol"] = "DRUID" }
local NAMES = {   -- by the item's name: the tier tokens and the class books
    { "^Corrupted .* of the Harbinger$", set("WARRIOR,SHAMAN,WARLOCK") },
    { "^Corrupted .* of the Sentinel$", set("PALADIN,ROGUE,PRIEST") },
    { "^Corrupted .* of the Warden$", set("HUNTER,MAGE,DRUID") },
    { "^Book: Gift of the Wild", set("DRUID") }, { "^Codex: ", set("PRIEST") }, { "^Grimoire of ", set("WARLOCK") },
    { "^Tome of Frost Ward", set("MAGE") }, { "^Tome of Tranquilizing Shot", set("HUNTER") },
}

-- Can `class` ("MAGE") wear or use the item? `facts`: name, slot, kind (ItemDB.lua).
function W.CanWear(class, facts)
    local slot, kind, name = facts.slot or "", facts.kind or "", facts.name or ""
    if not WEARS[class] then return true end
    if slot == "" then
        for _, n in ipairs(NAMES) do if name:find(n[1]) then return n[2][class] == true end end
        return true
    end
    if slot == "shield" then return SHIELD[class] == true end
    if slot == "relic" then
        for start, who in pairs(RELICS) do if name:find(start) then return who == class end end
        return true
    end
    if slot == "back" then return true end   -- cloaks are cloth
    if ARMOUR[kind] then return ARMOUR[kind] <= WEARS[class] end
    if slot == "off hand" and not OFF_HAND[class] then return false end
    if HANDS[kind] then return WEAPONS[class][(slot == "two-hand" and "2h " or "1h ") .. kind] == true end
    if OTHER[kind] then return WEAPONS[class][kind] == true end
    return true
end

-- The groups of the slot filter: { id, text, the slots of the item database }.
W.SLOTS = {
    { "head", "Head", "head" }, { "neck", "Neck", "neck" }, { "shoulder", "Shoulder", "shoulder" }, { "back", "Back", "back" },
    { "chest", "Chest", "chest" }, { "wrist", "Wrist", "wrist" }, { "hands", "Hands", "hands" }, { "waist", "Waist", "waist" },
    { "legs", "Legs", "legs" }, { "feet", "Feet", "feet" }, { "finger", "Rings", "finger" }, { "trinket", "Trinkets", "trinket" },
    { "one", "One-hand weapons", "one-hand,main hand,off hand" }, { "two", "Two-hand weapons", "two-hand" },
    { "off", "Shields, off hand", "shield,held in off hand" }, { "ranged", "Ranged, relics", "ranged,thrown,relic" },
    { "other", "Everything else", "" },
}
local GROUP = {}
for _, g in ipairs(W.SLOTS) do for slot in pairs(set(g[3])) do GROUP[slot] = g[1] end end
-- A tier token is found under the slot of the piece it becomes.
local TOKENS = { Helm = "head", Pauldrons = "shoulder", Chestguard = "chest", Gloves = "hands", Leggings = "legs", Boots = "feet" }
function W.SlotGroup(facts)
    local piece = (facts.slot or "") == "" and (facts.name or ""):match("^Corrupted (%a+) of the ")
    return TOKENS[piece or ""] or GROUP[facts.slot or ""] or "other"
end
