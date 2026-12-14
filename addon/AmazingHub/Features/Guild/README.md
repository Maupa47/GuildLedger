# Guild

The Guild tab: the guild chat feed, the bulletin board, polls, birthdays, milestones and anniversaries, call to arms,
and alerts when your name or a watch-word is said. The calendar and the journal open here as sub-tabs (their files are
in Raids and Journal).

**Files, in load order**: the original hub's `GuildChat.lua`, `Bulletin.lua`, `CallToArms.lua`, `Polls.lua`,
`Birthdays.lua`, `Milestones.lua`, `Mentions.lua`, `CommunityPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `bulletin`, `polls`, `cta`, `birthdays`, `birthdaySaid`,
`milestones`, `mentions`, `guildChatLog`, `guildChatAllyLog` (kept from the removed alliance, never deleted).

**Messages**: hub sync domains `bulletin`, `poll`, `cta`.

**Checks**: `SMOKE_TEST.md` step 6. `GuildChat.lua` keeps no log since C3, but the feed still calls it. Tests:
`addon/tests/test_hub_guild.py`.
