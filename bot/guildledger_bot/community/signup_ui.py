"""The sign-up conversation in Discord (docs/dev/archive/signup-instructions.md 3, phase F2). Logic: signup.py.

One private message that edits itself. Where a person stands is in the database (signup_state), so a button works
after a restart and Verify always continues where they stopped. Buttons and menus have fixed custom_ids. A button
that opens the name form sends the form first and does its database work when the form comes back.
"""

from __future__ import annotations

import logging
from typing import TYPE_CHECKING, Any

import discord as dpy

from .common import NO_MENTIONS, esc, is_officer
from .rolemenus import GROUPS
from .rolemenus_ui import apply_selection
from .signup import CLASS_NAMES, MAX_CHARS, class_name
from .titles import CLASS_COLOURS

if TYPE_CHECKING:
    from ..client import LedgerBot

log = logging.getLogger(__name__)

NOTES = {
    "taken": "**{name}** is already taken by someone else. If it is yours, the in-game link takes it back (**Get my"
             " link code**), or ask an officer.",
    "mine": "**{name}** is already yours.",
    "protected": "**{name}** has a guild rank that needs the in-game link: press **Get my link code**. You can also"
                 " pick another character.",
    "limit": f"You have {MAX_CHARS} characters already; that is the most the sign-up takes.",
    "gone": "That character is no longer on the guild's member list.",
    "locked": "**{name}** is closed for you for now. Try again tomorrow, or ask an officer.",
    "closed": "That was not the class of **{name}** either. The character is closed for you for 24 hours.",
    "day_closed": "The sign-up takes no more tries from you today.",
}


# ------------------------------------------------------------------------------- where a person stands

def look(bot: "LedgerBot", uid: int) -> dict[str, Any]:
    """Everything a screen needs, read in one go on the database thread."""
    s = bot._signup
    step, data = s.get_state(uid)
    rows = s.characters(uid)
    chars = [c for c in rows if c["guid"]]
    pending = [c for c in rows if not c["guid"]]
    member = bool(chars) or any(c["pending"] == "approved" for c in pending)
    fin = bool(data.get("fin"))
    outside = "pending" if pending else "guest" if s.is_guest(uid) else "start"
    if step in ("start", "guest", "pending"):
        # "start" with characters: linked before this sign-up existed, so there is nothing left to ask
        step = outside if not member else "done" if fin or step == "start" else "alts"
    elif step in ("alts", "roles", "done", "main") and not member:
        step = outside
    elif step in ("results", "class", "new") and not data.get("text"):
        step = outside if not member else "done"
    if s.locked_until(uid) and step in ("start", "guest", "results", "class", "new"):
        step = "closed" if not member else "done" if fin else "alts"
    hits, asked = None, None
    if step == "class":
        asked = s.check(uid, *data["pick"]).name if data.get("pick") else None
        if not asked:
            step = "results"
    if step == "results":
        hits = s.search(data["text"], uid)
        data["hits"] = [[h.guild, h.guid] for h in hits.hits]
        s.set_state(uid, step, data)
    done = step == "done"
    return {"step": step, "data": data, "chars": chars, "pending": pending, "member": member, "fin": fin,
            "hits": hits, "asked": asked,
            "classes": s.classes() or sorted((c for c in CLASS_NAMES if CLASS_NAMES[c] in CLASS_COLOURS),
                                             key=class_name),
            "main": bot._links.main_name(uid), "confirms": bot._links.open_for(uid) if done else [],
            "notices": bot._links.notices_for(uid) if done else [],
            "menus": {g: bot._menus.entries(g) for g in bot._menus.groups()}}


def started(bot: "LedgerBot", uid: int) -> bool:
    """Passed the bot check before, or is known already: Verify goes straight on."""
    return bot._gate.passed(uid) or bot._signup.has_record(uid)


def char_list(d: dict[str, Any]) -> str:
    lines = []
    for c in d["chars"]:
        mark = "verified" if c["verified"] else "not verified"
        if not c["in_guild"]:
            mark += ", not in the guild now"
        lines.append(f"- **{esc(c['name'])}**{' (main)' if c['name'] == d['main'] else ''}: {mark}")
    for c in d["pending"]:
        lines.append(f"- **{esc(c['name'])}**: " + ("approved, waits for the member list"
                                                    if c["pending"] == "approved" else "waits for an officer"))
    return "\n".join(lines)


def finish_text(d: dict[str, Any]) -> str:
    if any(c["verified"] and c["in_guild"] for c in d["chars"]):
        return "**You are in.** Your character is linked in game, so everything is open to you."
    return ("**You are in.** Open to you now: the voice channels and the Discord guild chat.\n"
            "The rest of the server opens when you link a character in game: press **Get my link code**.")


