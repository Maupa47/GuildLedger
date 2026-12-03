"""Small helpers every community command uses: escaping, Discord timestamps, officer check, ephemeral replies."""

from __future__ import annotations

import functools

import discord as dpy
from discord import app_commands

NO_MENTIONS = dpy.AllowedMentions.none()


def ts(t: int | None, style: str = "f") -> str:
    return f"<t:{int(t)}:{style}>" if t else "never"


def esc(s: str | None) -> str:
    return dpy.utils.escape_markdown(s or "?")


def is_officer(inter: dpy.Interaction) -> bool:
    p = getattr(inter, "permissions", None)
    return bool(p and (p.manage_roles or p.administrator))


def is_admin(inter: dpy.Interaction) -> bool:
    p = getattr(inter, "permissions", None)
    return bool(p and (p.manage_guild or p.administrator))


# Commands that must not be answered with "thinking" first: they open a form (a form has to be the first
# answer) or answer in public and defer themselves.
NO_DEFER = {"setup welcome", "collector invite"}


async def defer(inter: dpy.Interaction, ephemeral: bool = True) -> None:
    """Tell Discord we are working on it (it waits 3 s for the first answer, then gives up: "The application
    did not respond"). Harmless when already answered."""
    if not inter.response.is_done():
        await inter.response.defer(ephemeral=ephemeral, thinking=True)


def defer_all(tree: app_commands.CommandTree) -> None:
    """Every slash command and right-click command except NO_DEFER defers before its own code runs, so a database
    call can never make Discord give up (signup-instructions 5.1). Autocomplete is not touched."""
    cmds = list(tree.walk_commands()) + [c for c in tree.get_commands() if isinstance(c, app_commands.ContextMenu)]
    for cmd in cmds:
        if isinstance(cmd, app_commands.Group) or cmd.qualified_name in NO_DEFER:
            continue
        orig = cmd._callback
        if getattr(orig, "__gl_deferred__", False):
            continue

        @functools.wraps(orig)
        async def wrapped(*args, __orig=orig, **kw):
            inter = next((a for a in args if isinstance(a, dpy.Interaction)), None)
            if inter is not None:
                await defer(inter)
            return await __orig(*args, **kw)
        wrapped.__gl_deferred__ = True
        cmd._callback = wrapped


async def reply(inter: dpy.Interaction, text: str, file: dpy.File | None = None,
                view: dpy.ui.View | None = None) -> None:
    """Ephemeral answer, cut to Discord's limit; a follow-up when the interaction was already answered."""
    kw: dict = {"ephemeral": True, "allowed_mentions": NO_MENTIONS}
    if file:
        kw["file"] = file
    if view:
        kw["view"] = view
    if inter.response.is_done():
        await inter.followup.send(text[:1990], **kw)
    else:
        await inter.response.send_message(text[:1990], **kw)
