# Roster

The Roster tab: the member list and each member's card, alts (linked by hand or found on the same account), join dates
(also from GuildLedger), the guild's roster log, officer notes, chat tags in front of guild chat lines, one name for
one player in a raid, and guest mode for players of other guilds.

**Files, in load order**: the original hub's `RosterLog.lua`, `MemberHistory.lua`, `AltSync.lua`, `Look.lua`,
`OfficerNotes.lua`, `AltRoster.lua`, `AltAutoDetect.lua`, `ChatTweaks.lua`, `RosterColumns.lua`, `AltDeparture.lua`,
`GuildAnalytics.lua`, `NoteCommand.lua`, `LevelQuery.lua`, `OfficerSheet.lua`, `RosterFrame.lua`, `MemberDetail.lua`,
`AltDepartureDialog.lua`; ours `ChatTag.lua`, `Joined.lua`, `Guest.lua`, `Names.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing): `MemberHistory:JoinedAt` calls `PackJoined.JoinedAt`;
`ChatTweaks:_BuildPrefix` calls `ChatTag.Prefix`; `Compat.UnitIdentity` calls `Names.Identity`, and the loot screens
and points call `Names` (`AwardName`, `Typed`, `GuestStanding`, `LootTable`, `Tidy`, `Key`). Guest mode is asked by
name wherever it changes something for a guest (the list heads `Guest.lua`'s last part): Org, the raid plan, the chat
guard (`Guest.Outbound`), member data (`Guest.FromGuild`), the window's tabs, J, the wizard, the tour and the loot
sub-tabs. Tests: `hub_guest_hooks.lua` (on the whole hub).

**Saved data** (in `AmazingHubDB`, per guild unless said): `altLinks`, `officerNotes`, `rosterLog`, `memberHistory`,
`chatTweaks` (with Pack), `noteCommand`; account-wide `AmazingHubDB.accountChars`, `altPending`, `altDeclined`,
`rosterColumns`, `packGuest`. Settings: `showOffline`, `sortBy`, `sortAsc`.

**Messages**: hub sync domain `audit`; comm type `SELF_ALT`; guest mode's own prefix `AmzHubGuest` (`shared/schema.md`
5, the one exception to "nothing leaves the guild").

**Chat tags** (admin, 2026-12-15): an own tag holds only letters of the main's name, in their order (`ChatTag.Fits`, checked when
saved and when shown); one that does not fit is ignored and the short tag shows.

**Rules in force** for guest mode (moved from `docs/dev/archive/GUEST_AUDIT.md` in cleanup C5):

- Member data (with its sign-ups) is stored only when it came over GUILD or from a guild member (`Guest.FromGuild`,
  asked first by `CommSystem:HandleBroadcast`). This holds for everyone, not only for guests.
- A guest's message is only ever about its sender; a key on the guild's roster is refused (`Guest.Stranger`). A guest is
  told only their own raids with the lead and their points, nobody else's name (`Guest.ReplyFor`).

**Checks**: Open: `docs/dev/checks/roster.md` (0.9.3 guests), the raid evening in `docs/dev/checks/raids.md` (RE-8a: a
name with a surname). Passed: `docs/dev/archive/checks-done-2026.md`: Hub round H (H10 join dates). `SMOKE_TEST.md`
steps 6 and 7. Tests: `addon/tests/test_hub_roster.py`.

`Look.lua` reads the character's look in the barber's chair (started from `Core.lua`'s module list) and sends it with
the member data: it only feeds the guild website, and stays with the website link (DECISIONS 2026-12-14).
