# Raid organisation: what the hub already gives us (audit, phase O0)

2026-12-01. This is the answer to `docs/dev/archive/organisation-instructions.md` phase O0, checked against the working tree
at `535a4f9`: the hub as generated in `addon/AmazingHub` (GuildOS 1.40.0, `1f9fa9d`), `addon/hub-extra`, and the
Forever API docs in `vendor-ref/wow-ui-source` (branch `forever`, build 1.60.1.71139). Paths below are relative to
the repository root. `AmazingHub/...` means `addon/AmazingHub/...`. Nothing was built or run in the game. The sizes
in item 4 were measured with the hub's own LibSerialize and LibDeflate under lupa, on made-up data.

Short version:
- The sub-tab needs one patch set (five anchors in `Features/Roster/RosterFrame.lua`, each unique). The feature's `subs`, the domain `org`, the member
  actions and every wrap can live in our own files.
- The sign-up can travel inside member data as planned. A 0.8.0 client stores `org` as it is: no checks, no size
  limit.
- The hub keeps its data per guild, shared by every character of the account. That makes "one sign-up per
  player" easy on the member's PC.
- **Surprise 1:** the hub's calendar has **no catch-up**. A member who is offline when an event is created or
  changed never receives it. Our officers must re-send the plan's events themselves (item 5).
- **Surprise 2:** `CompanionImport:InviteAll` and the whole Start-raid stepper refuse unless the web companion is
  on. One small wrap of `Import:CanInvite` fixes that (item 7).
- **Surprise 3:** inside an instance, raid members' names may be secret, and whether a raid unit's name carries the
  surname has never been measured. Both affect "who was there" (item 9).

---

## 1. The sub-tab and `/amazing open raids organisation`

**Where it is built.** `AmazingHub:CreateRaidHubPanel` (`AmazingHub/Features/Roster/RosterFrame.lua:438-549`):
- It makes one panel per sub-tab (`:455-468`). Its local `SUBTABS` list (`:478-484`) sets the order of the buttons.
- `SetSubTab` (`:489-501`) shows one panel. It refuses an officer-only key for a non-officer, but it accepts any
  other key, **unknown ones included**: an unknown key hides every panel and leaves the tab blank.
- The default is `"sessions"`, set twice (`:539-545`). `container.SelectSub = SetSubTab` (`:548`).
- The Core Sign-up button sits at the right of the bar (`:522-536`). The `MakeResponsive` callback shows it again
  on every resize (`:535`), so hiding it from outside does not last.

**The feature entry.** `subs = { "sessions", "raiders", "cores", "audit", "raidtools" }` is in
`AmazingHub/UI/Features.lua:25-29`.
- Nothing in the hub reads `subs` except a self-test that checks its type (`AmazingHub/UI/FeatureRegistry.lua:125-129`).
- The developer Lab also walks it (`addon/AmazingHubDev/Lab.lua:343`).
- So it is a plain table on the feature, and our own file can change it without a patch:
  `table.insert(UI:GetFeature("raids").subs, 1, "organisation")`, and drop the hidden keys the same way.

**The patch** (rebrand-hub.py style; every anchor was counted in the generated file and occurs exactly once):

```python
    # --- Raid organisation (docs/dev/archive/organisation-instructions.md, O2) ------------------------------------------
    ("Features/Roster/RosterFrame.lua",
     "    local SUBTABS = {\n"
     "        { key = \"sessions\",  label = L[\"Sessions\"],   panel = sessPanel,    officerOnly = false },\n",
     "    -- Amazing Hub: Raids > Organisation comes first (hub-extra/OrgPanel.lua)\n"
     "    local orgPanel = MakeSubPanel()\n"
     "    if AmazingHub.CreateOrgPanel then AmazingHub:SafeCall(AmazingHub.CreateOrgPanel, AmazingHub, orgPanel, mainFrame) end\n"
     "    local SUBTABS = {\n"
     "        { key = \"organisation\", label = \"Organisation\", panel = orgPanel, officerOnly = false },\n"
     "        { key = \"sessions\",  label = L[\"Sessions\"],   panel = sessPanel,    officerOnly = false },\n",
     "Raids: the Organisation sub-tab, first"),
    ("Features/Roster/RosterFrame.lua",
     "        { key = \"raidtools\", label = L[\"Raid Tools\"], panel = rtPanel,      officerOnly = false },\n"
     "    }\n",
     "        { key = \"raidtools\", label = L[\"Raid Tools\"], panel = rtPanel,      officerOnly = false },\n"
     "    }\n"
     "    -- Amazing Hub: sub-tabs the pack hides (hub-extra/Org.lua; data stays); takes effect at the next /reload\n"
     "    local hide = (AmazingHub.RaidSubsHidden and AmazingHub.RaidSubsHidden()) or {}\n"
     "    for i = #SUBTABS, 1, -1 do\n"
     "        if hide[SUBTABS[i].key] then table.remove(SUBTABS, i) end\n"
     "    end\n",
     "Raids: hidden sub-tabs"),
    ("Features/Roster/RosterFrame.lua",
     "        activeSubTab = key\n"
     "        for _, t in ipairs(subTabBtns) do t:SetActive(t.key == key) end\n",
     "        local known = false -- Amazing Hub: an unknown or hidden key leaves the tab as it is\n"
     "        for _, st in ipairs(SUBTABS) do if st.key == key then known = true end end\n"
     "        if not known then return end\n"
     "        activeSubTab = key\n"
     "        for _, t in ipairs(subTabBtns) do t:SetActive(t.key == key) end\n",
     "Raids: an unknown sub-tab key changes nothing"),
    ("Features/Roster/RosterFrame.lua",
     "        if not activeSubTab then\n"
     "            SetSubTab(\"sessions\")\n"
     "        end\n"
     "    end)\n"
     "\n"
     "    SetSubTab(\"sessions\")\n",
     "        if not activeSubTab then\n"
     "            SetSubTab(\"organisation\") -- Amazing Hub\n"
     "        end\n"
     "    end)\n"
     "\n"
     "    SetSubTab(\"organisation\")\n",
     "Raids: Organisation is the default sub-tab"),
    ("Features/Roster/RosterFrame.lua",
     "        signup:SetShown(used + UI.GAP + signup:GetWidth() + UI.GAP <= w)\n",
     "        signup:SetShown(not hide.signup and used + UI.GAP + signup:GetWidth() + UI.GAP <= w) -- Amazing Hub\n",
     "Raids: the Core Sign-up button follows the hidden list"),
```

