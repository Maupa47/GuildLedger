# Sign-up, second version — build instructions for Claude Code

Revision 1, 2026-12-01. Checked against this repository at commit `535a4f9` (pack, companion and bot 0.8.0).
Extends `CLAUDE.md`; the rules of `docs/dev/archive/PLAN_COMMUNITY.md` section 5 stay (no invented API, settings
live in Discord, minimal permissions, `allowed_mentions = none`, no new dependency, pure logic apart from Discord
calls, stop after each phase). Save this file as `docs/dev/signup-instructions.md`.

Only the bot changes (`bot/guildledger_bot/community/`, `client.py`). No addon or companion change, no schema
change in `shared/schema.md`.

---

## 1. Why

The admin tested sign-up 0.7.0 (round "Community round 0.7.0", C0 to C18). The bot check works, but afterwards
a member has the role already and must find and finish the in-game link alone; many will not. Wanted instead:
the member names their character **inside** the sign-up, gets in at once with limited access, and the in-game
link later lifts the limit.

## 2. Decisions (admin, 2026-12-01) — write them into `docs/dev/DECISIONS.md`

| # | Decision |
|---|---|
| 1 | No role per character. A Discord server holds at most 250 roles and the guild has about 600 characters. A character is tied to one Discord user in the bot's database instead; the nickname shows the main. |
| 2 | Class roles: yes. One role per class, given for the main's class, coloured like the class. |
| 3 | A member who named a character but has not linked in game is limited to the voice channels and the Discord guild chat channel (not the channels that show in-game guild chat). After the in-game link (Verified) access is normal. |
| 4 | Existing members: open. The admin talks to the guild master about a reset. Until then nobody who is in today loses anything (section 6 rule 7). |
| 5 | At the character step there is a second choice, **I am a guest**. A guest skips character, languages and interests and gets a Guest role that opens the voice channels only. |
| 6 | Language and interest roles stay as built. The bot creates and deletes the title roles itself; they carry no permission and sit at the bottom of the role list. |

Defaults chosen by the author of this file (tell the admin; change if they say so):

- A member whose characters have all left the guild for longer than the grace period (`[link] grace_days`)
  becomes a Guest instead of losing everything.
- Characters of guild rank index 0 and 1 cannot be named in the sign-up; they need the in-game link
  (`/setup signup protected_rank_index:`).
- A character that is not on the bot's member list yet goes to the officers for one click; the person is a
  Guest meanwhile.

## 3. What the member sees

One private (ephemeral) conversation that starts at the **Verify** button and edits itself in place. Buttons,
one small form and menus only: **no slash command and no autocomplete is needed by a member**.

1. **Bot check**, as today (`onboarding.py`). It gives no role any more.
2. **"Who are you?"** → **I play in the guild** / **I am a guest**.
   - Guest: Guest role, a short text (voice channels are open; press Verify again when you join the guild),
     done.
3. **Main character.** A form with one field: the character's name. The bot answers with up to five closest
   current guild members as buttons, labelled "Name (level N)", **never with the class**, plus **Search again**
   and **Not on the list**. More than five matches: "type the surname too".
   - A character somebody else named: "already taken; if it is yours, the in-game link takes it back, or ask
     an officer".
   - A protected rank: "this character needs the in-game link" with the link code button; the person may pick
     another character or go on as a guest.
4. **Class question.** A menu of every class that occurs in the member list, always in the same order. Right:
   the character is theirs (a *claim*). Wrong: one more try; wrong twice: that character is closed for this
   person for 24 hours and the officers get a line.
5. **Alts** (optional): **Add another character** repeats 3 and 4; **Continue** goes on. At most 10.
6. **Languages and interests:** the two existing menus (`rolemenus_ui.py`) in the same conversation, both
   optional, then **Finish**.
7. **Finish:** Member role, class role of the main, nickname = main (when `/setup nickname` is on), Guest
   role removed if present. The last text says what is open now and what the in-game link adds. The welcome
   goes out as a private message with the link steps and **Get my link code** (shown in place when private
   messages are closed, as today).
8. **In-game link** (unchanged chain): Verified role and rank roles; alts on the same WoW account follow.

Pressing **Verify** again always continues where the person stopped. A finished member sees a summary: their
characters (verified or not), **Add a character**, **Change main**, **Change roles**, **Get my link code**.
A guest sees **I play in the guild now**.

"Not on the list": the form's name and a class from the menu are saved as *pending*, the person gets the Guest
role, and the officers' channel gets a message with **Approve** / **Decline** (Manage Roles). A pending entry
is approved by itself when a later member list contains that name with that class.

## 4. Roles and what each opens

The bot only gives and takes roles. **Channel permissions are set by the admin** (checklist for
`docs/discord/SERVER.md`):

