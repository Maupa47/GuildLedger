"""The guild companion: a small program that runs on your PC while you play World of Warcraft.

The game does not let addons use the internet. Our two addons can only save files on your PC. This program reads
those files, sends what is new to our guild's Discord bot, and brings raid sign-ups from the guild website into the
game. It is started with "start-companion.cmd"; the settings are in "config.toml".

There are two kinds of it, with the same program: the OFFICERS' companion has an upload_link in config.toml and sends
the whole guild log. The MEMBERS' companion has none. It sends much less, and brings in only what is about your own characters.

PRIVACY, THE SHORT VERSION

  What it reads    Two files that WoW writes on every /reload and logout: GuildLedger.lua and AmazingHub.lua.
  What it sends    Guild data only. Part 1 below names every single thing, for officers and for members.
  Where it goes    To three places, and nowhere else (part 2 refuses any other address):
                     1. our guild's Discord    officers: the guild data, through your personal upload link
                     2. our guild's website    your personal key, to ask for sign-ups and raid weeks; members: also the
                                               guild data that a member's companion sends
                     3. GitHub                 nothing, it only downloads new versions of this program
  What it writes   Its own folder, the addon file "Inbox.lua" in the game's AddOns folder, and the Windows start
                   shortcut if you want one.
  Never            Whispers, party and raid chat, passwords, other files, your screen, your keyboard, the running game.

HOW TO READ THIS FILE

  Part 1   What is sent                    Part 6   From the addons' files to a list of guild data
  Part 2   The only door to the internet   Part 7   Sending to Discord or to the website
  Part 3   Settings                        Part 8   From the website into the game
  Part 4   Finding the addons' files       Part 9   Updates and start with Windows
  Part 5   Reading the addons' files       Part 10  The main loop: start reading here

It needs Python 3.11 or newer and nothing else. For developers: shared/schema.md describes every format.
"""

import gzip
import hashlib
import io
import json
import math
import os
import re
import subprocess
import sys
import time
import tomllib
import urllib.error
import urllib.request
import zipfile
from dataclasses import dataclass, field, fields
from pathlib import Path

__version__ = "0.16.1"

HERE = Path(__file__).resolve().parent
CONFIG = HERE / "config.toml"
DATA = HERE / "data"                 # what the program remembers; no chat and no guild data in it
MEMORY = DATA / "memory.json"


class Problem(Exception):
    """Something went wrong that you should read about. The program goes on and tries again later."""


def say(text):
    print(time.strftime("%H:%M:%S"), text, flush=True)


# ======================================================================================================================
# PART 1   PRIVACY: WHAT IS SENT
#
# The program sends "rows": one chat line is one row, one guild bank tab is one row, and so on. Below is every kind of
# row that exists. For the rows of the first addon, only the named fields leave your PC; part 6 does the same for the
# second addon.
# ======================================================================================================================

# From GuildLedger.lua (the addon GuildLedger). The names on the left are the fields as the addon saves them.
SENT_FROM_GUILDLEDGER = {
    # Guild chat. Officer chat only if you switched it on in the game with "/gl officer on".
    "chat": "id  t=time  s=channel  a=author  g=author's game ID  m=text  fd=came from Discord  ed=edited  del=deleted"
            "  src=how it was seen  rb=passed on by",
    # Who joined, left, was kicked, promoted or demoted.
    "event": "id  t=time  w=earliest possible time  p=time is exact  k=what happened  n=member  g=member's game ID"
             "  by=done by  d=new rank  src=how it was seen",
    # The member list.
    "member": "g=game ID  n=name  r=rank number  rn=rank  l=level  c=class  fs=first seen  ls=last seen",
    # Codes that members typed to link their character with their Discord account, and the guild's weekly link key.
    "link": "id  t=time  k=kind  code=the code  tag=Discord name  n=character  g=character's game ID",
    # Errors in our addons: which error, which part, version. Members appear only as a meaningless number.
    "beacon": "t=time  sig=which error  f=part of the addon  v=version  s=set of addons  x=other addons  w=who, as a number",
}

# From AmazingHub.lua (the addon Amazing Hub). Not sent at all with "send_hub_data = false" in config.toml.
SENT_FROM_AMAZING_HUB = {
    "points": "every change of loot points: who, how many, why, by whom",
    "standing": "everybody's current loot points",
    "loot": "who got which item",
    "wishlist": "wishlists for raid loot",
    "wish": "wishlists of the newer kind, and which items are reserved",
    "raid": "past raids: bosses and who was there",
    "signup": "raid sign-ups, with roles, days and times",
    "raidplan": "published raid weeks: who has which seat, and who accepted or declined",
    "raidstats": "how often each member was seated and came",
    "raidnight": "for one raid: seats, answers with the reason given, and who came",
    "calevent": "calendar events and who answered what",
    "poll": "guild polls and who voted for what",
    "bulletin": "the notes on the guild's bulletin board",
    "prof": "professions and recipes of the members",
    "craftorder": "craft orders between members",
    "bank_tab": "what lies in the guild bank",
    "bank_money": "the guild bank's gold",
    "bank_log": "who put what into the guild bank or took it out",
    "bankreq": "requests for items from the guild bank",
    "bankneeds": "what the guild bank needs",
    "altlink": "which characters belong to the same player",
    "trainer": "skill levels that profession trainers ask for",
    "drop": "which boss or monster dropped which item",
}


# A MEMBER'S companion sends only these kinds of the lists above, to our guild's website. The first three only for your OWN
# characters. The others are what every guild member sees; they are marked "unconfirmed" until an officer's upload has them.
SENT_BY_MEMBERS_ABOUT_THEMSELVES = ("signup", "wish", "prof")
SENT_BY_MEMBERS_ABOUT_THE_GUILD = ("chat", "bank_tab", "bank_money", "bank_log", "drop")


def what_a_member_sends(rows, my_characters):
    """Of all rows only the ones above. Officer chat never, and nothing about somebody else's character."""
    def may_go(kind, row):
        if kind in SENT_BY_MEMBERS_ABOUT_THEMSELVES:
            return (row["id"] if kind == "wish" else row["member"]) in my_characters
        return kind in SENT_BY_MEMBERS_ABOUT_THE_GUILD and (kind != "chat" or row.get("s") == "g")

    return [(guild, kind, row) for guild, kind, row in rows if may_go(kind, row)]


def fields_of(kind):
    """The field names of a GuildLedger row: "t=time" stands for the field "t"."""
    return re.findall(r"(?:^|  )(\w+)", SENT_FROM_GUILDLEDGER[kind])


def tell_what_is_sent(settings):
    """Shown in the window at every start."""
    if settings.is_member:
        print("\nWhat this program sends to our guild's website:")
        print("  - guild chat, never officer chat")
        if settings.send_hub_data:
            print("  - the raid sign-up, wishlist and professions of your own characters")
            print("  - what lies in the guild bank and its log, and what bosses dropped, as your game saw it")
        else:
            print("  - nothing from Amazing Hub (send_hub_data = false in config.toml)")
        print("It never sends whispers, party or raid chat, passwords or other files. All details: README.md\n")
        return
    print("\nWhat this program sends to our guild's Discord:")
    print("  - guild chat (officer chat only if you typed /gl officer on), joins, leaves, kicks and ranks")
    print("  - the member list, Discord link codes, errors of our addons")
    if settings.send_hub_data:
        print("  - loot points, loot, wishlists, raids with sign-ups and answers, calendar, polls, bulletin board,")
        print("    professions, craft orders, guild bank, which characters belong together, boss drops")
    else:
        print("  - nothing from Amazing Hub (send_hub_data = false in config.toml)")
    print("It never sends whispers, party or raid chat, passwords or other files. All details: README.md\n")