Notes:
- The two default lines cannot be two patches: `    SetSubTab("sessions")\n` is a substring of the indented
  one and would count twice. That is why they are one anchor.
- `CreateOrgPanel` and `RaidSubsHidden` are defined in our files. Those load after `RosterFrame.lua`, but the tab
  is built lazily on first open (`AmazingHub/UI/Window.lua:415-424`), so both exist by then. If either is missing,
  the tab stays as upstream has it.
- The Cores and Raiders panels are still built (`:465-468`), only not shown. Skipping their builders would need
  more anchors and gains little.

**How `/amazing open raids organisation` gets there:**
1. `Core/Commands.lua:867-881`: `/amazing open <id> [sub]` reads the id and the sub, checks
   `def.tab or def.opens`, and calls `UI:OpenWindow(id, sub)`.
   - The text is only trimmed (`:214`), never lowercased. The key must be typed as `organisation`.
2. `UI/Window.lua:736-788` checks four things in turn: absent, disabled, start failed, allowed.
   - Disabled prints "Raids is disabled in Settings.", which is what happens today: `raids` is in
     `OFF_BY_DEFAULT` (`addon/hub-extra/PackTweaks.lua:17`, read in `AmazingHub/Core/Core.lua:1356`).
   - Then it shows the window, calls `f:SetActiveTab("raids")` (which builds the panel the first time) and
     `panel.SelectSub("organisation", filter)` (`:786`).
3. That is `SetSubTab` above. Officer-only keys are refused there for non-officers.

## 2. Member data: the wrap, what 0.8.0 does with `org`, where the sign-up lives

**The wrap works from our own file.** The only caller is `CommSystem:BroadcastMyData`
(`AmazingHub/Core/CommSystem.lua:533-551`), and it goes through the table:
`AmazingHub.DataCollector:GetBroadcastData()` (`:549`). The function is `AmazingHub/Core/DataCollector.lua:710-811`.
Our patch #43 (ChatTag fields) changes its body. A wrap stacks on top of that:

```lua
local DC = AmazingHub.DataCollector
local base = DC.GetBroadcastData
function DC:GetBroadcastData(...)
    local clean = base(self, ...)
    if type(clean) == "table" then
        local ok, org = pcall(AmazingHub.Org.Outgoing)  -- nil unless this character holds the account's sign-up
        if ok then clean.org = org end
    end
    return clean
end
```

The receive side can be wrapped the same way.
- `HandleBroadcast` calls `AmazingHub.DataCollector:StoreReceivedData(key, playerData)` (`CommSystem.lua:574`).
- The key is built from the **sender's** name (`:566-571`), so nobody can write another member's record.
- Proposal: take `org` out of `data`, call the original, and only if it returns `true` hand `org` to `Org` to
  check and store. A rejected or stale broadcast then never touches the sign-up.

**What a 0.8.0 receiver does with `org`** (`DataCollector.lua:628-705`):
- It needs `name` and `class`, and drops the **whole** broadcast if its `lastUpdate` is older than the stored one
  (`:629-636`). `lastUpdate` is the sender's PC clock `time()` (`:93`), not server time.
- Otherwise it copies **every key** except `recipes` into `db.members[key]` (`:651-655`).
- So `org` is stored as it is and saved in `AmazingHubDB`: **no check, no size limit**. The transport has no cap
  either: the chunk count comes from the header (`CommSystem.lua:336-379`).
- No Lua error is possible: nothing reads the field.
- `DropDeparted` removes it when the member leaves (`AmazingHub/Core/Utils.lua:1344-1365`).

Consequences for us:
- A field that is left **out** of a broadcast never clears the receiver's copy (merge key by key). Withdrawing
  must send `org = { v = 1, at = …, off = true }`, never `nil`.
- Our receivers must cap and check everything themselves (range, `d` ≤ 20, string lengths). 0.8.0 clients keep
  whatever arrives, which is harmless because they never read it.

**Saved-data scopes.** The TOC has only `## SavedVariables: AmazingHubDB` (`AmazingHub/AmazingHub.toc:6`). There is
no per-character file.

| Scope | Where | Shared by |
|---|---|---|
| Per guild | `AmazingHubDB["<guild>-<realm>"]` = `AmazingHub.db` (`Core/Core.lua:169-224`, defaults `:42-95`). Holds `settings`, `profile`, `members`, `myData`, … | every character of the **account** in that guild |
| Account root | `AmazingHubDB.accountChars`, `altPending`, `altDeclined` (`Features/Roster/AltAutoDetect.lua:30-45`) | every character of the account |
| Per character | none. Per-character data is keyed by character inside the per-guild db (e.g. `wishlists[charKey]`). | – |

- `db.profile` is therefore account-wide per guild. `prefRoles` (`Core/Core.lua:1572-1586`) is already shared by all
  of an account's characters in the guild, and every one of them broadcasts it (`DataCollector.lua:781-783`).
- `/amazing reset` wipes the per-guild db, sign-up included. `accountChars` survives (`AltAutoDetect.lua:30-31`).

**Proposal: one sign-up per player.**
1. Keep it in the per-guild db: `db.org.mine = { char = <member key>, rec = <the org table> }`. Every character of
   the account in this guild opens the same sign-up. The screen says "for <character>" and offers "Sign up this
   character instead".
