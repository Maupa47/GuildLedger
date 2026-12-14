# Roster

The Roster tab: the member list and each member's card, alts (linked by hand or found on the same account), join dates
(also from GuildLedger), the guild's roster log, officer notes, chat tags in front of guild chat lines, one name for
one player in a raid, and guest mode for players of other guilds.

**Files, in load order**: the original hub's `RosterLog.lua`, `MemberHistory.lua`, `AltSync.lua`, `Look.lua`,
`OfficerNotes.lua`, `AltRoster.lua`, `AltAutoDetect.lua`, `ChatTweaks.lua`, `RosterColumns.lua`, `AltDeparture.lua`,
`GuildAnalytics.lua`, `NoteCommand.lua`, `LevelQuery.lua`, `OfficerSheet.lua`, `RosterFrame.lua`, `MemberDetail.lua`,
`AltDepartureDialog.lua`; ours `ChatTag.lua`, `Joined.lua`, `Guest.lua`, `Names.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `altLinks`, `officerNotes`, `rosterLog`, `memberHistory`,
`chatTweaks` (with Pack), `noteCommand`; account-wide `AmazingHubDB.accountChars`, `altPending`, `altDeclined`,
`rosterColumns`, `packGuest`. Settings: `showOffline`, `sortBy`, `sortAsc`.

**Messages**: hub sync domain `audit`; comm type `SELF_ALT`; guest mode's own prefix `AmzHubGuest` (`shared/schema.md`
5, the one exception to "nothing leaves the guild").

**Checks**: `docs/dev/INGAME_TESTS.md`: 0.9.3 guests, Hub round H (H10 join dates), Raid evening (RE-8a: a name with a
surname). `SMOKE_TEST.md` steps 6 and 7. Tests: `addon/tests/test_hub_roster.py`.

`Look.lua` (appearance read in the barber's chair) is loaded but nothing calls it: a question for C4b.