# ======================================================================================================================
# PART 2   PRIVACY: THE ONLY DOOR TO THE INTERNET
#
# Every contact with the internet goes through the function "internet" below. Nothing else in this file can send
# anything. It refuses every address that is not one of our three places.
# ======================================================================================================================

DISCORD = re.compile(r"https://(?:(?:canary|ptb)\.)?discord(?:app)?\.com/api/webhooks/\d+/[\w-]+(?:\?wait=true)?", re.ASCII)
GITHUB = "https://github.com/Maupa47/GuildLedger/releases/latest/download/"
LARGEST_ANSWER = 5 * 1024 * 1024


@dataclass
class Answer:
    status: int
    headers: dict
    body: bytes


class _StayHere(urllib.request.HTTPRedirectHandler):
    """An answer may not send us (and your key) on to another address."""

    def redirect_request(self, *args, **kwargs):
        return None


def is_allowed(address, website=""):
    if DISCORD.fullmatch(address) or address.startswith(GITHUB):
        return True
    return is_website(website) and address in (website + "/api/drop", website + "/api/upload")


def is_website(address):
    return bool(re.fullmatch(r"https://[\w.-]+(?::\d+)?|http://(?:localhost|127\.0\.0\.1)(?::\d+)?", address, re.ASCII))


def internet(address, body=None, headers=None, website=""):
    """Ask one address, or send `body` to it. The answer, whatever the other side says; Problem if there is none."""
    if not is_allowed(address, website):
        raise Problem("this address is not Discord, the guild website or GitHub: nothing was sent")
    request = urllib.request.Request(address, data=body, headers={"User-Agent": "GuildLedger-companion", **(headers or {})})
    # Only GitHub may pass us on: it keeps its downloads at another address, and we send it nothing.
    opener = urllib.request.build_opener() if address.startswith(GITHUB) else urllib.request.build_opener(_StayHere)
    try:
        try:
            reply = opener.open(request, timeout=30)
        except urllib.error.HTTPError as error:
            reply = error                               # an answer too, only not a good one
        with reply:
            names = {name.lower(): value for name, value in reply.headers.items()}
            return Answer(reply.status, names, reply.read(LARGEST_ANSWER + 1))
    except (OSError, ValueError) as error:
        raise Problem(f"no connection ({type(error).__name__})") from None      # never the address: it is private


# ======================================================================================================================
# PART 3   SETTINGS (config.toml)
# ======================================================================================================================

EMPTY_CONFIG = """\
# Settings of the guild companion. Change a line with Notepad, save, and start the companion again.
#
# PRIVATE: upload_link and website_key work like passwords. Never send this file to anyone and never post it.

# Your name in the guild. An officer's name is sent along with the uploads.
your_name = ""

# PRIVATE, only for officers. Your personal link to our guild's Discord. Without it this is a member's companion.
upload_link = ""

# The guild website, and PRIVATE your personal key for it. Without a key nothing comes from the website into the game.
website_address = ""
website_key = ""

# true:  also send loot, raids, professions and the guild bank (the README lists everything).
# false: send only guild chat, joins and leaves, the member list, link codes and errors of our addons.
send_hub_data = true

# Start the companion together with Windows: true, false, or "ask" to be asked at the next start.
start_with_windows = "ask"

# Get new versions of the companion by itself.
update_automatically = true

# Only if the companion does not find your game: the World of Warcraft folder, for example 'D:\\Games\\World of Warcraft'
wow_folder = ''
"""


@dataclass
class Settings:
    your_name: str = ""
    upload_link: str = field(default="", repr=False)
    website_address: str = ""
    website_key: str = field(default="", repr=False)
    send_hub_data: bool = True
    start_with_windows: bool | str = "ask"
    update_automatically: bool = True
    wow_folder: str = ""

    @property
    def is_member(self):
        """A member's companion: it sends less, and to the website (part 1)."""
        return not self.upload_link and bool(self.website_key)


def change_config(text, **changes):
    """The text of config.toml with some settings changed. Everything else stays as it is, also the comments."""
    for name, value in changes.items():
        line = f"{name} = {json.dumps(value, ensure_ascii=False)}"
        text, found = re.subn(rf"(?m)^{name}\s*=.*$", lambda _: line, text, count=1)
        if not found:
            text = f"{line}\n{text}"
    return text


def save_config(**changes):
    write_file(CONFIG, change_config(CONFIG.read_text(encoding="utf-8-sig"), **changes))


def load_settings():
    if not CONFIG.exists():
        write_file(CONFIG, EMPTY_CONFIG)
    try:
        raw = tomllib.loads(CONFIG.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError) as error:
        raise Problem(f"config.toml cannot be read: {error}") from None
    for setting in fields(Settings):
        value = raw.get(setting.name, setting.default)
        if type(value) is not type(setting.default) and setting.name != "start_with_windows":
            raise Problem(f"config.toml: {setting.name} must look like in this example: {setting.name} ="
                          f" {json.dumps(setting.default)}")
    if raw.get("start_with_windows", "ask") not in (True, False, "ask"):
        raise Problem('config.toml: start_with_windows must be true, false or "ask"')
    settings = Settings(**{s.name: raw[s.name] for s in fields(Settings) if s.name in raw})
    settings.your_name = " ".join(settings.your_name.split()) or "collector"
    settings.website_address = settings.website_address.rstrip("/")
    if not settings.is_member and not DISCORD.fullmatch(settings.upload_link):
        raise Problem("config.toml has no working upload_link. Get your companion again in our Discord channel"
                      " companion-setup.")
    return settings


def write_file(path, content):
    """Write a file so that it is never half written, even if the PC goes off in between."""
    path.parent.mkdir(parents=True, exist_ok=True)
    new = path.with_name(path.name + ".new")
    new.write_bytes(content if isinstance(content, bytes) else content.encode("utf-8"))
    os.replace(new, path)


# ======================================================================================================================
# PART 4   FINDING THE ADDONS' FILES
#
# WoW keeps them in <World of Warcraft>/_forever_/WTF/Account/<account>/SavedVariables. Only folders of that shape are
# looked at. Somebody with two game accounts has two of them, and both are read.
# ======================================================================================================================

GAME_VERSIONS = ("_forever_", "_classic_beta_")         # never another WoW version: there you may be in another guild
USUAL_PLACES = ("", "Games", "Spiele", "Program Files (x86)", "Program Files", "Battle.net", "Blizzard")


def find_saved_files(wow_folder=""):
    """Every GuildLedger.lua on this PC. The file AmazingHub.lua lies beside it."""
    found = {}
    for folder in [Path(wow_folder)] if wow_folder else usual_wow_folders():
        for inside in (*(f"{v}/WTF/Account/*/SavedVariables/" for v in GAME_VERSIONS), "WTF/Account/*/SavedVariables/", ""):
            try:
                for file in folder.glob(inside + "GuildLedger.lua"):
                    found[str(file.resolve()).lower()] = file
            except OSError:
                pass                                    # a drive without a disc, a folder we may not open
    return [found[key] for key in sorted(found)]


def usual_wow_folders():
    if os.name == "nt":
        drives = [Path(f"{letter}:/") for letter in "CDEFGHIJKLMNOPQRSTUVWXYZAB"]
    else:
        drives = [Path.home(), Path("/Applications"), Path.home() / ".wine/drive_c"]
    return wow_folders_from_windows() + [drive / place / "World of Warcraft" for drive in drives for place in USUAL_PLACES]


def wow_folders_from_windows():
    """Where Battle.net told Windows that WoW is installed."""
    if os.name != "nt":
        return []
    import winreg
    found = []
    for user in (winreg.HKEY_LOCAL_MACHINE, winreg.HKEY_CURRENT_USER):
        for software in (r"SOFTWARE\WOW6432Node", "SOFTWARE"):
            try:
                with winreg.OpenKey(user, software + r"\Blizzard Entertainment\World of Warcraft") as key:
                    folder = Path(winreg.QueryValueEx(key, "InstallPath")[0])
            except OSError:
                continue
            found.append(folder.parent if folder.name.startswith("_") else folder)     # ...\World of Warcraft\_retail_
    return found