# ------------------------------------------------------------------------------- the screens

def class_options(tokens: list[str]) -> list[dpy.SelectOption]:
    return [dpy.SelectOption(label=class_name(t)[:100], value=t[:100]) for t in tokens[:25]]


def build(d: dict[str, Any], note: str = "", role_ids: set[int] | None = None,
          picked: dict[str, list[str]] | None = None, link_button: bool = False) -> tuple[str, dpy.ui.View]:
    from .onboarding_ui import CodeButton
    view = dpy.ui.View(timeout=None)
    step, B, add = d["step"], SignupButton, view.add_item
    green, blue = dpy.ButtonStyle.success, dpy.ButtonStyle.primary

    if step == "start":
        text = "**Who are you?**"
        add(B("name", "I play in the guild", green))
        add(B("guest", "I am a guest"))
    elif step == "guest":
        text = ("You are a **guest**: the voice channels are open to you. When you join the guild, press"
                " **Verify** again, or the button below.")
        add(B("name", "I play in the guild now", green))
    elif step == "closed":
        text = ("The sign-up is closed for you for a day: the class was wrong too often. An officer has been told"
                " and can help you.")
        add(B("guest", "Go on as a guest"))
        add(CodeButton())
    elif step == "results":
        hits, typed = d["hits"], esc(d["data"]["text"])
        if not hits.hits:
            text = f"Nobody called **{typed}** is on the guild's member list."
        else:
            text = f"Which one is yours? You typed **{typed}**."
            if hits.more:
                text += "\nThere are more than these five: search again and type the surname too."
        for i, h in enumerate(hits.hits):
            add(B(f"hit{i}", h.label(), blue))
        add(B("name", "Search again"))
        add(B("new", "Not on the list"))
        if link_button:
            add(CodeButton())
        if d["member"]:
            add(B("back", "Back"))
        else:
            add(B("guest", "Go on as a guest"))
    elif step == "class":
        text = f"**{esc(d['asked'])}**: which class is this character?"
        add(Menu("class", "Choose the class", class_options(d["classes"])))
        add(B("again", "Back"))
    elif step == "new":
        text = (f"**{esc(d['data']['text'])}** is not on the list yet. Choose its class; then an officer looks at it"
                " (or the next member list settles it).")
        add(Menu("new", "Choose the class", class_options(d["classes"])))
        add(B("again", "Back"))
    elif step == "pending":
        text = ("Your character:\n" + char_list(d) + "\nUntil it is decided you are a guest: the voice channels are"
                " open to you. I write to you then.")
        add(B("name", "Name another character"))
    elif step == "alts":
        text = "Your characters:\n" + char_list(d) + "\n\nDo you play more characters in the guild? (optional)"
        add(B("next", "Continue", green))
        add(B("name", "Add another character"))
    elif step == "roles":
        text = "Which **languages** do you speak, and what are you **interested** in? Both are optional."
        for grp in sorted(d["menus"], reverse=True):   # languages first
            chosen = (picked or {}).get(grp)
            options = [dpy.SelectOption(
                label=e.label[:100], value=e.label[:100], emoji=e.emoji or None,
                default=(e.label[:100] in chosen) if chosen is not None else (e.role_id in (role_ids or set())))
                for e in d["menus"][grp]]
            add(Menu(f"rm-{grp}", GROUPS[grp], options, many=True))
        add(B("finish", "Done" if d["fin"] else "Finish", green))
    elif step == "main":
        text = "Which one is your main? Your nickname and class role follow it."
        options = [dpy.SelectOption(label=c["name"][:100], value=c["name"][:100], default=c["name"] == d["main"])
                   for c in d["chars"] if c["in_guild"]][:25]
        if options:
            add(Menu("main", "Choose your main", options))
        add(B("back", "Back"))
    else:   # done: the summary
        text = "Your characters:\n" + char_list(d)
        for n in d["notices"]:
            text += f"\n⚠️ {n}"
        add(B("name", "Add a character"))
        if sum(1 for c in d["chars"] if c["in_guild"]) > 1:
            add(B("main", "Change main"))
        if d["menus"]:
            add(B("roles", "Change roles"))
        add(CodeButton())
        if d["confirms"]:
            from .commands import LinkButton, confirm_text
            c = d["confirms"][0]
            text += "\n\n" + confirm_text(c.name, c.kind)
            add(LinkButton("yes", c.id))
            add(LinkButton("no", c.id))
    return ((note + "\n\n" if note else "") + text)[:1990], view