2. Only the character named in `mine.char` adds `org` to its broadcast. The others add nothing.
3. Moving the sign-up to another character:
   - The new character sends its `org` with a new `at`.
   - The account notes `db.org.moved[oldKey] = at`. The old character sends `org = { v = 1, at, off = true }` the
     next time it logs in.
   - Until then, receivers that link the two (the same main through `AltRoster:GetMain`, `Features/Roster/AltRoster.lua:18-21`)
     keep only the newest `at`.
4. No field naming another character is honoured from the wire. That is the rule "nobody writes another member's
   record".

## 3. The roster as the hub holds it

There is **no cached roster**. Each reader loops over `GetGuildRosterInfo` itself (`Features/Roster/RosterFrame.lua:1186-1196`,
`Features/Roster/AltRoster.lua:82-94`). Use these:

| What | Where |
|---|---|
| **Key** | `AmazingHub:KeyOfRosterName(full)` (`Core/Utils.lua:330-332`) = `GetPlayerKey(name, realm)` (`:318-326`). On Forever that is `"First Surname-<this client's realm>"`, or the name alone when the client knows no realm. `RealmBound` is false on Forever (`:229-233`), so any realm passed in is ignored. A key that arrives in a payload must go through `AmazingHub:LocalMemberKey(key)` (`:490-495`, issue #97). Never split it ourselves. |
| Is the roster complete? | `AmazingHub:WholeRoster()` (`Core/Utils.lua:1320-1330`): nil while loading. |
| Level, class | `GetGuildRosterInfo(i)` values 4 and 11 (`Core/Utils.lua:724-725`, `GetMemberRecord`). The addon's own copy is `db.members[key].level` / `.class`, from that member's broadcast (`DataCollector.lua:85-87`). Prefer the roster; fall back to the broadcast. |
| Online | value 9 of `GetGuildRosterInfo`. |
| Last seen | Two sources. `db.members[key].lastUpdate` is the member's own collect time (sender PC clock); `.lastSync` is when this client stored it (`DataCollector.lua:663`). The game's last login is `GuildManager:LastOnlineTime(i)` (our patch, `Features/Leadership/GuildManager.lua:55-59`, from `GetGuildRosterLastOnline`, `:223-230`). The roster's "Last seen" uses the later of the two (`tools/rebrand-hub.py` patches "roster rows: the game's last login"). For "seen in the last 14 days", use `max(lastUpdate, LastOnlineTime)`, and online counts as now. |
| Alt group | `AltRoster:GetMain(key)` over `db.altLinks` (`Features/Roster/AltRoster.lua:18-21`). |
| **Gear level** | `db.members[key].avgIlvl`. On Forever it is `CalculateAvgIlvl(gear)` (`DataCollector.lua:96, 421-437`): the rounded mean of `ilvl` over the **equipped** slots of `AmazingHub.SlotIDs` (`Core/Data.lua:199-217`); empty slots are left out. `Compat.AverageItemLevel` is retail only (`Core/Compat.lua:960-966`). The broadcast also carries `gear[slot].ilvl` (`DataCollector.lua:741-760`). 0 means unknown (cold item cache). |

## 4. `CommSystem:_Answer`, sizes, budgets, SyncService

**The digest wrap.**
- `HandleRequest` (`CommSystem.lua:608-621`) answers at most once per `ANSWER_GAP = 120` s (`:598`), or 15 s for a
  `/amazing sync` (`NOW`). A held request is answered at the end of the gap, not dropped.
- The local `answer` calls `self:_Answer()` through the table (`:601-606`), so a wrap works.
- `_Answer` (`:623-781`) staggers 0-3 s, then queues every officer backfill on timers from 0.5 to 7.5 s.

```lua
local CS = AmazingHub.CommSystem
local baseAnswer = CS._Answer
function CS:_Answer(...)
    baseAnswer(self, ...)
    if AmazingHub:IsOfficer() and AmazingHub.Org then
        AmazingHub.Compat.After(8 + math.random() * 2, function() AmazingHub:SafeCall(AmazingHub.Org.SendDigest, AmazingHub.Org) end)
    end
end
```

**Serialiser and transport.**
- `SyncService:Publish` (`Core/SyncService.lua:190-241`) wraps the data in an envelope
  (`v, id, av, dom, act, ts, rev, pv, src, data`) and serialises it with LibSerialize (`AmazingHub-LibSerialize`).
- `CommSystem:SendMessage` (`CommSystem.lua:210-252`) puts `"SV:"` in front, then runs LibDeflate `CompressDeflate`
  and `EncodeForWoWAddonChannel` (escapes `\000` and `\001`).
- Up to 250 bytes it goes as one `S:` message. Above that it is cut into 230-byte chunks with an `M:id:i:n:`
  header, sent 0.1 s apart through ChatThrottleLib (priority `BULK` unless given).
- The receiver drops a message whose next chunk is more than 30 s late (`:144-150, 342-360`).

**Measured sizes** (real libs, made-up guild, keys `"First Surname-Realm Name"`):

| Message | Serialised | On the wire | Messages |
|---|---|---|---|
| `plan`, 7 raids (1×40, 2×20, 4×10), 104 seats, 7 nights × 15 backups, 20 reasons | 6.4 KB | 1.46 KB | 7 |
| the same, 110 seats | 6.5 KB | 1.49 KB | 7 |
| member broadcast `BC` without / with `org` | – | 642 / 717 B | 3 / 4 |
| `org` alone | 168 B | 162 B | 1 |
| `relay`, 10 sign-ups | 794 B | 293 B | 2 |
| `seen`, 20 receipts | 894 B | 336 B | 2 |
| `digest` / `want` / `answer` | 93-130 B | 98-133 B | 1 each |
| `cfg` | 239 B | 227 B | 1 |
| `leads` (12) | 524 B | 251 B | 2 |
| `stats` (110 raiders × 6 counts) | 4.8 KB | 757 B | 4 |

The made-up names repeat more than real ones and compress well. Plan for a `plan` of **1.5-2.5 KB, 7-11 messages**.
Keeping full keys in the plan costs little: LibSerialize stores a repeated string once and refers to it after that.

**Draft budget rows** (for `shared/schema.md`, not added).

Section 5 today describes the `GuildLedger` prefix (`Comms.lua`, ≤ 255 bytes, 1 message/s). These messages go
through the **hub** (`AMAZINGHUB` prefix, `Core/Config.lua:28`; ChatThrottleLib, chunked), so they belong in a new
sub-table "5b. Amazing Hub sync, domain `org`" in the same format:

| Kind | Sender | When | Priority | Worst case, whole guild |
|---|---|---|---|---|
| `org` field in `BC` (no new kind) | each member with a sign-up, from the signed-up character only | with their member broadcast: every 300 s, on a save, and when answering a request (≥ 120 s apart) | BULK | +1 chunk per broadcast. 110 raiders: ≤ 22 extra/min; 1 000 signed up: ≤ 200/min (the broadcasts exist already: 3 chunks each) |
| `seen` receipt | officers | at most once a minute per officer, only when new sign-ups were stored; ≤ 20 keys per message | BULK | 1-2 messages per officer per minute; 5 officers ≤ 10/min; usually 0 |
| `digest` | officers | in `_Answer`, so at most once per `ANSWER_GAP` (120 s) per officer | BULK | 1 message; 5 officers ≤ 2.5/min |
| `want` | any client missing a revision named in a digest | 1-5 s after the digest, not if it heard the same `want` meanwhile; at most once per 5 min per client | BULK | 1 message; bounded by logins: ~20 logins/min ≈ 20/min, typically a few |
| `relay` (sign-ups) | officers | answer to a `want` for sign-ups; one officer answers (random 1-5 s, stands down when it hears another); ≤ 1 per 10 min per officer | BULK | 110 sign-ups ≈ 3 KB ≈ 13 messages; ≤ 13/min per answering officer |
| `plan` | officers and raid leads (officer rank) | on Publish, on each change (Put in, a seat moved, can't-make-it), and once per `want` (one answer per week number per minute) | NORMAL | 7-11 messages per send; a busy raid night with 10 changes an hour ≈ 2/min; with wants ≤ 11/min |
| `cfg` | officers | on change and per `want` | NORMAL | 1 message |
| `leads` | officers | on change and per `want` | NORMAL | 1-2 messages |
| `stats` | officers | after Close the night (≤ 7 per week) and per `want` | BULK | ~4 messages for 110 raiders |
| `answer` | a member holding a seat | one per click (I'll be there / Can't make it) | NORMAL | 1 message; all 110 seats answering in the first 10 min ≈ 11/min |
| calendar `event` create/update/cancel (domain `event`, existing) | the publishing officer | one per raid on Publish or a change; re-sent at the stored revision in `_Answer` at most every 10 min (item 5) | BULK | 7 events × 1-3 messages |

**SyncService** (`Core/SyncService.lua`):
- `OFFICER_DOMAINS` (`:33-55`): writes need `IsOfficerByName(sender)` = guild rank ≤ `settings.officerMaxRank`
  (`Core/Core.lua:1238-1241`; own rank `:1088-1094`; default 1, `:52`).
- `GUILD_ONLY_DOMAINS` (`:59-68`) are domains whose own handlers check rank, but only over GUILD.
- `OFFICER_CHANNEL_DOMAINS` (`:72-75`) are never sent on Forever, which has no officer addon channel
  (`Core/Compat.lua:2304-2309`).
- `MEMBER_ACTIONS` (`:80-85`) are actions any member may send in an officer domain. `RANKED_ACTIONS` (`:89-91`)
  are calendar writes by event-creator ranks.
- `Validate` (`:300-318`) reads these tables **at receive time**, as fields of the module. So
  `SyncService.OFFICER_DOMAINS.org = true` and `SyncService.MEMBER_ACTIONS.org = { answer = true, want = true }`
  from our file work without a patch (finding 4.5 confirmed).
- `On(domain, fn)` (`:175-177`) only fills `handlers`, which `Initialize` never resets (`:101-110`), so we can
  register at load.
- `NextRevision` (`:356-363`) is local + 1 over the highest revision this client applied. Two officers editing the
  same plan offline can produce the same revision. Proposal: store the publisher and time with the revision, and
  break ties on those.

Forever guards on this path:
- `Compat.SendAddonMessage` (`Core/Compat.lua:2363-2367`) passes the guild guard (`AllowedOutbound`) and refuses
  secret arguments and messages over 255 bytes (`:2227-2238`).
- During a lockdown it holds messages, up to `HELD_MAX = 200` (`:2161`, `:2183-2192`). Past that the oldest is
  dropped, which can lose one chunk of a plan; the receiver then drops the plan after 30 s, and `want` repairs it.
- Receiving: `CHAT_MSG_ADDON` is never secret. Our own messages are not delivered back to us (`CommSystem.lua:324-328`).
  Handlers run in `SafeCall` (`SyncService.lua:289`). An envelope with `v > 2` is ignored.
- A 0.8.0 client has no handler for `org`, so it ignores the whole domain silently (as in HUB_AUDIT 10.7).

## 5. The calendar

- **`Calendar:Create(title, when, size, note, kind, shareAlliance)`** (`Features/Raids/Calendar.lua:482-489`):
  - Needs `MayCreateEvents()` and `MayCreateKind(kind)` (both true for an officer) and a non-empty `title`
    (`:464-479`).
  - `when` is a UTC epoch.
  - `size` is any number (default the client's raid size). `kind` "RAID".
  - It returns the event; `e.id` = `%X%04X` of server time and a random number (`:361-363`). Publishes `event/create`
    with revision 1 (`:450-462`).
- **`Calendar:Update(id, …)`** (`:1013-1049`): `MayManage(e)` = officer, or the creator for their own (`:48-53`). It
  keeps the RSVPs and publishes `update` with a new revision. **`Cancel(id)`** (`:999-1010`); `Delete(id)` leaves a
  tombstone (`:1054-1065`).
- **Note length.** The module and the receivers set no cap (`OnSync`, `:1117-1176`, stores `note` as given).
  - The hub's own editor limits the description to 500 letters (`Features/Raids/CalendarPanel.lua:231`) and the title to 60
    (`:179`). An officer who opens our event in that editor would cut a longer note.
  - **Keep the note ≤ 500 characters and the title ≤ 60.** A 40 with 28 names is about 500 characters, so list the
    lead, tanks, healers and open seats in full and the damage dealers by name only while it fits; otherwise
    "+N more (Raids > Organisation)".
  - The note is shown as plain text (`Features/Raids/CalendarPanel.lua:675-679`).
- **A member's RSVP on our event works unchanged.**
  - `Calendar:Rsvp(id, status, role)` (`:1068-1081`) accepts any event that is not cancelled, whoever made it.
    `status` is yes/tentative/no; `role` is `TANK`/`HEALER`/`DPS`.
  - `rsvp` is a member action (`SyncService.lua:81`); the receiver keys it by the sender (`Calendar.lua:1205-1213`).
- **No catch-up (surprise 1).**
  - No `Calendar` backfill is called from `CommSystem:_Answer` (`:623-781`), and no other path re-sends events: the
    only `Publish("event", …)` calls are the writes themselves (`Calendar.lua:454, 691, 910, 965, 994, 1006, 1045,
    1062, 1078, 1607`).
  - An event reaches only the clients online when it is created or changed. RSVPs are not re-sent either.
  - **Fix in our code:** an officer's `_Answer` wrap re-sends the current and next week's plan events as `event/update`
    at their **stored** revision (`SyncService:GetRevision`, not `NextRevision`), at most every 10 minutes.
  - A client that has the event drops it (`ShouldApply`, `Calendar.lua:1128`). A client that lacks it, 0.8.0
    included, takes it.
  - This is what makes section 9's "a member on an older pack sees the raid there" true. The truth about who
    answered stays in our `plan`.
- **The "Next raid" widget** (`addon/hub-extra/NowWidgets.lua:328-355`):
  - It shows `UI.Agora:NextRaid()` (`Features/Now/Agora.lua:73-82`): the earliest event of kind RAID (or no kind) that is not
    cancelled and starts after now, **for the whole guild, not the player**.
  - With 7 raids a week it shows whichever raid is next, mine or not, so we need the planned "My raids" widget.
  - Its time is `AmazingHub:LocalDate` = the PC's time zone (`Core/Core.lua:1320-1330`), not server time. The
    calendar list uses `date()` too (`Features/Raids/CalendarPanel.lua:647`).
- **Calendar sync on Forever.** The hub's calendar is plain addon messages (domain `event`), so it works on Forever
  outside a lockdown.
  - The game's own calendar is separate: `GameCalendar`, `Compat.CalendarCreateGuildEvent` (`Core/Compat.lua:2547-2560`).
    Measured on Forever (`Core/Compat.lua:2405-2409`): reading is free, but creating needs a hardware click.
    `C_Calendar.AddEvent` and `UpdateEvent` are `HasRestrictions` (`CalendarDocumentation.lua:11-13, 877-879`).
  - The hub offers that only for raids from the site. Adding our raids there would be one officer click per raid
    (optional, not in O4).

## 6. Cores, Raiders, Core Sign-up: hiding them

| Piece | Still used elsewhere | Hidden, what dangles |
|---|---|---|
| **Cores** sub-tab (`Features/Raids/CorePanel.lua`, officers only) | `CoreManager` keeps running (`Core/Core.lua:313`); its uses are listed below this table | Nothing breaks: with no cores every lookup returns empty or the guild default. Existing cores stay in the data, their loot rules keep applying in the Loot window (off by default), and the roster's "Core" column stays, empty. `/amazing open raids cores` would blank the tab without the "unknown key" anchor of item 1. |
| **Core Sign-up** button (`Features/Roster/RosterFrame.lua:522-536`), frame (`UI/FeaturePanels.lua:242-338`), `/amazing signup` (`Core/Commands.lua:693-715`) | – | The button must go with the patch (`hide.signup`). `/amazing signup` still opens the frame. With no cores it lists nothing; leave it. |
| **Raiders** sub-tab (`Features/Raids/RaiderPanel.lua`, `Features/Raids/RaiderRoster.lua`) | The roster's Roles column (`Features/Roster/RosterFrame.lua:199-210`, `RaiderRoster:EffectiveRoles`); officers answer requests with `RR` (`CommSystem.lua:432-437`) | A member's own roles (`prefRoles`) can still be set in Settings (`UI/SettingsPanel.lua:349`) and at first run (`Features/Tour/Onboarding.lua:98`), and the group finder uses them (`Features/Groups/LFGBoard.lua:338`). Officers' overrides lose their screen; the data stays. **Proposal:** Org sets `prefRoles` from the sign-up's roles when it saves (`AmazingHub:SetMyRoles`, `Core/Core.lua:1576-1586`), so the Roles column and the group finder agree with the sign-up. |
| Sessions, Audit, Raid Tools | – | Keep them: Sessions reads the raid tracker (item 9); Audit filters by core but works without one. |

Where `CoreManager` is still used:
- `Features/Raids/RaidTracker.lua:178` (penalties per core), `:585` (`EndNight`), `:807-821` (`DetectCore` tags a night
  with a core).
- `Features/Loot/LootMaster.lua`, `LootRule.lua:1815`, `Points.lua:165`: per-core loot rule and points.
- `Features/Roster/RosterFrame.lua:270-282`: the "Core" column.
- `Features/Raids/AuditPanel.lua:187`: the core filter.
- `Features/Raids/Readiness.lua:73-82`: cores in the readiness card.

**Proposal (= the default):**
- Hide **Cores**, **Raiders** and the **Core Sign-up** button. Keep **Sessions**, **Audit** and **Raid Tools**.
- `RaidSubsHidden()` reads `cfg` (section 8 G), defaulting to `{ cores = true, raiders = true, signup = true }`. It
  takes effect after a `/reload`, because the panel is built once.
- Drop the hidden keys from the feature's `subs` too (item 1), so the Lab does not walk them.

## 7. The invite path

`Features/Web/CompanionImport.lua` takes a roster table
`{ title, instance, members = { { name, group } }, signups = { { name, group, why, invite } } }`.
Its public steps:

| Step | Function | Gate | With our own roster |
|---|---|---|---|
| Who to invite, who is here, who is offline | `planned`, `survey`, `planMatcher`, `inviteRoom` (`:1246-1351`) | file-local | used through the functions below |
| Invite | `Import:InviteAll(roster)` (`:1353-1374`): asks as many as the group has room for; once a minute per person (`INVITE_WAIT`, `:1239`); never someone the roster shows offline | `Import:CanInvite` (`:1125-1133`): **the web companion must be on** (`Companion:IsEnabled()`), plus leader or assistant | **blocked as is** (surprise 2) |
| Stepper | `RaidStart:Next/Run/Click(roster)` (`:1586-1693`): invite 4 → convert → invite the rest → arrange, one step per click | `CanInvite` again (`:1588-1589`) | same |
| Arrange groups | `Import:OrganizeGroups(roster)` (`:1544-1556`) | `CanOrganize` (`:1146-1155`): in a raid, leader or assistant, not in combat | **works as is** |
| Remove outsiders | `TrimToPlan` / `AskTrim` (`:1432-1466`) | leader only | works; not needed |

**Proposal.**
- Build `{ members = { { name = <display name, no realm>, group = n } }, signups = {}, title = <raid name>, amzOrg = true }`
  from the plan.
- Wrap `Import.CanInvite` in our own file so a roster marked `amzOrg` skips only the companion check:

  ```lua
  local base = Import.CanInvite
  function Import:CanInvite(roster)
      if type(roster) == "table" and roster.amzOrg then
          if not AmazingHub.Compat.IsLeaderOrAssist() then return false, "Only the group's leader or an assistant can invite." end
          return true
      end
      return base(self, roster)
  end
  ```

- Every caller goes through the table (`self:CanInvite`, `Import:CanInvite`), so this works.
- Then `RaidStart:Click(ourRoster, true)` is the whole **Invite** button, one step per click.
- Names: on Forever `presence(name)` is the name itself (`:1160-1163`) and the invite uses it unchanged (`:63-65`).
  Pass "First Surname" as the roster shows it. A unit name read without the surname is matched by first name
  (`:1267-1285`).

What it rests on (all in `Core/Compat.lua`):

| Compat call | WoW API | Forever docs | Click? |
|---|---|---|---|
| `Compat.InviteUnit` (`:1654-1658`) | `C_PartyInfo.InviteUnit(targetName)` | `PartyInfoDocumentation.lua:357-367`: not `HasRestrictions`; `RequiresValidInviteTarget`, `SecretArguments = AllowedWhenUntainted` | **Yes in practice:** on Forever an invite started from an event printed but invited nobody, while the same invite from a click worked (`Compat.NeedsClick`, `:2240-2247`; GuildOS `docs/forever/README.md:170-175`). So invites only from a button click, as the stepper does. |
| `Compat.ConvertToRaid` (`:1710-1714`) | `C_PartyInfo.ConvertToRaid()` | `PartyInfoDocumentation.lua:134-137`: **`HasRestrictions = true`** | Yes: its own click (the stepper's "convert" step). |
| `Compat.SetRaidSubgroup` / `SwapRaidSubgroup` (`:1719-1731`) | globals `SetRaidSubgroup`, `SwapRaidSubgroup` | **not in the Forever API docs** (they are older globals; our sparse checkout has no FrameXML that calls them). Allowed because the hub already uses them; protection state unknown. Compat calls them in `pcall` and returns false when missing. | From the "arrange" click; out of combat (`CanOrganize`). Needs an in-game check. |
| `Compat.IsLeaderOrAssist` (`:1751-1755`) | `UnitIsGroupLeader`/`UnitIsGroupAssistant` | secret when identity is restricted; read as "no" | – |
| `Compat.UnitIdentity` (`:79-85`), `GetRaidRosterInfo` (`raidLayout`, `:1470-1497`) | unit names | may be secret (skipped); whether `GetRaidRosterInfo` names are ever secret is unmeasured (GuildOS README `:204-205`) | – |

`Compat.GroupRoster` (`:1682-1706`) and `Compat.InGroup` (`:1775-1779`) read the group the way Forever needs:
surname joined, plus a `~First` fallback. Use them for the "who is missing" list.

## 8. The raid week and server dates

- **The week.**
  - `RaidTracker:ResetOrigin()` (`Features/Raids/RaidTracker.lua:198-201`) picks the region from `Compat.Region()`
    (`GetCurrentRegion`, `Core/Compat.lua:97-102`; 3 = `eu`) and a fixed origin (`:188-193`):
    **EU = Wednesday 2005-12-28 04:00 UTC**.
  - `GetWeekNum(ts) = floor((ts - origin) / 604800)` and `WeekStart(n) = origin + n * 604800` (`:208-216`).
  - Both take **UTC** timestamps (`GetServerTime()`), so the server's wall clock does not enter. The week runs
    Wednesday 04:00 UTC to the next Wednesday 04:00 UTC, i.e. 05:00 server time in winter if the server is on
    UTC+1. A Tuesday night 20:00-22:00 stays in its week.
  - The first raid week is number **1093**: 2026-12-09 04:00 UTC to 2026-12-16 04:00 UTC.
  - `Readiness.FOREVER_RAIDS.opensAt = 1796774400` is 2026-12-09 **00:00 UTC**, four hours before that week
    starts. A night planned on 2026-12-09 is in week 1093 either way.
- **Which weekday the reset is on this client.**
  - The table says Wednesday (EU). That matches decision 7, but it is the hub's assumption for the EU region, not a
    Forever measurement.
  - The hub cross-checks it against `C_DateAndTime.GetSecondsUntilWeeklyReset()` in `/amazing selftest`
    (`raidtracker.weekly_reset`, `RaidTracker.lua:219-233`; `Core/Compat.lua:148-152`).
  - `C_DateAndTime.GetWeeklyResetStartTime` also exists (`DateAndTimeDocumentation.lua:126-131`).
  - **Ask an officer to run `/amazing selftest` once on a Forever character.** If it fails, take the week start from
    `GetServerTime() + GetSecondsUntilWeeklyReset() - 7 * 86400` instead of the table.
- **A night's date string** (`"YYYYMMDD"`, server calendar). Two sources of the server's offset:
  - `hub-extra/ServerClock.lua:15-33`: `C_DateAndTime.GetServerTimeLocal() - GetServerTime()`, rounded to 15 min.
  - `Compat.RealmOffset()` / `RealmClock(utc)` / `EpochOfRealm(t)` (`Core/Compat.lua:2451-2471`): from
    `C_DateAndTime.GetCurrentCalendarTime()`, plain arithmetic, no PC time zone. The game-calendar code already
    uses these.
  - Use the second, in one helper:
    `local c = Compat.RealmClock(utc); key = string.format("%04d%02d%02d", c.year, c.month, c.day)`, and
    `nightUtc = Compat.EpochOfRealm({ year = y, month = m, day = d, hour = 20, minute = 0 })`.
  - The weekday index from the reset day is the number of server-calendar days since the reset's server date.
  - Never `date()` without `!`: it is the PC's time zone.
- **Daylight saving.** The offset is today's.
  - Dates are not affected. But a night's UTC time computed before a DST change, for a night after it, is one hour
    off. The next changes are 2027-03-28 and 2027-10-31.
  - Store a night as date + "20:00" in the plan, and compute `when` (calendar event) on the publishing click. In the
    week of a change, re-publish after the change.

## 9. The raid tracker on Forever's raids

- **A night is recorded**, and no list of instances is needed.
  - `CheckZone` (`RaidTracker.lua:299-360`) runs on `ZONE_CHANGED_NEW_AREA` and 1 s after login or `/reload`
    (`:257-296`).
  - Any `instanceType == "raid"` counts: on Forever `IsTracked` is true for every raid (`:130-135`). The `isRetail`
    branches only concern difficulty.
  - `StartSession` (`:365-430`) takes name and size from `GetInstanceInfo`; `size` = `maxPlayers` is read again if it
    was missing (`:672-677`).
  - `FOREVER_RAID_KEYS` only knows Onyxia's Lair (map 249, `:69-71`). It matters only for the website's `raidId`,
    not for us. Barrow Deeps and Hyjal get no key, which is harmless.
  - The tracker runs for everyone: the `raidTracker` module switch defaults on (`Core/Core.lua:58`); it is not the
    Raids tab switch. Its chat lines are hidden by the pack's quiet mode.
- **When a night is kept.**
  - It ends 20 min after leaving the zone (`:347-357`). It is dropped under 10 minutes (`:558-566`).
  - It counts as a guild raid with ≥ 50 % guild members (`IsGuildRaid`, `:498-535`).
  - It is saved on the client that was in the raid (`db.raidTracker.sessions[startTime]`, `:569`). **Only officers
    broadcast** sessions (`BroadcastRaidData`, `:1322-1324`). Since every raid lead has an officer rank, the lead's
    client has it.
  - Match it to our raid by size (10/20/40), start time within the night, and overlap with the seats.
- **Who was there.**
  - `session.players[key] = true` from snapshots: start, every 5 min, every roster change, encounters, end
    (`TakeSnapshot`, `:609-680`).
  - Two unmeasured risks on Forever (surprise 3):
    1. A raid member whose identity is secret is **skipped** (`Compat.UnitIdentity`, `Core/Compat.lua:79-85`).
       Blizzard asks `C_Secrets.ShouldUnitIdentityBeSecret` for raid units too (GuildOS README `:87-89`).
    2. The key is `GetPlayerKey(name, realm)` from `UnitName`. If a raid unit gives the surname in the second slot
       (as `UnitFullName("player")` does, `Core/Compat.lua:154-162`), Forever drops it as a "realm" and the key
       becomes `"First-<realm>"`. Then the member matches no roster key, and `IsGuildRaid` (which compares the
       roster's short name with the key's) can even count the night as not a guild raid.
  - Neither has been seen in a raid yet (raids open 2026-12-09).
  - So "came" should be read with `Compat.GroupRoster` / `Compat.InGroup` at **Close the night**: they are
    surname-safe and keep a first-name fallback. Use the tracker's players only where they match.
  - Add both checks to the Organisation round of `docs/dev/INGAME_TESTS.md`.

## Section 4 of the instructions, checked

| # | Verdict |
|---|---|
| 1 | **Confirmed.** `features.raids.subs` needs no patch (it is a plain table; item 1). `SUBTABS` does. `OFF_BY_DEFAULT` holds while `settings.modules.raids == nil` (`Core/Core.lua:1356`). A player who switched Raids off keeps it off after O2. |
| 2 | **Confirmed, with additions.** Calendar signatures as stated (`Calendar.lua:482, 1013, 999, 1068, 393`), domain `event`, member action `rsvp` (`SyncService.lua:81`), plus `RANKED_ACTIONS` for event creators below officer (`:89-91`). **The calendar has no catch-up** (item 5). `Readiness.FOREVER_RAIDS` as stated (`Readiness.lua:21-25`; `opensAt` = 2026-12-09 00:00 UTC). `prefRoles` is also set in Settings and onboarding (item 6). **CompanionImport's invites need the companion on** (item 7). |
| 3 | **Confirmed.** Also: the record is keyed by the envelope's sender (`CommSystem.lua:566-571`). A broadcast older than the stored one is dropped whole. A field left out never clears the stored one. Nothing is validated or capped. |
| 4 | **Confirmed.** `ANSWER_GAP = 120` (`CommSystem.lua:598`), `NOW_GAP = 15`. A held request is answered at the end of the gap, not dropped (`:608-621`). |
| 5 | **Confirmed.** Officer writes are accepted only over GUILD (`SyncService.lua:304-309`). Officer = rank index ≤ `officerMaxRank` (`Core/Core.lua:1088-1094, 1238`). |
| 6 | **Confirmed.** On Forever `avgIlvl` is `CalculateAvgIlvl` over equipped slots (`DataCollector.lua:96`). |
| 7 | **Confirmed.** Invites, chat lines and calendar writes need a click on Forever (`Compat.NeedsClick`, `Core/Compat.lua:2240-2247`). |

## What O2 will trip over

1. **Taking `raids` out of `OFF_BY_DEFAULT`** turns on Sessions, Raiders, Cores, Audit, Raid Tools and the Core
   Sign-up button for everyone. The hide list (item 6) must ship in the same release. `PackTweaks.DESC.raids`
   ("Off by default", `PackTweaks.lua:27`) needs new text.
2. **Section 8 B needs an "ask" that O3 builds.** O2 includes the officers' relay, but `want`/`digest` are O3.
   - For O2: officers send `relay` from their `_Answer` wrap, at most every 10 min, with only the sign-ups changed in
     the last 3 days. Members ignore `relay` until O3. Plus `seen` once a minute.
   - Relays go over GUILD: Forever has no officer addon channel. Every member's client receives the bytes (about
     30 bytes per sign-up), but the panel shows only one's own.
3. The receiver checks level against the **roster**. While `WholeRoster()` is nil, use the broadcast's own `level`,
   and check again when the roster arrives.
4. `at`/`ok` must be `GetServerTime()`. The member record's `lastUpdate` is the PC clock.
5. Withdrawing sends `off = true` (a `nil` never reaches 0.8.0 or our merge).
6. The patch changes `tools/rebrand-hub.py`, as does the loot plan. Run one session at a time (instructions section
   0). After adding hub-extra files, `git add` them before trusting `addon/tests/test_hub.py`: the hub checks see
   tracked files only.
7. Anchors were checked against the generated file. Run `tools/rebrand-hub.py` once to see "expected its anchor
   once" pass against the renamed upstream.
8. The "Received by …" line needs the member's client to hear `seen`. A member who logs out right after saving
   sees "Not received yet" until the next login, and the officers' `seen` from the next login gets there only if an
   officer is online.

**Where `Org.lua` plugs in for O2:**
- **Files.** `addon/hub-extra/Org.lua` and `OrgPanel.lua` go into `EXTRAS` after `ServerClock.lua` and before the
  item catalogue lines (`tools/rebrand-hub.py:1054-1055`). `Org.lua` loads first.
- **At load, `Org.lua` does this:**
  1. `AmazingHub.Org = Org`.
  2. `SyncService.OFFICER_DOMAINS.org = true` and `SyncService.MEMBER_ACTIONS.org = { answer = true, want = true }`.
  3. `SyncService:On("org", Org.OnSync)`, handling `relay` and `seen` in O2.
  4. Wrap `DataCollector:GetBroadcastData` (adds `org`) and `DataCollector:StoreReceivedData` (takes `org` out,
     checks it, stores it in `db.org.signups[key] = { rec, src = "own" | "relay", by, got }`).
  5. Wrap `CommSystem:_Answer` (relay, later the digest).
  6. Define `AmazingHub.RaidSubsHidden`.
  7. Put `"organisation"` first in `UI:GetFeature("raids").subs` and drop the hidden keys.
  8. Remove `raids` from `AmazingHub.OFF_BY_DEFAULT`. `PackTweaks.lua` sets it; `Org.lua` loads later, so do it
     there, or better, edit `PackTweaks.lua` itself.
- `db.org` is created lazily the first time it is used, since `AmazingHub.db` exists only after `ResolveGuildDB`.
- `Save` sets `db.org.mine`, calls `AmazingHub:SetMyRoles` (item 6) and `CommSystem:BroadcastMyData(true)`.
- **`OrgPanel.lua`** defines `AmazingHub:CreateOrgPanel(panel, mainFrame)` (called by the patch) and draws
  **My sign-up**. Below level 58 it shows the one line from section 9.
- **Tests.** Pure functions (`Org.Validate`, `Org.Merge`, `Org.ApplyDates`, `Org.IsStale`) run under lupa like
  `hub_settings.lua`.

## Questions for the admin

1. **One sign-up per player, for one character** (alts later). The hub's saved data is shared by all characters of a
   Windows account in the guild, so this holds on one PC account. Two WoW accounts of one person are two players
   unless an officer links the characters as alts. OK?
2. **Seated only at level 60.** Signing up at 58 or 59 is for planning only, with the reason "not level 60 yet". OK?
3. **A sign-up counts while confirmed in the last 21 days and the character was seen online in the last 14.** "Seen"
   = the later of the addon's last data and the game's last login. OK?
4. **The class rule (at least six classes) applies to 10s only.** OK?
5. **Item 6:** hide Cores, Raiders and the Core Sign-up button in the pack; keep Sessions, Audit and Raid Tools; the
   data stays; officers can show them again in the Organisation settings (after a /reload). And: Org writes the
   sign-up's roles into the hub's "my roles", so the roster's Roles column matches. OK?
6. Sign-ups travel over the guild channel (Forever has no officer channel): every member's addon receives the bytes,
   but only officers see the list. OK?