# ======================================================================================================================
# PART 5   READING THE ADDONS' FILES
#
# WoW saves them as Lua text:   GuildLedgerDB = { ["guilds"] = { ["name"] = "Amazing", }, }
# read_lua turns that into Python: a Lua table becomes a dict, or a list if its keys are 1, 2, 3 and so on.
# ======================================================================================================================

LUA_PIECE = re.compile(r"""\s+ | --\[\[.*?\]\] | --[^\n]*                                  # nothing: spaces, comments
    | (?P<text>"(?:[^"\\]|\\.)*" | '(?:[^'\\]|\\.)*')
    | (?P<number>-?\s*(?:0[xX][0-9a-fA-F]+ | (?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)? | inf\b | nan\b))
    | (?P<name>[A-Za-z_]\w*)
    | (?P<sign>[{}\[\]=,;])""", re.VERBOSE | re.DOTALL)
LUA_ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "a": "\a", "b": "\b", "f": "\f", "v": "\v"}
LUA_WORDS = {"true": True, "false": False, "nil": None}


def read_lua(content):
    """{variable: value} from the bytes of a saved file. ValueError if it is not a complete one."""
    source = content.removeprefix(b"\xef\xbb\xbf").decode("latin-1")
    pieces, position = [], 0
    while position < len(source):
        piece = LUA_PIECE.match(source, position)
        if not piece:
            raise ValueError(f"unexpected character at position {position}")
        if piece.lastgroup:
            pieces.append((piece.lastgroup, piece.group(piece.lastgroup)))
        position = piece.end()
    pieces.reverse()                                    # so that pop() takes the next one
    variables = {}
    try:
        while pieces:
            kind, name = pieces.pop()
            if kind != "name":
                raise ValueError(f"expected a variable, found {name[:20]!r}")
            _expect(pieces, "=")
            variables[name] = _lua_value(pieces)
            if pieces and pieces[-1][1] == ";":
                pieces.pop()
    except IndexError:
        raise ValueError("the file ends too early") from None
    return variables


def _expect(pieces, sign):
    kind, found = pieces.pop()
    if (kind, found) != ("sign", sign):
        raise ValueError(f"expected {sign!r}, found {found[:20]!r}")


def _lua_value(pieces):
    kind, piece = pieces.pop()
    if kind == "text":
        return _lua_text(piece[1:-1])
    if kind == "number":
        return _lua_number(piece)
    if kind == "name" and piece in LUA_WORDS:
        return LUA_WORDS[piece]
    if piece == "{":
        return _lua_table(pieces)
    raise ValueError(f"unexpected {piece[:20]!r}")


def _lua_table(pieces):
    table, position = {}, 1
    while pieces[-1] != ("sign", "}"):
        if pieces[-1] == ("sign", "["):                 # ["key"] = value
            pieces.pop()
            key = _lua_value(pieces)
            _expect(pieces, "]")
            _expect(pieces, "=")
        elif pieces[-1][0] == "name" and pieces[-2] == ("sign", "="):       # key = value
            key = pieces.pop()[1]
            pieces.pop()
        else:                                           # only a value: its key is its position
            key, position = position, position + 1
        value = _lua_value(pieces)
        if value is not None:
            table[key] = value
        if pieces[-1] in (("sign", ","), ("sign", ";")):
            pieces.pop()
        elif pieces[-1] != ("sign", "}"):
            raise ValueError(f"expected ',' or '}}', found {pieces[-1][1][:20]!r}")
    pieces.pop()
    if table and all(type(key) is int for key in table) and set(table) == set(range(1, len(table) + 1)):
        return [table[number] for number in range(1, len(table) + 1)]
    return table


def _lua_text(text):
    def character(escape):
        code = escape[1]
        if not code[0].isdigit():
            return LUA_ESCAPES.get(code, code)
        if int(code) > 255:
            raise ValueError(f"impossible character \\{code}")
        return chr(int(code))
    if "\\" in text:
        text = re.sub(r"\\(\d{1,3}|.)", character, text, flags=re.DOTALL)
    return text.encode("latin-1").decode("utf-8", errors="replace")


def _lua_number(text):
    text = re.sub(r"\s", "", text)
    if "x" in text.lower():
        return int(text, 16)
    if re.fullmatch(r"-?\d+", text):
        return int(text)
    number = float(text)                                # the game writes large whole numbers as 1.7944226813e+15
    return int(number) if number.is_integer() and abs(number) < 2**63 else number


# Small helpers to take a value out of a saved table. The files are written by a game: anything may be missing.

def table(value):
    """The value as a dict, whatever it was."""
    return value if isinstance(value, dict) else dict(enumerate(value, 1)) if isinstance(value, list) else {}


def entries(value):
    """The value as a list, in the order of its numbers."""
    if isinstance(value, dict):
        return [value[key] for key in sorted(k for k in value if type(k) is int)]
    return value if isinstance(value, list) else []


def whole(value):
    """The value as a whole number, or None."""
    try:
        return int(float(value))
    except (TypeError, ValueError, OverflowError):
        return None


def text(value):
    return value if isinstance(value, str) else ""


def pick(row, *names):
    """Only these fields of a row, and only simple values. Everything else stays on your PC."""
    return {name: row[name] for name in names if isinstance(row.get(name), (str, int, float, bool))}


# ======================================================================================================================
# PART 6   FROM THE ADDONS' FILES TO A LIST OF GUILD DATA
#
# The result is always the same: a list of (guild, kind, row). The kinds are the ones listed in part 1. The bot knows
# what to do with each; two officers may send the same thing, the bot keeps it once.
# ======================================================================================================================

READABLE_SCHEMAS = (1, 2, 3)                            # versions of the format that GuildLedger saves


def guild_names(guildledger):
    """{guild number: guild name} from GuildLedger.lua."""
    guilds = table(table(guildledger.get("GuildLedgerDB")).get("guilds"))
    return {str(number): text(table(guild).get("name")) for number, guild in guilds.items() if isinstance(guild, dict)}


def rows_from_guildledger(saved):
    root = saved.get("GuildLedgerDB")
    if not isinstance(root, dict) or not root:
        return []
    if root.get("schema") not in READABLE_SCHEMAS:
        raise ValueError("the addon GuildLedger is newer than this companion")
    rows = []
    for number, guild in table(root.get("guilds")).items():
        if not isinstance(guild, dict):
            continue
        for kind, place in (("chat", "chat"), ("event", "ev")):
            found = [pick(row, *fields_of(kind)) for row in entries(guild.get(place)) if isinstance(row, dict)]
            found.sort(key=lambda row: (whole(row.get("t")) or 0))
            rows += [(str(number), kind, row) for row in found]
        members = [pick({**member, "g": game_id}, *fields_of("member"))
                   for game_id, member in table(guild.get("roster")).items() if isinstance(member, dict)]
        if members and whole(guild.get("rosterAt")):
            rows.append((str(number), "roster", {"at": whole(guild["rosterAt"]), "members": members}))
        for kind, place in (("link", "links"), ("beacon", "beacons")):
            rows += [(str(number), kind, pick(row, *fields_of(kind))) for row in entries(guild.get(place))
                     if isinstance(row, dict)]
    return rows