async def screen(bot: "LedgerBot", user, note: str = "", **kw) -> tuple[str, dpy.ui.View]:
    d = await bot._db(look, bot, user.id)
    return build(d, note, {r.id for r in getattr(user, "roles", [])}, **kw)


async def show(interaction: dpy.Interaction, note: str = "", **kw) -> None:
    """Edit the conversation's one message to where the person stands now."""
    text, view = await screen(interaction.client, interaction.user, note, **kw)  # type: ignore[arg-type]
    await interaction.edit_original_response(content=text, view=view, allowed_mentions=NO_MENTIONS)


async def move(bot: "LedgerBot", uid: int, step: str, **data) -> None:
    def go():
        _, old = bot._signup.get_state(uid)
        bot._signup.set_state(uid, step, {**old, **data})
    await bot._db(go)


# ------------------------------------------------------------------------------- the form

class NameModal(dpy.ui.Modal, title="Your character"):
    name = dpy.ui.TextInput(label="Character name", placeholder="First name, or first name and surname",
                            min_length=2, max_length=48)

    async def on_submit(self, interaction: dpy.Interaction) -> None:
        await interaction.response.defer()
        bot: LedgerBot = interaction.client  # type: ignore[assignment]
        uid = interaction.user.id
        text = " ".join((self.name.value or "").split())
        if len(text) < 2:
            await show(interaction, "Please type at least two letters.")
        elif await bot._db(bot._signup.locked_until, uid):
            await show(interaction, NOTES["day_closed"])
        else:
            await move(bot, uid, "results", text=text)
            await show(interaction)


# ------------------------------------------------------------------------------- buttons

class SignupButton(dpy.ui.DynamicItem[dpy.ui.Button],
                   template=r"gl:su:(?P<act>name|guest|hit[0-4]|again|new|back|next|finish|roles|main)"):
    def __init__(self, act: str, label: str = "?", style: dpy.ButtonStyle = dpy.ButtonStyle.secondary):
        super().__init__(dpy.ui.Button(label=label[:80], style=style, custom_id=f"gl:su:{act}"))
        self.act = act

    @classmethod
    async def from_custom_id(cls, interaction, item, match):  # noqa: ARG003
        return cls(match["act"], item.label or "?")

    async def callback(self, interaction: dpy.Interaction) -> None:
        if self.act == "name":   # the form must be the first answer: no database call before it (5.1)
            await interaction.response.send_modal(NameModal())
            return
        await interaction.response.defer()
        bot: LedgerBot = interaction.client  # type: ignore[assignment]
        uid, s, act = interaction.user.id, bot._signup, self.act
        if act == "guest":
            await be_guest(bot, interaction)
        elif act.startswith("hit"):
            await pick(bot, interaction, int(act[3:]))
        elif act == "new":
            _, data = await bot._db(s.get_state, uid)
            if not data.get("text"):
                await show(interaction)
            elif await bot._db(s.on_list, data["text"]):
                await move(bot, uid, "results")
                await show(interaction, "That character is on the list: press its name.")
            else:
                await move(bot, uid, "new")
                await show(interaction)
        elif act == "next":
            if await bot._db(bot._menus.groups):
                await move(bot, uid, "roles")
                await show(interaction)
            else:
                await finish(bot, interaction)
        elif act == "finish":
            await finish(bot, interaction)
        else:
            if act == "back":   # from a search or the main menu: the summary, or the characters so far
                _, data = await bot._db(s.get_state, uid)
                act = "done" if data.get("fin") else "alts"
            await move(bot, uid, {"again": "results"}.get(act, act))   # else: roles, main (from the summary)
            await show(interaction)


async def be_guest(bot: "LedgerBot", interaction: dpy.Interaction) -> None:
    uid = interaction.user.id

    def go():
        if any(c["guid"] or c.get("pending") == "approved" for c in bot._signup.characters(uid)):
            return False   # an old message: this person has characters by now
        bot._signup.set_guest(uid)
        bot._signup.set_state(uid, "guest")
        return True
    note = await give_roles(bot, interaction) if await bot._db(go) else ""
    await show(interaction, note)


async def pick(bot: "LedgerBot", interaction: dpy.Interaction, i: int) -> None:
    uid = interaction.user.id
    _, data = await bot._db(bot._signup.get_state, uid)
    hits = data.get("hits") or []
    if i >= len(hits):   # an old message
        await show(interaction)
        return
    res = await bot._db(bot._signup.check, uid, *hits[i])
    if res.status == "ok":
        await move(bot, uid, "class", pick=hits[i])
        await show(interaction)
        return
    await move(bot, uid, "results")
    await show(interaction, NOTES[res.status].format(name=esc(res.name)),
               link_button=res.status in ("protected", "taken"))


