"""What a new website starts with: the guild's own guides (our rules in our words) and empty raid guides."""

from __future__ import annotations

import re

from . import catalog
from .db import DB, now

GENERAL = [
    ("start-here", "New here? Start with this", "How the guild's tools fit together: the addon pack, Discord and this website.", """
## Three places, one guild

- **In game**: the *Amazing Forever Guild Pack* (two addons from CurseForge). Type `/amazing` to open the guild window: roster, raids, loot, crafts, bank.
- **Discord**: where we talk. The bot there links your Discord account to your character.
- **This website**: the same information on your phone or in the browser, plus guides, pictures and the calendar.

## Link your character once

1. In Discord press **Get my link code** in the bot's message, or type `/link`.
2. In game type `/gl link CODE` (with the addon pack), or write `!link CODE` in guild chat.
3. The game answers with a matching key. Press **Enter matching key** under your code in Discord: you are linked at once.
   No key? Then an officer's collector passes your code on, usually within a few hours, and the bot asks you to confirm.

Without the link the website knows your Discord name only; with it you see the roster, your points and your raids.

## What comes from where

Roster, bank, loot, points and who was in which raid are read in the game by the addon and uploaded by officers' PCs.
The website shows them; it cannot change them. Guides, pictures, polls and the calendar live here.
"""),
    ("raid-week", "How a raid week works", "Sign-up, the published week, your seat and your answer.", """
## The week

A raid week runs **Wednesday to Tuesday**. Raids last three hours and usually start at **20:00 server time**; every time on this website is shown in your own time zone.

## Signing up

You sign up once, not every week: your roles (one to three), which raids you want (10, 20, 40), how many nights a week, and for each weekday **Want**, **Can**, **Backup only** or **No**. Single dates can be set apart, for a holiday or a free evening.

Keep it current: a sign-up counts while it was confirmed in the last 21 days. You need level 58 to sign up and 60 to be seated.

## The published week

Officers normally publish the week on **Friday**. You then see your seat, the day and the time, and you answer **I'll be there** or **Can't make it**. A published raid shows its roster only to those seated in it.

## Who gets a seat

The planner fills the forty first, then the twenties, then the tens. A night marked Want counts more than Can; players who sat out last week are placed first; tanks and healers are kept for the seats only they can fill.
"""),
    ("loot-rules", "Loot and points", "One system for the whole guild: you bid with points.", """
## Earning

- **10 points** for every boss kill.
- **20 points** for a raid night.
- You start with **30** (guests with **60** from 6 January 2027), the most you can hold is **90**, the lowest is **-30** (guests: 0).

Points belong to the player: all your characters share one balance.

## Spending

**Until 5 January 2027** an item costs **30 points** for main spec, **20** for off spec. Main spec goes before off spec; among the same answers the **highest roll** wins.

**From 6 January 2027** you bid for an item: from **60 points** for main spec, from **40** for off spec. Only the winner pays, exactly the bid.

When an item drops you bid for main spec or off spec, or pass. Main spec goes before off spec; then the **highest bid** wins. If two bid the same, a roll decides. You can raise a bid until the time is up, not take it back.

## Wishes

Put the items you hope for on your wishlist. Every raider sees who wishes for what and who reserved it. For raids from 6 January 2027 on you can reserve two of them in the game.
"""),
    ("guests", "Raiding with us as a guest", "For players of other guilds who join our raids.", """
## Without the addon

You can join the guest voice channel in Discord; an officer moves you to the raid's channel when the raid starts.

## With the addon pack

Install the *Amazing Forever Guild Pack* and open `/amazing`: as a guest you see the raid sign-up, your raids and your points. Sign up there; an officer accepts a guest once. After that you get the raid channels in Discord and this part of the website: sign-up, your points and the guides.

Guests fill the seats the guild cannot fill, never lead a raid, and their points cannot go below zero.
"""),
]

RAID_BODY = """
*This page is a frame: the bosses are listed, the tactics are for our raid leads to write in our own words.*

{bosses}
"""
BOSS = """## {name}

**In short:** _what kills us here, in one sentence_

- **Tanks:**
- **Healers:**
- **Damage:**
"""


def slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:60] or "guide"


def guides(db: DB) -> int:
    """Adds the guides that are not there yet; never touches one that exists."""
    made = 0
    for i, (slug, title, summary, body) in enumerate(GENERAL):
        if not db.w1("SELECT 1 FROM guides WHERE slug=?", (slug,)):
            db.x("INSERT INTO guides(slug, title, kind, summary, body, sort, updated) VALUES(?,?,?,?,?,?,?)",
                 (slug, title, "general", summary, body.strip(), i, now()))
            made += 1
    return made


def raid_guide(db: DB, instance_id: int, by: str) -> str | None:
    """Starts the guide of one raid from the catalog's boss list; returns its slug."""
    inst = catalog.instances().get(instance_id)
    if not inst:
        return None
    slug = slugify(inst["name"])
    if not db.w1("SELECT 1 FROM guides WHERE slug=?", (slug,)):
        bosses = "\n".join(BOSS.format(name=b["name"]) for b in inst.get("bosses") or [])
        db.x("INSERT INTO guides(slug, title, kind, instance_id, summary, body, sort, published, updated, updated_by)"
             " VALUES(?,?,?,?,?,?,?,?,?,?)",
             (slug, inst["name"], "raid", instance_id, f"{inst.get('size') or ''} players · {len(inst.get('bosses') or [])} bosses".strip(" ·"),
              RAID_BODY.format(bosses=bosses).strip(), 100, 0, now(), by))
    return slug