def rows_from_amazing_hub(saved, names, saved_at):
    """`names`: the guilds that GuildLedger knows. Data of any other guild stays on your PC."""
    rows = []
    guilds = {key: hub for key, hub in table(saved.get("AmazingHubDB")).items()
              if isinstance(key, str) and "-" in key and not key.startswith("_") and isinstance(hub, dict)}
    for key, hub in guilds.items():                     # key: "<guild name>-<realm>"
        if key.endswith("-") and any(other != key and other.startswith(key) for other in guilds):
            continue                                    # an old copy from a version that did not save the realm
        number = next((n for n, name in names.items() if name and key.startswith(name + "-")), None)
        if number is None and len(names) == 1:
            number = next(iter(names))
        if number is not None:
            for part in (loot_rows(hub, saved_at), raid_rows(hub), guild_life_rows(hub, saved_at), craft_and_bank_rows(hub),
                         drop_rows(hub)):
                rows += [(number, kind, row) for kind, row in part]
    return rows


def character(key):
    """"Ann Brook-Realm" -> "Ann Brook"."""
    return key.split("-", 1)[0].strip()


def short_hash(value, length):
    return hashlib.sha1(value.encode("utf-8")).hexdigest()[:length]


def item_name(link):
    """The name inside a WoW item link."""
    found = re.search(r"\|h\[(.*?)\]\|h", link)
    return found[1] if found else ""


def loot_rows(hub, saved_at):
    """Loot points, who got what, wishlists, past raids."""
    pools = [("", hub.get("points"))] + [(str(name), core["points"]) for name, core in table(hub.get("cores")).items()
                                         if isinstance(core, dict) and isinstance(core.get("points"), dict)]
    for pool, points in pools:
        points = table(points)
        for change in map(table, entries(points.get("log"))):
            name = text(change.get("name")) or text(change.get("key"))
            when, amount = whole(change.get("ts")), decimal(change.get("delta"))
            if when is None or amount is None or not name:
                continue
            member, kind = name.strip().lower(), text(change.get("kind")) or "adjust"
            author, reason = text(change.get("author")), text(change.get("reason"))
            yield "points", {"id": f"{pool}|{when}|{member}|{amount:g}|{kind}|{author}|{short_hash(reason, 8)}",
                             "pool": pool, "t": when, "member": member, "name": name, "delta": amount, "kind": kind,
                             "reason": reason, "by": author}
        alts = {}                                       # main character -> the others that share its points
        for alt, main in table(table(points.get("config")).get("packAlts")).items():
            if isinstance(alt, str) and isinstance(main, str):
                alts.setdefault(main.strip().lower(), []).append(alt)
        for key, standing in table(points.get("standings")).items():
            if isinstance(standing, dict):
                name = text(standing.get("name")) or str(key)
                member = name.strip().lower()
                yield "standing", {"pool": pool, "member": member, "name": name, "class": text(standing.get("class")),
                                   "cur": decimal(standing.get("current")) or 0,
                                   "earned": decimal(standing.get("earned")) or 0,
                                   "spent": decimal(standing.get("spent")) or 0,
                                   "mode": text(points.get("mode")) or "dkp", "seen": saved_at,
                                   "alts": sorted(alts.get(member, []))}

    for won in map(table, entries(hub.get("lootHistory"))):
        when, name, link = whole(won.get("timestamp")), text(won.get("player")), text(won.get("itemLink"))
        if when is None or not name:
            continue
        in_link = re.search(r"item:(\d+)", link)
        item, member = int(in_link[1]) if in_link else whole(won.get("itemId")), name.strip().lower()
        yield "loot", {"id": f"{member}|{item}|{when // 300}", "t": when, "member": member, "name": name, "item": item,
                       "item_name": text(won.get("itemName")) or item_name(link), "link": link,
                       "q": whole(won.get("quality")), "raid": text(won.get("raid"))}

    for key, wishes in table(hub.get("guildWishlists")).items():
        if isinstance(wishes, dict):
            name = text(wishes.get("name")) or str(key)
            items = [{"item": whole(wish["itemId"]), "name": item_name(text(wish.get("itemLink"))),
                      "ord": whole(wish.get("order")), "off": bool(wish.get("isOffspec"))}
                     for wish in map(table, entries(wishes.get("wishlist"))) if whole(wish.get("itemId"))]
            items.sort(key=lambda item: (item["ord"] is None, item["ord"] or 0))
            yield "wishlist", {"member": name.strip().lower(), "name": name, "class": text(wishes.get("class")),
                               "items": items, "seen": saved_at}

    for key, raid in table(table(hub.get("raidTracker")).get("sessions")).items():
        raid = table(raid)
        start, place = whole(raid.get("startTime")) or whole(key), whole(raid.get("instanceID"))
        if raid and start is not None:
            bosses = [{"id": whole(boss.get("id")), "name": text(boss["name"]), "ok": bool(boss.get("success")),
                       "t": whole(boss.get("endTime")) or whole(boss.get("startTime"))}
                      for boss in map(table, entries(raid.get("encounters"))) if boss.get("name")]
            yield "raid", {"id": f"{place}|{start}", "inst": place, "name": text(raid.get("name")) or "Raid",
                           "start": start, "end": whole(raid.get("endTime")), "size": whole(raid.get("size")),
                           "guild_raid": None if raid.get("isGuildRaid") is None else bool(raid["isGuildRaid"]),
                           "bosses": bosses,
                           "players": sorted(str(name) for name, there in table(raid.get("players")).items() if there)}


def decimal(value):
    """The value as a number, or None."""
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def raid_rows(hub):
    """Raid sign-ups, published weeks with the answers, attendance. These records are sent whole, as the addon wrote
    them, so that a later version of the addon can read them back."""
    raids = table(hub.get("org"))
    for key, entry in table(raids.get("signups")).items():
        signup = table(table(entry).get("rec"))
        if isinstance(key, str) and whole(signup.get("at")):
            yield "signup", {"member": character(key).lower(), "name": character(key), "at": whole(signup["at"]),
                             "off": bool(signup.get("off")), "rec": signup}
    all_answers = table(raids.get("answers"))
    for week, plan in table(raids.get("plans")).items():
        plan = table(plan)
        if whole(week) and whole(plan.get("rev")) and isinstance(plan.get("v"), dict):
            yield "raidplan", {"week": whole(week), "rev": whole(plan["rev"]), "at": whole(plan.get("at")) or 0,
                               "by": text(plan.get("by")), "plan": plan["v"],
                               "answers": table(all_answers.get(week)) or table(all_answers.get(whole(week)))}
    counts = table(raids.get("statsDoc"))
    if whole(counts.get("rev")) and isinstance(counts.get("v"), dict):
        yield "raidstats", {"rev": whole(counts["rev"]), "at": whole(counts.get("at")) or 0,
                            "by": text(counts.get("by")), "stats": counts["v"]}
    for key, night in table(raids.get("nights")).items():
        night = table(night)
        if isinstance(key, str) and night.get("id") == key and whole(night.get("w")) and whole(night.get("st")):
            yield "raidnight", {"id": key, "week": whole(night["w"]), "rec": night}