async def give_roles(bot: "LedgerBot", interaction: dpy.Interaction) -> str:
    problem = await bot.sync_roles(interaction.user.id)
    if not problem:
        return ""
    await officers(bot, f"❌ Sign-up: roles of <@{interaction.user.id}> could not be set: {problem}")
    return "(I could not set your roles; an officer has been told.)"


async def finish(bot: "LedgerBot", interaction: dpy.Interaction) -> None:
    uid = interaction.user.id
    d = await bot._db(look, bot, uid)
    if not d["member"]:   # an old message
        await show(interaction)
        return
    await bot._db(bot._signup.clear_guest, uid)
    await move(bot, uid, "done", fin=True)
    note = await give_roles(bot, interaction)
    if d["fin"]:
        await show(interaction, note)
        return
    await show(interaction, "\n".join(x for x in (finish_text(d), note) if x))
    if any(c["verified"] for c in d["chars"]):
        return   # linked already: no link steps needed
    from .onboarding_ui import welcome_message
    text, view = await welcome_message(bot)
    try:
        await interaction.user.send(text, view=view, allowed_mentions=NO_MENTIONS)
    except dpy.DiscordException:
        await interaction.followup.send(text, view=view, ephemeral=True, allowed_mentions=NO_MENTIONS)


# ------------------------------------------------------------------------------- menus

class Menu(dpy.ui.DynamicItem[dpy.ui.Select], template=r"gl:sum:(?P<what>class|new|main|rm-[a-z]+)"):
    def __init__(self, what: str, placeholder: str = "", options: list[dpy.SelectOption] | None = None,
                 many: bool = False):
        options = options or [dpy.SelectOption(label="(empty)", value="-")]
        super().__init__(dpy.ui.Select(custom_id=f"gl:sum:{what}", placeholder=placeholder or None, options=options,
                                       min_values=0 if many else 1, max_values=len(options) if many else 1))
        self.what = what

    @classmethod
    async def from_custom_id(cls, interaction, item, match):  # noqa: ARG003
        return cls(match["what"], item.placeholder or "", list(item.options), match["what"].startswith("rm-"))

    async def callback(self, interaction: dpy.Interaction) -> None:
        await interaction.response.defer()
        bot: LedgerBot = interaction.client  # type: ignore[assignment]
        values = [v for v in (interaction.data or {}).get("values", []) if v != "-"]
        uid = interaction.user.id
        if self.what.startswith("rm-"):
            grp = self.what[3:]
            note = await apply_selection(bot, interaction, grp, values)
            await show(interaction, note, picked={grp: values})
        elif not values:
            await show(interaction)
        elif self.what == "class":
            await answer(bot, interaction, values[0])
        elif self.what == "new":
            await not_listed(bot, interaction, values[0])
        else:
            note = await bot._db(bot._links.set_main, uid, values[0])
            await move(bot, uid, "done")
            await bot.sync_roles(uid)
            await show(interaction, note)


async def answer(bot: "LedgerBot", interaction: dpy.Interaction, cls: str) -> None:
    uid, s = interaction.user.id, bot._signup
    step, data = await bot._db(s.get_state, uid)
    if step != "class" or not data.get("pick"):   # an old message
        await show(interaction)
        return
    res = await bot._db(s.answer_class, uid, *data["pick"], cls)
    if res.status == "wrong":
        await show(interaction, "That is not right. You have one more try.")
        return
    if res.officers:
        await officers(bot, "⚠️ " + res.officers)
    if res.status != "claimed":
        await move(bot, uid, "results")
        await show(interaction, NOTES[res.status].format(name=esc(res.name)),
                   link_button=res.status in ("protected", "taken"))
        return

    def first_is_main():
        if sum(1 for c in s.characters(uid) if c["guid"]) == 1:
            bot._links.set_main(uid, res.name)
    await bot._db(first_is_main)
    await move(bot, uid, "done" if data.get("fin") else "alts")
    if data.get("fin"):
        await bot.sync_roles(uid)
    await show(interaction, f"**{esc(res.name)}** is yours.")


async def not_listed(bot: "LedgerBot", interaction: dpy.Interaction, cls: str) -> None:
    uid, s = interaction.user.id, bot._signup
    step, data = await bot._db(s.get_state, uid)
    name = data.get("text")
    if step != "new" or not name:   # an old message
        await show(interaction)
        return
    pid, why = await bot._db(s.ask_pending, uid, name, cls)
    if pid is None:
        await move(bot, uid, "results")
        await show(interaction, why)
        return
    await officers(bot, f"🙋 Sign-up: <@{uid}> says they play **{esc(name)}** ({class_name(cls)}), who is not on the"
                        " member list yet. Is that right?", pending_view(pid))
    member = any(c["guid"] for c in await bot._db(s.characters, uid))
    await move(bot, uid, "pending" if not member else "done" if data.get("fin") else "alts")
    await show(interaction, await give_roles(bot, interaction))


