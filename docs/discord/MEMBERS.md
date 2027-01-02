# In the guild's Discord: what members do

> Admin: section 1 describes the new sign-up. Post it only after `/setup signup state:on`.

For every member. The admin guide is [SERVER.md](SERVER.md). The sections below can be pasted into Discord.

## 1. Get in

Press **Verify** in the welcome channel. The bot asks you a few things in a message only you can see:

1. **A quick check** that you are a person: press the button it names.
2. **Who are you?** Press **I play in the guild**, or **I am a guest** (guests get the voice channels, and are done).
3. **Your main character:** type its name, press it in the list, choose its class. Not on the list? You may have joined
   only today: press **Not on the list** and an officer looks at it.
4. **Your other characters**, if you like.
5. **Languages and interests**, if you like. Then **Finish**.

You are in: the voice channels and the Discord guild chat are open, and your nickname becomes your main. Stopped half-way,
or something to change? Press **Verify** again: it goes on where you were, and later shows your characters.

## 2. Link your character in game

This opens **the rest of the server** (in-game guild chat, forums, guild bank, your rank) and shows that the character
really is yours.

1. Press **Get my link code** in the bot's message (or **Verify**, then the same button), or type `/link`.
2. In WoW, on your character:
   - **with the guild's addon pack** (Amazing Forever Guild Pack): type `/gl link CODE` (or paste it in the hub's
     Ledger tab). The code works 30 minutes. The game answers with a **matching key**, like `ABCD-EFGH`.
   - **without the addon:** write `!link CODE` in **guild chat**. The code works 10 minutes. The Discord log shows it
     as `!link ••••`.
3. Press **Enter matching key** under your code in Discord (or send the key to the bot as a private message): you are
   linked at once. This does not work for officers' characters, and not if the game showed no key (nobody online had
   this week's guild key). Then just wait: an officer's collector passes your code on (after their next `/reload` or
   logout), and the bot asks you in a private message: press **Confirm**. If it names a character you do not play, press **Not me**.
4. Your other characters on the same WoW account are offered by themselves the next time you log in on them
   (with the addon pack).

Afterwards your guild rank gives your role. Choose your main with **Verify** → **Change main**, or `/main character:`.

## 3. Pick roles

In the roles channel, open a menu (interests, languages) and tick what fits. Pick again at any time; an empty
choice removes that menu's roles.

## 4. Find a character or a member

- `/whois character:` who plays a character (names are suggested while you type)
- right-click a member → **Apps** → **Characters**: all their characters
- `/chars` your own characters; `/seen`, `/joined`, `/activity` for activity
- the character forum: one post per member, titled with their main
- `/craft recipe:` who can craft something and what it takes (start typing, recipes and items are suggested);
  the profession forum lists every crafter and recipe
- `/item query:` what an item is, where the guild saw it drop, who crafts it
- `/bank item:` how many of an item the guild bank holds, and in which tab (names are suggested); the bank
  channel shows everything in it

## 5. Loot points

- `/dkp` the points standings; `/dkp character:` one character's points (your characters share theirs)
- `/loot` the items handed out last, with the boss when known; `/loot character:` one character's items

Only you see the answer. It is as current as the last upload from the game (each answer of `/dkp` says from when).
The loot rules themselves are in the game: `/amazing`, tab **Loot**, **Rules**.

## 6. Your raids (once the officers have switched it on)

When the raid week is published, the bot sends you one private message with your raids. Press **I'll be there** or **Can't
make it**; you can change it until the raid starts. Each raid has its own channel under RAIDS that only its raiders and the
officers see, and a voice room that opens an hour before. A raid with a second
night keeps the same channel and room for both. Two days after the raid the channel is deleted with everything in
it. **Stop these messages** turns the private messages off for you. You need a linked character (section 2).

Raid leads and officers: `/raidping message:` in a raid's channel pings everybody in that raid with your message, and
the bot sends it to each of them in private too. A note
in each raid channel lists the commands that help there.

## Pinned post

> **Welcome!** Press **Verify** in #welcome and tell the bot which character you play (or that you are a guest). Voice
> and the Discord guild chat open at once. For everything else, link your character in game: press **Get my link code**,
> then in WoW type `/gl link CODE` (with the Amazing Forever Guild Pack) or write `!link CODE` in guild chat, and enter the
> matching key the game shows (or confirm in the bot's message). Roles: #pick-roles. Find someone: `/whois`, or right-click →
> Apps → Characters. Who can craft something: `/craft`. What the guild bank holds: `/bank`.

## Post for members who are here already

> **New: tell the bot which characters you play.** Press **Verify** in #welcome once more: it takes a minute and nobody
> loses anything. You pick your main and your alts, your languages and interests; your nickname becomes your main. If you
> have not linked your character in game yet, press **Get my link code** there: that gives you your rank here.
