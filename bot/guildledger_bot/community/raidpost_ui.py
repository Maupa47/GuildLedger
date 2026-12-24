"""Discord side of the published raids (raidpost.py): the channel chosen with /setup raids. Nobody is pinged."""

from __future__ import annotations

import logging
from typing import TYPE_CHECKING

import discord as dpy

from .bank_ui import _apply, _channel
from .common import NO_MENTIONS
from .raidpost import DEFAULT_START, parse_start

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)


async def raids_round(bot: "LedgerBot") -> int:
    """One round: each published week's message, then what changed in a week published again. Returns writes done."""
    ch, done = await _channel(bot, "raids.channel"), 0
    if ch is None:
        return 0
    usual = parse_start(await bot.setting("raids.start", DEFAULT_START)) or parse_start(DEFAULT_START)
    names = bool(await bot.setting("raids.names", False))
    for row, w, news in await bot._db(bot._raids.plan, ch.id, usual, names):
        try:
            ids = await _apply(ch, w)
            # remembered before the news go out: a refused message is not tried again every round
            await bot._db(bot._raids.done, ch.id, row, w, ids)
            done += 1
            for text in news:
                await ch.send(text, allowed_mentions=NO_MENTIONS)
                done += 1
        except dpy.Forbidden as e:
            log.error("raids: Discord refused a write in #%s (needs Send Messages, Read Message History): %s", ch, e)
            break
        except dpy.DiscordException as e:
            log.warning("raids: week %s failed: %s", w.key, e)
    return done