def guild_life_rows(hub, saved_at):
    """Calendar, polls, bulletin board, newer wishlists, which characters belong together."""
    revisions = table(table(hub.get("sync")).get("rev"))

    def revision(what, key):
        return whole(table(revisions.get(what)).get(key)) or 0

    calendar = table(hub.get("calendar"))
    deleted = table(calendar.get("deleted"))
    for key, event in table(calendar.get("events")).items():
        if isinstance(key, str) and key not in deleted and isinstance(event, dict) and whole(event.get("when")):
            shown = pick(event, "title", "when", "size", "note", "kind", "author", "createdAt", "canceled")
            shown["rsvps"] = {who: pick(answer, "name", "status", "role", "ts")
                              for who, answer in table(event.get("rsvps")).items()
                              if isinstance(who, str) and isinstance(answer, dict) and not answer.get("ally")}
            yield "calevent", {"id": key, "rev": revision("event", key), "at": whole(event.get("createdAt")) or 0,
                               "rec": shown}
    for key, when in deleted.items():
        if isinstance(key, str):
            yield "calevent", {"id": key, "rev": revision("event", key), "at": whole(when) or 0, "gone": True, "rec": {}}

    for key, poll in table(table(hub.get("polls")).get("list")).items():
        poll = table(poll)
        options = [option for option in entries(poll.get("options")) if isinstance(option, str)]
        if isinstance(key, str) and text(poll.get("question")) and len(options) >= 2:
            votes = {who: whole(vote) for who, vote in table(poll.get("votes")).items() if isinstance(who, str) and whole(vote)}
            yield "poll", {"id": key, "rev": revision("poll", key), "at": whole(poll.get("ts")) or 0, "seen": saved_at,
                           "rec": {**pick(poll, "question", "author", "ts", "closed"), "options": options, "votes": votes}}

    notes = [pick(note, "id", "text", "author", "ts", "exp")
             for note in map(table, entries(table(hub.get("bulletin")).get("messages"))) if text(note.get("text"))]
    if notes or revision("bulletin", "board"):
        yield "bulletin", {"id": "board", "rev": revision("bulletin", "board"), "rec": {"messages": notes}}

    for key, wishes in table(table(hub.get("wishBook")).get("lists")).items():
        wishes = table(wishes)
        if isinstance(key, str) and whole(wishes.get("at")):
            wished = {"w": [whole(item) for item in entries(wishes.get("w")) if whole(item)]}
            reserved = [whole(number) for number in entries(wishes.get("r")) if whole(number)]     # item, since when, ...
            yield "wish", {"id": character(key).lower(), "at": whole(wishes["at"]),
                           "rec": {**wished, "r": reserved} if reserved else wished}

    for alt, link in table(table(hub.get("altSync")).get("links")).items():
        if isinstance(alt, str) and isinstance(link, dict):
            yield "altlink", {"alt": alt, "main": text(link.get("main")) or None, "author": text(link.get("author")),
                              "t": whole(link.get("ts")) or 0, "removed": bool(link.get("removed")),
                              "legacy": bool(link.get("legacy"))}


def craft_and_bank_rows(hub):
    """Professions, craft orders, the guild bank."""
    def numbers(value):
        found = {whole(item) for item in table(value).values() if not isinstance(item, (dict, list))}
        return sorted(number for number in found if number and number > 0)

    for key, member in table(hub.get("professions")).items():
        if isinstance(key, str) and isinstance(member, dict):
            for profession, known in table(member.get("profs")).items():
                known = table(known)
                if whole(profession):
                    yield "prof", {"member": character(key).lower(), "name": character(key), "prof": whole(profession),
                                   "skill": whole(known.get("rank")), "max": whole(known.get("max")),
                                   "spec": whole(known.get("spec")), "recipes": numbers(known.get("recipes")),
                                   "extra": numbers(known.get("extra")), "src": text(member.get("src")) or "native",
                                   "seen": whole(member.get("ts")) or 0}
    for key, order in table(hub.get("craftOrders")).items():
        if isinstance(key, str) and isinstance(order, dict) and whole(order.get("item")) and text(order.get("who")):
            yield "craftorder", {"id": key, "at": whole(order.get("at")) or 0,
                                 "rec": pick(order, "who", "item", "n", "mode", "tip", "note", "to", "st", "cr", "ts", "at")}

    bank = table(hub.get("guildBank"))
    for number, tab in table(bank.get("tabs")).items():
        tab = table(tab)
        if whole(number) and whole(tab.get("ts")):
            slots = sorted([whole(slot), whole(item["id"]), whole(item.get("c")) or 1]
                           for slot, item in table(tab.get("slots")).items()
                           if isinstance(item, dict) and whole(item.get("id")) and whole(slot))
            yield "bank_tab", {"tab": whole(number), "name": text(tab.get("name")), "t": whole(tab["ts"]),
                               "by": text(tab.get("by")), "slots": slots}
    if whole(bank.get("moneyTs")) and whole(bank.get("moneyNow")) is not None:
        yield "bank_money", {"t": whole(bank["moneyTs"]), "copper": whole(bank["moneyNow"]), "by": text(bank.get("moneyBy"))}
    times_seen = {}
    for line in map(table, entries(bank.get("ledger"))):
        if whole(line.get("t")) is None or not text(line.get("ty")):
            continue
        row = {"k": whole(line.get("k")) or 0, "t": whole(line["t"]), "ty": text(line["ty"]), "n": text(line.get("n")),
               "item": whole(line.get("id")), "c": whole(line.get("c")), "g": whole(line.get("g")), "t2": whole(line.get("t2"))}
        number = short_hash("|".join("" if value is None else str(value) for value in row.values()), 16)
        times_seen[number] = times_seen.get(number, 0) + 1
        if times_seen[number] > 1:                      # the same deposit twice in one hour: two lines, two numbers
            number += f"#{times_seen[number]}"
        yield "bank_log", {"id": number, **row}
    for key, request in table(bank.get("requests")).items():
        if isinstance(key, str) and isinstance(request, dict) and whole(request.get("item")) and text(request.get("who")):
            yield "bankreq", {"id": key, "at": whole(request.get("at")) or 0,
                              "rec": pick(request, "who", "item", "n", "note", "st", "by", "ts", "at")}
    needs = {str(whole(item)): pick(need, "n", "note", "by", "ts") for item, need in table(bank.get("needs")).items()
             if whole(item) and isinstance(need, dict) and whole(need.get("n"))}
    revision = whole(table(table(table(hub.get("sync")).get("rev")).get("gbankneed")).get("needs")) or 0
    if needs or revision:
        yield "bankneeds", {"id": "needs", "rev": revision, "rec": {"needs": needs}}


def drop_rows(hub):
    """What the game showed: skill levels at trainers, and what bosses and monsters dropped."""
    seen = table(hub.get("packSeen"))
    for spell, skill in table(seen.get("trainer")).items():
        if whole(spell) and whole(skill):
            yield "trainer", {"spell": whole(spell), "skill": whole(skill), "seen": whole(seen.get("trainerAt")) or 0}
    for loot in map(table, entries(seen.get("drops"))):
        when, place, boss, monster = (whole(loot.get(name)) or 0 for name in "tiec")
        for item in map(entries, entries(loot.get("items"))):
            if when and place and item and whole(item[0]):
                yield "drop", {"id": f"{place}|{boss or monster}|{whole(item[0])}|{when // 300}", "t": when, "inst": place,
                               "iname": text(loot.get("n")), "kind": text(loot.get("k")), "enc": boss,
                               "ename": text(loot.get("b")), "npc": monster, "item": whole(item[0]),
                               "quality": whole(item[1]) if len(item) > 1 else None,
                               "name": text(item[2]) if len(item) > 2 else "", "exact": int(whole(loot.get("x")) == 1)}


# ======================================================================================================================
# PART 7   PRIVACY: SENDING TO DISCORD, OR FOR MEMBERS TO OUR WEBSITE
#
# New rows are packed into a small file. An officer's goes with the personal upload link into a Discord channel that only the
# bot reads, a member's with the personal key to our website, where the bot fetches it. The program remembers what it has sent as fingerprints (a fingerprint is a short number made from a row; the
# row cannot be read back from it). Nothing else of the guild data stays in this folder.
# ======================================================================================================================

LARGEST_FILE = 500 * 1024
ROWS_PER_FILE = 4000


def fingerprint(guild, kind, row):
    """Two rows with the same content have the same fingerprint. "seen" is only the time of looking, not content."""
    content = {name: value for name, value in row.items() if name != "seen"}
    ordered = json.dumps(json.loads(json.dumps([guild, kind, content])), sort_keys=True)
    return hashlib.sha256(ordered.encode("utf-8")).hexdigest()[:16]


