"""Discord side of the matching key (instant.py): a button under the link code that opens a small form, and a private
message to the bot with nothing but the key."""

from __future__ import annotations

import logging
import re
from typing import TYPE_CHECKING

import discord as dpy

from .common import NO_MENTIONS, esc

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)
LOOKS_LIKE_KEY = re.compile(r"^\s*[*`]*(?:[A-Za-z0-9]{4}-[A-Za-z0-9]{4}|[A-Z0-9]{8})[*`]*\s*$")   # not "thankyou"


async def enter(bot: "LedgerBot", user: dpy.abc.User, text: str) -> tuple[bool, str]:
    """(linked, answer for the user)."""
    answer = await bot._db(bot._instant.enter, user.id, text)
    log.info("matching key from %s: %s", user.id, f"linked {answer.name}" if answer.ok else "not linked")
    if answer.ok:
        await bot.ops_line(f"⚡ {esc(answer.name)} linked at once to <@{user.id}> with a matching key.")
    return answer.ok, answer.text


class KeyModal(dpy.ui.Modal, title="Your matching key"):
    key = dpy.ui.TextInput(label="The key the game showed you", placeholder="ABCD-EFGH", min_length=8, max_length=16)

    async def on_submit(self, interaction: dpy.Interaction) -> None:
        from .commands import after_link
        await interaction.response.defer(ephemeral=interaction.guild is not None, thinking=True)
        bot: LedgerBot = interaction.client  # type: ignore[assignment]
        ok, text = await enter(bot, interaction.user, self.key.value)
        await interaction.followup.send(text, ephemeral=interaction.guild is not None, allowed_mentions=NO_MENTIONS)
        if ok:
            await after_link(bot, interaction.user.id, interaction)


class KeyButton(dpy.ui.DynamicItem[dpy.ui.Button], template=r"gl:link:key"):
    def __init__(self):
        super().__init__(dpy.ui.Button(label="Enter matching key", style=dpy.ButtonStyle.success,
                                       custom_id="gl:link:key"))

    @classmethod
    async def from_custom_id(cls, interaction, item, match):  # noqa: ARG003
        return cls()

    async def callback(self, interaction: dpy.Interaction) -> None:
        await interaction.response.send_modal(KeyModal())   # a form must be the first answer (5.1)


def key_view() -> dpy.ui.View:
    view = dpy.ui.View(timeout=None)
    view.add_item(KeyButton())
    return view


async def private_message(bot: "LedgerBot", msg: dpy.Message) -> None:
    """A private message to the bot: only something that looks like a key is answered."""
    from .commands import after_link
    if msg.author.bot or bot._instant is None or not LOOKS_LIKE_KEY.match(msg.content or ""):
        return
    ok, text = await enter(bot, msg.author, msg.content)
    try:
        await msg.channel.send(text, allowed_mentions=NO_MENTIONS)
    except dpy.DiscordException as e:
        log.info("matching key: no answer possible to %s: %s", msg.author.id, e)
    if ok:
        await after_link(bot, msg.author.id)