| Role | Who | Opens (admin sets this in Discord) |
|---|---|---|
| Guest | chose guest, pending, or all characters left | voice channels |
| Member | named a character (today's gate role, setting `gate.role`) | voice channels, Discord guild chat |
| Verified | linked in game (today's `link.verified_role`); keeps Member | everything else, including the in-game guild chat channels, the forums, the bank |
| rank roles | from a linked character's rank only | as today |
| class role | the main's class | nothing: a title with a colour |
| language, interest roles | picked in the menus | nothing: titles |

Title roles (class, language, interest): created by the bot the first time they are needed, with
`Permissions.none()`, not mentionable, and **without a position**, so Discord puts them at the bottom of the
list, under every role that carries permissions. Never move them. A title role the bot made and nobody has
held for 7 days is deleted by the bot (daily check); it is made again on the next pick. Roles an admin made by
hand are never deleted.

Class colours (check against `RAID_CLASS_COLORS` in `/vendor-ref` before use; a class not in the table gets no
colour): Druid `FF7C0A`, Hunter `AAD372`, Mage `3FC7EB`, Paladin `F48CBA`, Priest `FFFFFF`, Rogue `FFF468`,
Shaman `0070DD`, Warlock `8788EE`, Warrior `C69B6D`. Role name = the class name with a capital first letter.
Note for `SERVER.md`: a class colour only shows on a name when no role above it has a colour.

## 5. Findings from the test round (fix first: Phase F0)

Read the bot's log for the time of the tests before changing anything
(`journalctl -u guildledger-bot | grep -E "link request|link code"`), and write what it shows into `STATUS.md`.

1. **C10 "The application did not respond", C12 `/setup rolemenu post` does nothing, name suggestions stuck
   at the first 25 names.** Most likely cause: `client.py` runs all database work and the posting rounds
   (`post_once`, `post_loot_once`, `Ops.send`: HTTP with rate-limit waits) on one thread
   (`ThreadPoolExecutor(max_workers=1)`). While a round posts, a command waits, and Discord gives up after
   3 seconds; `linkapprove`, `main`, `rolemenu post` and most others answer only after their database call.
   Fix:
   - every command, button and menu that touches the database first calls
     `interaction.response.defer(ephemeral=True)` (a button that opens a form must send the form first and do
     its database work in the form's submit);
   - interactive work gets its own worker thread with its own database connection (the archive is in WAL mode;
     set a busy timeout), so a posting round cannot hold it up; check that no write transaction stays open
     across an HTTP call in `post.py` and `loot.py`;
   - name suggestions come from a list kept in memory, refreshed after each processed upload.
   Test: with a posting round stuck in a slow fake webhook, a command still answers within a second.
2. **C5, C8: the code arrived, no confirmation came.** `Links._process_row` refuses silently; the reason only
   reaches the log ("character is linked to another Discord user", "already linked", "code expired", "user has
   3 open confirmations", "sender is not a current guild member"). And when the confirmation's private message
   cannot be delivered (the tester's second account had them off for C6), nothing else is tried. Fix: every
   request whose code belongs to a Discord user produces an outcome for that user in plain words: by private
   message, and kept in a table `link_notices` so the Verify summary and `/link` show it when the message could
   not be delivered. Open confirmations appear in the Verify summary as well.
3. **C11 `/main` "blocked for members".** The code does not restrict `/main`; the block is in Discord (the
   member's role lacks *Use Application Commands* in that channel, or the command is limited under Server
   Settings → Integrations). Put both into `SERVER.md`. The new summary has **Change main** as a button, so a
   member needs no command. Its suggestions only ever listed the asker's own linked characters; say so in the
   command's description.
4. C9 and C13 to C18 were not run. They go into the new round.

## 6. Rules for the new parts

1. **A claim is not proof.** A character's class is public. Rank roles, Verified, and everything officers rely
   on (`/whois` "played by", loot, activity per person) use proven links only, or mark a claim as "not verified".
2. **One person per character.** Table `claims` has the primary key `(guild, guid)`. A proven link wins: when
   user A links a character in game that user B claimed, B's claim is removed, B is told, the officers get a
   line. A claim never displaces a link.
3. **The class is never shown before the answer**: not in the result buttons, not in an error text.
4. **Limits:** two wrong class answers close that character for that user for 24 hours; three closed
   characters in a day close the sign-up for that user for a day and tell the officers.
5. **Protected ranks** (default rank index 0 and 1) cannot be claimed.
6. **Server Members Intent** is switched on (`intents.members = True`; Developer Portal → Bot). It is needed to
   notice who leaves the server and which roles are unused. Write the switch into `SERVER.md` section 1 and fail
   at start with a clear log line when it is off. A person who left the server: their claims and links are
   released after 7 days (they may come back), with one officers' line.
7. **Nobody is touched who has no record.** Role sync adds and removes Guest, Member, Verified and class roles
   only for users who have a claim, a link, a pending entry or a guest choice in the database. A member who got
   the Member role before this version and never signed up keeps it (decision 4).
8. No private message to many people at once. Existing members learn about the new steps from a post the admin
   writes (text in `MEMBERS.md`).

## 7. Phases

### Phase F0 — Fixes from the test round

Section 5 items 1 to 3. Acceptance: the tests named there; the admin repeats C5, C8, C10, C11, C12 after the
deployment. **Stop.**

### Phase F1 — Logic (no Discord)

New `community/signup.py`, pure database logic in the style of `link.py`:

- tables `claims(guild, guid, name, discord_user_id, claimed_at)`, `signup_state(user_id, step, data, updated_at)`,
  `claim_locks(user_id, guild, guid, until)`, `claim_pending(id, user_id, name, class, created_at, status)`,
  `guests(user_id, since)`;
- `search(text)` → up to five current members (name, level, guid, taken, protected), without the class: names
  that start with the text first, then names that contain it, case and accents ignored; a sixth match → "be
  more exact";
- `classes()` → the classes in the member list, sorted;
- `answer_class(user, guid, class)` → claimed / wrong (tries left) / closed;
- `add_pending`, `approve_pending`, `decline_pending`, `resolve_pending()` (called after each processed upload);
- `characters(user)` → links and claims together, each marked verified or not; `main_of` in `link.py` learns
  about claims: the chosen main if it is linked or claimed by the user, else the highest-level linked
  character, else the first claim;
- `on_linked(user, guild, guid)` → removes another user's claim on that character and returns whom to tell;
- `release(user)` for people who left the server.

Tests (`bot/tests/test_signup.py`): search order and the limit of five, no class in any result, taken and
protected characters, right and wrong class, the 24-hour close, the daily close, alt limit, pending approved by
an officer and by a later member list, a link displacing a claim, a claim never displacing a link, main with
claims only, release.

### Phase F2 — The conversation in Discord

New `community/signup_ui.py`; `onboarding_ui.py` keeps the bot check and hands over to it instead of giving
the role. Every button and menu is a `DynamicItem` with a fixed `custom_id` (the state is in the database, as
with the bot check), so everything works after a restart. One message, edited in place; forms through
`send_modal`. `rolemenus_ui.apply_selection` is reused for step 6.

Settings (`setup.py`): `/setup gate` keeps `channel:` and `role:` (now "the role a member gets after naming a
character") and the minimum account age; new `/setup signup guest_role: officer_channel:
protected_rank_index: class_roles:on|off`; `/setup show` lists them. The officers' channel is a normal channel
the bot can write to (the `#gl-ops` webhook cannot carry buttons).

Tests (`test_community_ui.py` style, Discord faked): each step's text and buttons, resume after a restart at
every step, guest path, pending path, the summary for a finished member, no database call before a form is
sent.

### Phase F3 — Roles

`roles.sync_roles` becomes the one place that decides a user's roles from the database:

| The user has… | Roles |
|---|---|
| a linked character in the guild | Member, Verified, rank role, class role of the main |
| only claimed characters in the guild | Member, class role of the main |
| a guest choice or a pending entry | Guest |
| characters, all out of the guild longer than the grace period | Guest (and one private message saying why) |
| no record | untouched (rule 7) |

Nickname as today, also for claims. The hourly sync covers every user with a record, not only linked ones.
`commands.after_link` calls `signup.on_linked`; the role menus are not offered again to someone who saw them in
the sign-up. Title roles: creation, the daily unused check and deletion (section 4); `on_member_remove` → note
the time; the 7-day release (rule 6).

Tests: the table above row by row, rule 7, Guest removed when Member arrives, class role follows a changed
main, a title role deleted after 7 unused days and never when made by hand, release after leaving.

### Phase F4 — Where characters are shown

`commands.characters_text`, the Characters right-click, `/chars`, `/whois` and the character forum
(`directory.py`) list claimed characters too, marked "not verified"; "Not linked yet" blocks hold only
characters nobody claimed or linked. `/linkstatus` counts verified, claimed and neither. Tests in
`test_directory.py` and `test_link_more.py`.

### Phase F5 — Guides, checks, release

- `docs/discord/SERVER.md`: the Members intent, the three access roles and which channels each opens
  (section 4), role order and the note on class colours, `/setup signup`, *Use Application Commands*.
- `docs/discord/MEMBERS.md`: the new steps, the guest choice, what the in-game link adds, and a short post for
  existing members.
- `docs/dev/INGAME_TESTS.md`: a round "Sign-up round 2" with one row per step of section 3, the guest path,
  the pending path, a wrong class twice, a taken character, a protected rank, a link displacing a claim, a
  member leaving the guild, plus C9 and C13 to C18 from the old round.
- `STATUS.md`, `DECISIONS.md`, changelog. Deploy the bot; the admin sets the channel permissions and runs the
  round with a second account. **Stop.**

## 8. Known limits (tell the admin)

- The class question stops mistakes and casual grabbing, not someone who looks the class up. That is why a
  claim opens only voice and the Discord guild chat.
- The member list is as fresh as the last collector upload, so a brand-new guild member can land on "Not on
  the list" for a while.
- The in-game link still waits for a collector's next `/reload` or logout.
- A reset of existing members (decision 4) is not built. If it is decided: one switch that makes role sync
  treat a Member without a record as a Guest after a date, announced beforehand.