def pack(rows, guild_name, collector):
    """One upload: the message and the compressed file that goes with it (shared/schema.md, section 4)."""
    guild = rows[0][0] if rows else None
    lines = [{"type": "guild", "guild": guild, "name": guild_name or None}] if rows else []
    lines += [{"type": kind, "guild": guild, "collector": collector, **row} for _, kind, row in rows]
    file = gzip.compress("".join(json.dumps(line, ensure_ascii=False) + "\n" for line in lines).encode("utf-8"), mtime=0)
    return f"gl1 {collector} {len(rows)} {hashlib.sha256(file).hexdigest()}", file


def upload(rows, names, settings, when_sent):
    """Send rows [(guild, kind, row), ...] in as many files as needed. `when_sent(rows)` is called for each file that
    has arrived, so that nothing is lost if the next one fails."""
    for guild in dict.fromkeys(guild for guild, _, _ in rows):
        waiting, size = [row for row in rows if row[0] == guild], ROWS_PER_FILE
        while waiting:
            part = waiting[:size]
            message, file = pack(part, names.get(guild), settings.your_name)
            if len(file) > LARGEST_FILE and size > 1:
                size //= 2
                continue
            if settings.is_member:
                post_to_website(settings, file)
            else:
                post_to_discord(settings.upload_link, message, file)
            when_sent(part)
            waiting = waiting[size:]


def post_to_discord(upload_link, message, file):
    border = "companion" + hashlib.sha256(file).hexdigest()[:30]
    description = json.dumps({"content": message, "allowed_mentions": {"parse": []}})
    body = (f'--{border}\r\nContent-Disposition: form-data; name="payload_json"\r\nContent-Type: application/json\r\n\r\n'
            f'{description}\r\n--{border}\r\nContent-Disposition: form-data; name="files[0]"; filename="upload.jsonl.gz"\r\n'
            f'Content-Type: application/gzip\r\n\r\n').encode("utf-8") + file + f"\r\n--{border}--\r\n".encode("utf-8")
    while True:
        answer = internet(upload_link + "?wait=true", body, {"Content-Type": f"multipart/form-data; boundary={border}"})
        if answer.status == 429:                        # "too fast": Discord says how long to wait
            time.sleep(min(60, max(1, decimal(answer.headers.get("retry-after")) or 1)))
        elif 200 <= answer.status < 300:
            if answer.headers.get("x-ratelimit-remaining") == "0":
                time.sleep(min(60, decimal(answer.headers.get("x-ratelimit-reset-after")) or 1))
            return
        elif answer.status in (401, 403, 404):
            raise Problem("Discord does not accept your upload link any more. Get your companion again in our Discord"
                          " channel companion-setup.")
        else:
            raise Problem(f"Discord answered with error {answer.status}")


def post_to_website(settings, file):
    answer = internet(settings.website_address + "/api/upload", file, {"Authorization": f"Bearer {settings.website_key}",
                                                                      "Content-Type": "application/gzip"}, settings.website_address)
    if answer.status in (401, 403):
        raise KeyRefused(WHY_REFUSED[answer.status, True])
    if answer.status == 429:
        raise Problem("website: too many uploads at once")
    if answer.status != 200:
        raise Problem(f"website: it answered an upload with error {answer.status}")


def count_kinds(rows):
    """"12 chat, 1 roster": for the window. Never the content."""
    counts = {}
    for _, kind, _ in rows:
        counts[kind] = counts.get(kind, 0) + 1
    return ", ".join(f"{number} {kind}" for kind, number in counts.items())


# ======================================================================================================================
# PART 8   FROM THE WEBSITE INTO THE GAME
#
# The website knows sign-ups, raid weeks and answers that the game does not have yet. With your personal key the program
# asks for them every five minutes and writes them into the addon file Inbox.lua. The game reads it at the next login or
# /reload.
#
# The game runs that file as a program, so nothing is copied into it as it came: only numbers, true/false and texts are
# written, and every unusual character of a text is written as a number.
# ======================================================================================================================

ASK_WEBSITE_EVERY = 5 * 60
WEBSITE_FILE = HERE / "website.toml"
INBOX_PARTS = ("signups", "plans", "answers", "wishes")
NOTHING_WAITING = {"v": 1, "signups": [], "plans": [], "answers": [], "wishes": []}


class KeyRefused(Problem):
    pass


WHY_REFUSED = {                                         # (the website's answer, is it a member's companion?)
    (401, False): "website: your key is not valid any more. Get a new one there (Officers > Companion).",
    (403, False): "website: your key only works while you are an officer.",
    (401, True): "website: your key is not valid any more. Get your companion again in our Discord channel companion-setup.",
    (403, True): "website: your key only works while you are in our guild and Discord and your character is linked, and while"
                 " the companion for members is switched on.",
}


def ask_website(address, key, is_member=False):
    """What waits on the website for the game."""
    if not is_website(address) or not re.fullmatch(r"[A-Za-z0-9_-]{20,100}", key):
        raise Problem("website: the address or the key in config.toml is damaged. Get a new key on the website"
                      " (Officers > Companion).")
    answer = internet(address + "/api/drop", headers={"Authorization": f"Bearer {key}"}, website=address)
    if answer.status in (401, 403):
        raise KeyRefused(WHY_REFUSED[answer.status, is_member])
    if answer.status != 200:
        raise Problem(f"website: it answered with error {answer.status}")
    return check_website_answer(answer.body)


def take_website_file(settings):
    """The website hands out a new key as the file "website.toml". Put into this folder, it moves into config.toml."""
    try:
        new = tomllib.loads(WEBSITE_FILE.read_text(encoding="utf-8-sig"))
        address, key = text(new.get("url")).rstrip("/"), text(new.get("key"))
    except ValueError:
        raise Problem("website: website.toml cannot be read. Get a new one there (Officers > Companion).") from None
    if settings.website_key and settings.website_key != key:
        try:
            ask_website(address, key)
        except KeyRefused:                              # an old file: the key in config.toml is the newer one
            WEBSITE_FILE.unlink()
            return
    save_config(website_address=address, website_key=key)
    settings.website_address, settings.website_key = address, key
    WEBSITE_FILE.unlink()
    say("website: your key is in config.toml now")


def check_website_answer(body):
    try:
        waiting = json.loads(body) if len(body) <= 2 * 1024 * 1024 else None
    except (ValueError, RecursionError):
        waiting = None
    if not isinstance(waiting, dict):
        raise Problem("website: its answer cannot be read")
    if waiting.get("v") != 1:
        raise Problem("website: its answer is newer than this companion. Start the companion again to update it.")
    if not isinstance(waiting.get("guild"), str) or any(not isinstance(waiting.get(part, []), list) for part in INBOX_PARTS) \
            or any(part not in waiting for part in ("signups", "plans", "answers")):
        raise Problem("website: its answer is incomplete")
    return {name: waiting[name] for name in ("v", "at", "guild", *INBOX_PARTS, "characters") if name in waiting}


def to_lua(value, depth=0):
    if depth > 10:
        raise Problem("website: its answer is nested too deeply")
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        if not math.isfinite(value) or abs(value) > 2**53:
            raise Problem("website: its answer holds an impossible number")
        return repr(int(value) if value == int(value) else value)
    if isinstance(value, str):
        harmless = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 _.,:;/()'+-"
        return '"' + "".join(chr(b) if b in harmless else f"\\{b:03d}" for b in value.encode("utf-8", "replace")) + '"'
    if isinstance(value, list):
        return "{" + ",".join(to_lua(item, depth + 1) for item in value if item is not None) + "}"
    if isinstance(value, dict):
        return "{" + ",".join(f"[{to_lua(str(key))}]={to_lua(item, depth + 1)}"
                              for key, item in value.items() if item is not None) + "}"
    raise Problem("website: its answer holds something unexpected")


