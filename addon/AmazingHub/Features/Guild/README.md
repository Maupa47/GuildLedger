# Guild

The Guild tab: the guild chat feed, the bulletin board, polls, birthdays, milestones and anniversaries, call to arms,
and alerts when your name or a watch-word is said. The journal opens here as a sub-tab (its files are in Journal); the
calendar is a tab of its own since 2026-12-26 (Raids).

**Files, in load order**: the original hub's `GuildChat.lua`, `Bulletin.lua`, `CallToArms.lua`, `Polls.lua`,
`Birthdays.lua`, `Milestones.lua`, `Mentions.lua`, `CommunityPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `bulletin`, `polls`, `cta`, `birthdays`, `birthdaySaid`,
`milestones`, `mentions`, `guildChatLog`, `guildChatAllyLog` (kept from the removed alliance, never deleted).

**Messages**: hub sync domains `bulletin`, `poll`, `cta`.

**Rules in force** (moved from `docs/dev/archive/HUB_AUDIT.md` section 4 in cleanup C5): GuildLedger is the one addon
that reads the guild chat history in the background (two readers of the same club history double the requests).
`GuildChat.lua` keeps no log since C3; the feed reads the server's history only to show it (`GuildChat:Entries`); the
officers' chat alerts, whose login catch-up reads it too, exist only with the developer addon (Leadership).

**Checks**: `SMOKE_TEST.md` step 6. `GuildChat.lua` keeps no log since C3, but the feed still calls it. Tests:
`addon/tests/test_hub_guild.py`.