# ------------------------------------------------------------------------------- the officers

async def officers(bot: "LedgerBot", text: str, view: dpy.ui.View | None = None) -> None:
    """A line in the officers' channel (/setup signup); without one, in #gl-ops, which cannot carry buttons."""
    cid = await bot.setting("signup.officer_channel")
    channel = bot.get_channel(int(cid)) if cid else None
    if channel is not None:
        try:
            kw = {"view": view} if view is not None else {}
            await channel.send(text[:1990], allowed_mentions=NO_MENTIONS, **kw)
            return
        except dpy.DiscordException as e:
            log.error("officers' channel %s: %s", cid, e)
    if view is not None:
        text += " (No buttons here: set a channel with /setup signup officer_channel:)"
        log.error("sign-up: no officers' channel for a waiting character (/setup signup officer_channel:)")
    await bot.ops_line(text)


async def tell(bot: "LedgerBot", uid: int, text: str) -> None:
    """A private message; nothing happens when the person has them off."""
    try:
        user = bot.get_user(uid) or await bot.fetch_user(uid)
        await user.send(text, allowed_mentions=NO_MENTIONS)
    except dpy.DiscordException as e:
        log.info("message to %s not possible: %s", uid, e)


def pending_view(pid: int) -> dpy.ui.View:
    view = dpy.ui.View(timeout=None)
    view.add_item(PendingButton("ok", pid))
    view.add_item(PendingButton("no", pid))
    return view


class PendingButton(dpy.ui.DynamicItem[dpy.ui.Button], template=r"gl:sup:(?P<act>ok|no):(?P<pid>[0-9]+)"):
    """Approve / Decline in the officers' channel (Manage Roles)."""

    def __init__(self, act: str, pid: int):
        super().__init__(dpy.ui.Button(label="Approve" if act == "ok" else "Decline", custom_id=f"gl:sup:{act}:{pid}",
                                       style=dpy.ButtonStyle.success if act == "ok" else dpy.ButtonStyle.secondary))
        self.act, self.pid = act, pid

    @classmethod
    async def from_custom_id(cls, interaction, item, match):  # noqa: ARG003
        return cls(match["act"], int(match["pid"]))

    async def callback(self, interaction: dpy.Interaction) -> None:
        bot: LedgerBot = interaction.client  # type: ignore[assignment]
        if not is_officer(interaction):
            await interaction.response.send_message("Only officers (Manage Roles) can decide this.", ephemeral=True)
            return
        await interaction.response.defer()
        fn = bot._signup.approve_pending if self.act == "ok" else bot._signup.decline_pending
        p = await bot._db(fn, self.pid, interaction.user.id)
        if p is None:
            await interaction.edit_original_response(view=None)
            await interaction.followup.send("This was settled already.", ephemeral=True)
            return
        uid, name = p["user_id"], esc(p["name"])
        word = "✅ Approved" if self.act == "ok" else "❌ Declined"
        await interaction.edit_original_response(
            content=f"{word} by <@{interaction.user.id}>: <@{uid}> as **{name}**.", view=None,
            allowed_mentions=NO_MENTIONS)
        await bot.sync_roles(uid)
        await tell(bot, uid, f"An officer approved **{name}**: you are in. Press **Verify** on the server again to go"
                   " on." if self.act == "ok" else f"An officer could not confirm **{name}**. Press **Verify** on the"
                   " server again, or ask an officer.")


async def after_upload(bot: "LedgerBot") -> None:
    """A new member list: waiting characters that are on it now become their owner's."""
    for uid, name in await bot._db(bot._signup.resolve_pending):
        await bot.sync_roles(uid)
        await tell(bot, uid, f"**{esc(name)}** is on the guild's member list now: you are in. Press **Verify** on the"
                   " server again to go on.")


async def links_won(bot: "LedgerBot", user_id: int) -> None:
    """Proven links of a user take the same characters from whoever only named them (rule 2)."""
    for other, name in await bot._db(bot._signup.on_links, user_id):
        await officers(bot, f"ℹ️ <@{user_id}> linked **{esc(name)}** in game; <@{other}> had only named it and lost it.")
        await tell(bot, other, f"**{esc(name)}** was linked in game by its player, so it is no longer yours here. If"
                   " that is wrong, ask an officer.")
        await bot.sync_roles(other)