def inbox_text(waiting):
    lines = ["-- Written by the guild companion with what waits on the guild website (shared/schema.md 10).",
             "-- Data only. Overwritten whenever something changes.", "AmazingHubInbox = {"]
    for name, value in waiting.items():
        if isinstance(value, list) and value:           # one entry per line, so that a person can read it
            lines += [f"  {name} = {{", *(f"    {to_lua(entry)}," for entry in value), "  },"]
        else:
            lines.append(f"  {name} = {to_lua(value)},")
    return "\n".join([*lines, "}", ""])


def find_inbox(saved_file):
    """<game version>/Interface/AddOns/AmazingHub/Inbox.lua, or None without the addon."""
    for folder in saved_file.parents:
        if folder.name.upper() == "WTF":
            addon = folder.parent / "Interface" / "AddOns" / "AmazingHub"
            return addon / "Inbox.lua" if (addon / "AmazingHub.toc").is_file() else None
    return None


def write_inbox(path, waiting):
    """True if the file was written, False if there was nothing new."""
    def without_time(lua):
        return re.sub(r"(?m)^  at = \d+,\n", "", lua)

    new = inbox_text(waiting)
    try:
        if without_time(path.read_text(encoding="utf-8")) == without_time(new):
            return False
    except (OSError, ValueError):
        pass
    if not hide_from_git(path):
        raise Problem("website: the addon folder belongs to git, and git did not answer. Nothing was written.")
    try:
        write_file(path.resolve(), new)
    except OSError as error:
        raise Problem(f"website: could not write Inbox.lua ({type(error).__name__})") from None
    return True


def hide_from_git(path):
    """Only for a developer whose AddOns folder leads into the source code: real names must never be published there."""
    path = path.resolve()
    project = next((folder for folder in path.parents if (folder / ".git").exists()), None)
    if project is None:
        return True
    try:
        return subprocess.run(["git", "-C", str(project), "update-index", "--skip-worktree",
                               path.relative_to(project).as_posix()], capture_output=True, timeout=20).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def bring_website_into_game(settings, saved_files, my_characters=None):
    """The text for the window. `my_characters`: a set that gets the names of your characters, as the website knows them."""
    inboxes = {inbox.resolve(): inbox for inbox in map(find_inbox, saved_files) if inbox}
    if not inboxes:
        raise Problem("website: the addon Amazing Hub was not found in your game")
    try:
        waiting = ask_website(settings.website_address, settings.website_key, settings.is_member)
    except KeyRefused:
        for inbox in inboxes.values():                  # a key that was taken back leaves nothing behind
            write_inbox(inbox, NOTHING_WAITING)
        raise
    names = [name.lower() for name in entries(waiting.pop("characters", None)) if isinstance(name, str)]
    if my_characters is not None:
        my_characters.clear()
        my_characters.update(names)
    if not any([write_inbox(inbox, waiting) for inbox in inboxes.values()]):
        return "website: connected, nothing new"
    signups, plans, answers, wishes = (len(waiting.get(part, [])) for part in INBOX_PARTS)
    return (f"website: {signups} sign-up(s), {plans} raid week(s), {answers} answer(s) and {wishes} wishlist(s) are in the"
            " game after your next /reload")


# ======================================================================================================================
# PART 9   UPDATES AND START WITH WINDOWS
# ======================================================================================================================

PROGRAM_FILES = ("companion.py", "start-companion.cmd", "README.md")        # an update replaces these and nothing else


def newest_version():
    """(version, checksum of its zip) as published on GitHub."""
    answer = internet(GITHUB + "companion-update.txt")
    found = re.fullmatch(rb"(\d+(?:\.\d+)+) ([0-9a-f]{64})\s*", answer.body)
    if answer.status != 200 or not found:
        raise Problem("the newest version could not be looked up")
    return found[1].decode(), found[2].decode()


def is_newer(version, than=__version__):
    return [int(n) for n in version.split(".")] > [int(n) for n in than.split(".")]


def install_update(folder=HERE):
    """Replace the program with the newest version. Its number, or None if there is none. Never touches config.toml."""
    if any((place / ".git").exists() for place in (folder, folder.parent)):
        return None                                     # a developer's folder: git updates it
    version, checksum = newest_version()
    if not is_newer(version):
        return None
    package = internet(GITHUB + "companion.zip").body
    if hashlib.sha256(package).hexdigest() != checksum:
        raise Problem("the downloaded update is damaged")
    with zipfile.ZipFile(io.BytesIO(package)) as files:
        contents = {name: files.read(name) for name in PROGRAM_FILES}
    for name, content in contents.items():
        if not (folder / name).is_file() or (folder / name).read_bytes() != content:
            write_file(folder / name, content)
    return version


def windows_shortcut():
    return Path(os.environ["APPDATA"], "Microsoft/Windows/Start Menu/Programs/Startup/GuildLedger companion.lnk")


def set_start_with_windows(wanted):
    """Make or remove the shortcut in the Windows start folder. "ask" asks once and remembers the answer."""
    if os.name != "nt":
        return
    if wanted == "ask":
        if not sys.stdin or not sys.stdin.isatty():
            return
        wanted = input("Start the companion together with Windows? (y/n) ").strip().lower() in ("y", "yes", "j", "ja")
        save_config(start_with_windows=wanted)
    shortcut = windows_shortcut()
    if not wanted:
        shortcut.unlink(missing_ok=True)
    elif not shortcut.exists():
        make = ("$s = (New-Object -ComObject WScript.Shell).CreateShortcut($env:SHORTCUT); $s.TargetPath = $env:STARTER;"
                " $s.WorkingDirectory = Split-Path $env:STARTER; $s.WindowStyle = 7; $s.Save()")        # 7 = minimised
        subprocess.run(["powershell", "-NoProfile", "-Command", make], check=False,
                       env={**os.environ, "SHORTCUT": str(shortcut), "STARTER": str(HERE / "start-companion.cmd")})


# ----------------------------------------------------------------------------------------------------------------------
# Coming from version 0.15 or older, which had many files. This can be deleted once every officer has the new version.
# ----------------------------------------------------------------------------------------------------------------------

OLD_FILES = ("autostart-on.cmd", "autostart-off.cmd", "COLLECTOR.md", "config.example.toml", ".autostart-asked", "state.json",
             "watch.lock")


def move_old_version():
    """Take over the settings, remove the old program files. The old copy of the chat stays: it is the officer's."""
    try:
        raw = tomllib.loads(CONFIG.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError):
        raw = {}
    if "your_name" not in raw and ("upload" in raw or "collector" in raw or "general" in raw):
        write_file(DATA / "config-before.toml", CONFIG.read_bytes())
        wow_folder = str(Path(raw["sv_path"]).parent) if raw.get("sv_path") else raw.get("wow_dir") or remembered_folder()
        write_file(CONFIG, change_config(
            EMPTY_CONFIG, your_name=str(raw.get("collector", "")), upload_link=raw.get("upload", {}).get("ingest_webhook", ""),
            send_hub_data=bool(raw.get("loot", {}).get("enabled", True)),
            update_automatically=bool(raw.get("update", {}).get("auto", True)), wow_folder=wow_folder,
            start_with_windows=old_start_with_windows()))
        say("your settings were moved to the new config.toml")
    if (HERE / ".git").exists() or (HERE.parent / ".git").exists():
        return                                          # a developer's folder: git removes the old files
    for name in OLD_FILES:
        (HERE / name).unlink(missing_ok=True)
    old_code = HERE / "guildledger"
    if (old_code / "__init__.py").is_file():
        for file in [*old_code.glob("*.py"), *old_code.glob("__pycache__/*.pyc")]:
            file.unlink()
        for folder in (old_code / "__pycache__", old_code):
            if folder.is_dir() and not any(folder.iterdir()):
                folder.rmdir()
        if (HERE / "spool.db").exists():
            say("the companion no longer keeps a copy of the chat: you can delete spool.db and the folder logs")


def remembered_folder():
    """The WoW folder that the old version had asked for."""
    try:
        return text(json.loads((HERE / "state.json").read_text(encoding="utf-8")).get("wow_dir"))
    except (OSError, ValueError, AttributeError):
        return ""


def old_start_with_windows():
    if os.name == "nt" and windows_shortcut().exists():
        return True
    return False if (HERE / ".autostart-asked").exists() else "ask"


# ======================================================================================================================
# PART 10   THE MAIN LOOP
# ======================================================================================================================

LOOK_EVERY = 2                                          # seconds between two looks at the files
SEARCH_EVERY = 60                                       # seconds between two searches for new files
TRY_AGAIN_AFTER = 60                                    # seconds after a problem with the internet
LOOK_FOR_UPDATE_EVERY = 6 * 60 * 60


class Companion:
    def __init__(self, settings):
        self.settings = settings
        self.files = []                                 # every GuildLedger.lua
        self.read_version = {}                          # file -> which version of it was read
        self.names = {}                                 # guild number -> guild name
        self.waiting = {}                               # file -> rows that were not sent yet
        self.my_characters = set()                      # a member's companion: whose sign-ups and professions may go
        self.due = {"search": 0, "send": 0, "website": 0, "website file": 0, "update": time.monotonic() + LOOK_FOR_UPDATE_EVERY}
        self.last_said = {}
        try:
            self.memory = json.loads(MEMORY.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            self.memory = {}
        if self.memory.get("is_member", False) != settings.is_member:
            self.memory = {"is_member": settings.is_member}     # what went to the one place is not at the other
        self.memory.setdefault("sent", {})              # file -> fingerprints of the rows that were sent

    def is_due(self, what, again_in):
        if time.monotonic() < self.due[what]:
            return False
        self.due[what] = time.monotonic() + again_in
        return True

    def say_once(self, topic, message):
        """The same message about the same topic only once in a row."""
        if self.last_said.get(topic) != message:
            self.last_said[topic] = message
            say(message)

    def look(self):
        """One round. Called every two seconds."""
        if self.is_due("search", SEARCH_EVERY):
            self.search()
        for file in self.files:
            self.read_if_changed(file, self.read_guildledger)
            if self.settings.send_hub_data and self.names:      # the guild's name is in the first file
                self.read_if_changed(file.with_name("AmazingHub.lua"), self.read_amazing_hub)
        if self.is_due("send", TRY_AGAIN_AFTER):
            self.attempt("upload", self.send)
        if WEBSITE_FILE.exists() and self.is_due("website file", 30):
            self.attempt("website", lambda: take_website_file(self.settings))
            self.due["website"] = 0
        if self.settings.website_key and self.files and self.is_due("website", ASK_WEBSITE_EVERY):
            self.attempt("website", self.ask_website)
        if self.settings.update_automatically and self.is_due("update", LOOK_FOR_UPDATE_EVERY):
            self.attempt("update", self.tell_about_update)

    def ask_website(self):
        before = set(self.my_characters)
        self.say_once("website", bring_website_into_game(self.settings, self.files, self.my_characters))
        if self.settings.is_member and self.my_characters != before:
            self.read_version.clear()                   # read the files again: now it is known which rows are about you

    def attempt(self, topic, action):
        try:
            action()
        except (Problem, OSError) as problem:
            self.say_once(topic, f"{problem} (I will try again)")

    def search(self):
        found = find_saved_files(self.settings.wow_folder)
        for file in found:
            if file not in self.files:
                say(f"reading {file}")
        self.files = found
        if not found:
            self.say_once("search", "I cannot find the addon's file yet. Log in to WoW with the addon GuildLedger and type"
                                    " /reload. If that does not help, write your WoW folder into config.toml (wow_folder).")

    def read_if_changed(self, file, read):
        try:
            state = file.stat()
            version = (state.st_mtime_ns, state.st_size)
            if version == self.read_version.get(file) or time.time() - state.st_mtime < 1:
                return                                  # nothing new, or the game is still writing
            content = file.read_bytes()
        except OSError:
            return                                      # not there, or the game has it open: look again in a moment
        self.read_version[file] = version
        try:
            rows = read(read_lua(content), int(state.st_mtime))
        except Exception as error:                      # whatever is wrong with this file, the next /reload writes a new one
            self.say_once(file, f"{file.name} cannot be read: {error}")
            return
        if self.settings.is_member:
            rows = what_a_member_sends(rows, self.my_characters)
        sent = set(self.memory["sent"].get(str(file), ()))
        now = {fingerprint(*row): row for row in rows}
        self.memory["sent"][str(file)] = [mark for mark in now if mark in sent]         # forget what is gone from the file
        self.waiting[file] = {mark: row for mark, row in now.items() if mark not in sent}
        self.due["send"] = 0

    def read_guildledger(self, saved, saved_at):
        rows = rows_from_guildledger(saved)
        self.names |= guild_names(saved)
        return rows

    def read_amazing_hub(self, saved, saved_at):
        return rows_from_amazing_hub(saved, self.names, saved_at)

    def send(self):
        if not self.settings.is_member:
            self.test_upload_link()
        for file, waiting in self.waiting.items():
            if not waiting:
                continue
            marks = {id(row): mark for mark, row in waiting.items()}

            def remember(rows):
                for row in rows:
                    self.memory["sent"][str(file)].append(marks[id(row)])
                    del waiting[marks[id(row)]]
                self.save_memory()
                say(f"sent to our {'website' if self.settings.is_member else 'Discord'}: {count_kinds(rows)}")

            upload(list(waiting.values()), self.names, self.settings, remember)
        self.last_said.pop("upload", None)

    def test_upload_link(self):
        """Once for every new upload link: an empty upload. The bot then tells the admin that you are connected."""
        link = hashlib.sha256(self.settings.upload_link.encode()).hexdigest()[:16]
        if self.memory.get("tested_link") != link:
            post_to_discord(self.settings.upload_link, *pack([], None, self.settings.your_name))
            self.memory["tested_link"] = link
            self.save_memory()
            say("your upload link works")

    def save_memory(self):
        write_file(MEMORY, json.dumps(self.memory))

    def tell_about_update(self):
        version, _ = newest_version()
        if is_newer(version):
            self.say_once("update", f"version {version} is there: close this window and start the companion again")


def only_one_companion():
    """A lock that Windows gives back by itself when the program ends. None if another companion has it."""
    DATA.mkdir(exist_ok=True)
    lock = open(DATA / "running.lock", "a+")
    try:
        if os.name == "nt":
            import msvcrt
            lock.seek(0)
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        lock.close()
        return None
    return lock


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    print(f"Guild companion {__version__}. Keep this window open while you play; you can minimise it.")
    lock = only_one_companion()
    if lock is None:
        say("the companion is already running in another window")
        return 1
    try:
        move_old_version()
        settings = load_settings()
    except (Problem, OSError) as problem:
        say(f"{problem}")
        return 1
    if settings.update_automatically and "--just-updated" not in sys.argv:
        try:
            version = install_update()
        except (Problem, OSError, KeyError, zipfile.BadZipFile) as problem:
            say(f"no update this time: {problem}")
        else:
            if version:
                say(f"updated to version {version}, starting it")
                lock.close()
                return subprocess.call([sys.executable, str(HERE / "companion.py"), "--just-updated"])
    tell_what_is_sent(settings)
    set_start_with_windows(settings.start_with_windows)
    companion = Companion(settings)
    while True:
        companion.look()
        time.sleep(LOOK_EVERY)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:                           # Ctrl+C in the window
        pass
