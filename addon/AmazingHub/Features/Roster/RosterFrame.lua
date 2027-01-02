-- Amazing Hub guard (addon/tests/test_hub_guard.py checks it): chat leaves only to the guild, group or a guild member.
local ChatFrame_SendTell = function(...) local f = AmazingHub.PackWhisperSendTell; if f then return f(...) end end
----------------------------------------------------------------------
-- Amazing Hub - Roster Frame
-- Premium guild roster UI with modern visual design
----------------------------------------------------------------------
local UI = AmazingHub.UI
-- Amazing Hub: file-local, so no other addon's globals of the same names clash with them
local CreateRosterRow, UpdateRosterRow, ShowRowTooltip
local C = AmazingHub.Colors
local L = AmazingHub.L

-- An officer note from the roster's right-click menu (issue #49). data = { key, name }: the
-- key is the roster's own, the one the member sheet reads notes by.
local function SaveOfficerNote(data, text)
    text = text and strtrim(text) or ""
    if not data or text == "" or not AmazingHub.OfficerNotes then return end
    if AmazingHub.OfficerNotes:AddNote(data.key, text) then
        AmazingHub:Print(L["Note added for "] .. data.name)
        AmazingHub:RefreshRosterUI()   -- the GOS NOTE column (#178)
    end
end

AmazingHub.Dialogs["AMAZINGHUB_OFFICER_NOTE"] = {
    text = L["Officer note for %s"],
    button1 = L["Save"], button2 = CANCEL,
    hasEditBox = true, maxLetters = 200,
    -- The box through Compat: WoW: Forever's popup has no `editBox`.
    OnShow = function(self)
        local box = AmazingHub.Compat.PopupEditBox(self)
        if box then box:SetText(""); box:SetFocus() end
    end,
    OnAccept = function(self, data)
        local box = AmazingHub.Compat.PopupEditBox(self)
        SaveOfficerNote(data, box and box:GetText())
    end,
    EditBoxOnEnterPressed = function(editBox, data)
        local dialog = editBox:GetParent()
        SaveOfficerNote(data or dialog.data, editBox:GetText())
        dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(editBox) editBox:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- The public note everybody sees, from the same menu (issue #162). data = { name, realm }; the
-- module writes it, and an empty box clears it. No text at all is a box that could not be read, not
-- an empty one: the member's note stays.
local function SavePublicNote(data, text)
    if not data or text == nil or not AmazingHub.NoteCommand then return end
    AmazingHub.NoteCommand:Set(data.name, data.realm, strtrim(text))
end

AmazingHub.Dialogs["AMAZINGHUB_PUBLIC_NOTE"] = {
    text = L["Note for %s, which everyone in the guild sees"],
    button1 = L["Save"], button2 = CANCEL,
    -- The game's cap on a public note. Letters here; the bytes are capped when it opens, below.
    hasEditBox = true, maxLetters = 31,
    -- The box is the popup's own and other dialogs share it: the byte cap leaves with this one.
    OnHide = function(self)
        local box = AmazingHub.Compat.PopupEditBox(self)
        if box then box:SetMaxBytes(0) end
    end,
    OnAccept = function(self, data)
        local box = AmazingHub.Compat.PopupEditBox(self)
        SavePublicNote(data, box and box:GetText())
    end,
    EditBoxOnEnterPressed = function(editBox, data)
        local dialog = editBox:GetParent()
        SavePublicNote(data or dialog.data, editBox:GetText())
        dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(editBox) editBox:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- Opens the public note's box with the note as it reads now, filled in after the popup is up: when
-- `data` reaches OnShow differs between clients, and the box should never open empty over a note.
local function ShowPublicNote(data)
    local dialog = AmazingHub:ShowDialog("AMAZINGHUB_PUBLIC_NOTE", data.name, nil, { name = data.name, realm = data.realm })
    local box = dialog and AmazingHub.Compat.PopupEditBox(dialog)
    if box then
        -- The write cuts at 31 bytes; a box that takes 31 letters would let an accented or Cyrillic
        -- note be cut short without a word. +1: the cap counts the terminator.
        box:SetMaxBytes(AmazingHub.NoteCommand.NOTE_MAX + 1)
        box:SetText(AmazingHub.NoteCommand:Current(data.name, data.realm))
        box:SetFocus()
        box:HighlightText()
    end
end

-- Returns -1 if a < b, 0 if equal, 1 if a > b (semver major.minor.patch)
local function CompareVersions(a, b)
    local function parts(v)
        local maj, min, pat = strsplit(".", v or "0")
        return tonumber(maj) or 0, tonumber(min) or 0, tonumber(pat) or 0
    end
    local a1, a2, a3 = parts(a)
    local b1, b2, b3 = parts(b)
    if a1 ~= b1 then return a1 < b1 and -1 or 1 end
    if a2 ~= b2 then return a2 < b2 and -1 or 1 end
    if a3 ~= b3 then return a3 < b3 and -1 or 1 end
    return 0
end

-- Every column the table can draw (issue #178). Which of them show, and in what order, is each
-- account's (Features/Roster/RosterColumns.lua); Member is always first.
--   label     the header; `name`, the line in the Columns panel
--   min       narrowest the column may be drawn
--   weight    share of any leftover width (0 = never grows past min)
--   align     of the header and the cell
--   asc       the first click sorts A to Z (otherwise highest first)
--   offered   whether this reader may show it here (nil = always)
--   value     (data, ctx) -> the sort value, filled into data.cols only for the columns shown or
--             sorted by; nil sorts last. The first eight draw themselves in UpdateRosterRow, the
--             rest through
--   text      (value, data) -> the cell's text and, optionally, its colour
--   num       the cell holds a number: IBM Plex Mono through the tableNum role (#363)
--   prepare   (ctx) once per refresh, before any value: an index where a per-row read would scan
-- Resolved per resize by UI:ResolveColumns (UI/Layout.lua): the rightmost shown column goes first
-- as the window narrows, and only Member is never dropped.
--
-- The former unlabelled 20px "status" column folded into `name`: the
-- online dot is drawn inside the name cell, so it is not something the
-- user can lose to a narrow window.
local DASH = "|cff666666-|r"
local function textOr(s) return (s and s ~= "") and s or nil end
local function officer() return AmazingHub:IsOfficer() end
local function enabled(feature) return AmazingHub:IsFeatureEnabled(feature) end
local ROLE_TINT = { TANK = C.blue, HEALER = C.green, DPS = C.red }
local ROLE_LETTER = { TANK = "T", HEALER = "H", DPS = "D" }
local ROLE_ORDER = { "TANK", "HEALER", "DPS" }
local function versionNumber(v)
    local a, b, c = strsplit(".", v or "")
    return (tonumber(a) or 0) * 1e6 + (tonumber(b) or 0) * 1e3 + (tonumber(c) or 0)
end

local COLUMNS = {
    { key = "name",        label = L["MEMBER"],      name = L["Member"],      min = 150, weight = 3, align = "LEFT", asc = true },
    { key = "level",       label = L["LVL"],         name = L["Level"],       min = 34,  weight = 0, align = "CENTER" },
    { key = "class",       label = L["CLASS"],       name = L["Class"],       min = 74,  weight = 1, align = "LEFT" },
    { key = "avgIlvl",     label = L["iLVL"],        name = L["Item level"],  min = 46,  weight = 0, align = "CENTER",
      value = function(d) return d.avgIlvl > 0 and d.avgIlvl or nil end },
    { key = "race",        label = L["RACE"],        name = L["Race"],        min = 70,  weight = 1, align = "LEFT",
      value = function(d) return textOr(d.race) end },
    { key = "lastSeen",    label = L["LAST SEEN"],   name = L["Last seen"],   min = 78,  weight = 1, align = "RIGHT",
      value = function(d) -- Amazing Hub: the later of the addon's data and the game's last login
          local t = math.max(d.lastUpdate, d.lastOnline or 0)
          return t > 0 and t or nil
      end },
    { key = "professions", label = L["PROFESSIONS"], name = L["Professions"], min = 160, weight = 2, align = "LEFT", asc = true,
      value = function(d)
          local names = {}
          for _, p in ipairs(d.professions or {}) do
              if p.isPrimary then names[#names + 1] = L[p.name] end
          end
          return textOr(table.concat(names, " "))
      end },
    { key = "zone",        label = L["ZONE"],        name = L["Zone"],        min = 120, weight = 2, align = "LEFT", asc = true,
      value = function(d) return d.isOnline and textOr(d.zone) or nil end },

    -- The game's own, for every member.
    { key = "note",        label = L["NOTE"],         name = L["Public note"],  min = 120, weight = 2, align = "LEFT", asc = true,
      value = function(d) return textOr(d.note) end,
      text = function(v) return v, C.silver end },
    { key = "officerNote", label = L["OFFICER NOTE"], name = L["Officer note"], min = 120, weight = 2, align = "LEFT", asc = true,
      offered = function() return AmazingHub.Compat.CanViewOfficerNote() end,
      value = function(d) return textOr(d.officerNote) end,
      text = function(v) return v, C.silver end },
    { key = "rank",        label = L["RANK"],         name = L["Rank"],         min = 80,  weight = 1, align = "LEFT", asc = true,
      value = function(d) return d.rankIndex end,
      text = function(_, d) return d.rank, C.silver end },
    -- The game's last login, so it answers for members without the addon too; Last seen is the
    -- addon's last snapshot of them.
    { key = "offline",     label = L["OFFLINE"],      name = L["Offline for"],  min = 84,  weight = 0, align = "RIGHT",
      offered = function() return AmazingHub.GuildManager ~= nil end,
      value = function(d)
          if d.isOnline then return 0 end
          return AmazingHub.GuildManager:GetDaysOffline(d.index)
      end,
      text = function(v, d)
          if d.isOnline then return L["|cff4CFF4CNow|r"] end
          return AmazingHub:TimeAgo(time() - math.floor(v * 86400)), C.silver
      end },

    -- What Amazing Hub syncs: only members who run it.
    { key = "spec",        label = L["SPEC"],         name = L["Spec"],         min = 90,  weight = 1, align = "LEFT", asc = true,
      offered = function() return AmazingHub.SpecChecker ~= nil end,
      -- By the tree, so a spec groups together; the points follow it, where a narrow cell cuts.
      -- The points ride on the row: a scroll redraws it without a refresh, after a sync may have
      -- taken the spec away.
      value = function(d)
          local m = AmazingHub.db.members[d.key]
          local spec = m and m.spec
          d.specPoints = spec and type(spec.points) == "table" and #spec.points > 0 and table.concat(spec.points, "/") or nil
          return spec and textOr(AmazingHub.SpecChecker:SpecName(spec)) or nil
      end,
      text = function(v, d)
          return d.specPoints and (v .. " " .. d.specPoints) or v, C.silver
      end },
    { key = "roles",       label = L["ROLES"],        name = L["Roles"],        min = 50,  weight = 0, align = "CENTER", asc = true,
      offered = function() return AmazingHub.RaiderRoster ~= nil end,
      value = function(d)
          local roles, s = AmazingHub.RaiderRoster:EffectiveRoles(d.key), ""
          for _, r in ipairs(ROLE_ORDER) do
              if roles[r] then s = s .. ROLE_LETTER[r] end
          end
          return textOr(s)
      end,
      text = function(v, d)
          if not d.isOnline then return v end   -- greyed like the rest of an offline row
          local out = ""
          for _, r in ipairs(ROLE_ORDER) do
              local t = ROLE_TINT[r]
              if v:find(ROLE_LETTER[r], 1, true) then out = out .. AmazingHub:ColorText(ROLE_LETTER[r], t.r, t.g, t.b) end
          end
          return out
      end },
    { key = "main",        label = L["MAIN"],         name = L["Main or alt"],  min = 90,  weight = 1, align = "LEFT", asc = true,
      offered = function() return AmazingHub.AltRoster ~= nil end,
      prepare = function(ctx)
          ctx.links = AmazingHub.db.altLinks or {}
          ctx.hasAlts = {}
          for _, main in pairs(ctx.links) do ctx.hasAlts[main] = true end
      end,
      value = function(d, ctx)
          local main = ctx.links[d.key]
          if main then return main:match("^([^-]+)") or main end
          return ctx.hasAlts[d.key] and L["Main"] or nil
      end,
      text = function(v) return v, C.silver end },
    -- The member's own (issue #428), the same on every character of the group; by the date in the year.
    { key = "birthday",    label = L["BIRTHDAY"],     name = L["Birthday"],     min = 64,  weight = 0, align = "CENTER", asc = true, num = true,
      offered = function() return AmazingHub.Birthdays ~= nil end,
      value = function(d)
          local b = AmazingHub.Birthdays:For(d.key)
          d.birthday = b
          return b and (b.month * 100 + b.day) or nil
      end,
      text = function(_, d) return AmazingHub.Birthdays:Text(d.birthday), C.silver end },
    { key = "version",     label = L["VERSION"],     name = L["Addon version"], min = 56, weight = 0, align = "CENTER", num = true,
      value = function(d) return d.addonVersion and versionNumber(d.addonVersion) or nil end,
      text = function(_, d)
          return d.addonVersion, CompareVersions(d.addonVersion, AmazingHub.VERSION) < 0 and C.red or C.silver
      end },
    { key = "enchants",    label = L["ENCHANTS"],     name = L["Missing enchants"], min = 84, weight = 0, align = "CENTER", num = true,
      offered = function() return AmazingHub.GearAudit ~= nil end,
      value = function(d) return d.gear and #AmazingHub.GearAudit:MissingEnchants(d.gear) or nil end,
      text = function(v) return v, v > 0 and C.red or C.green end },
    -- Retail (issue #187): the rating in the game's colour, then the keystone's level. By the rating.
    { key = "mplus",       label = L["M+"],           name = L["Mythic+ rating and keystone"], min = 70, weight = 0, align = "CENTER", num = true,
      offered = function() return AmazingHub.MythicPlus ~= nil end,
      value = function(d)
          d.keyLevel = AmazingHub.MythicPlus:KeyLevel(d.mplus)
          return AmazingHub.MythicPlus:Rating(d.mplus)
      end,
      text = function(v, d)
          local r, g, b = AmazingHub.Compat.RatingColor(v)
          local text = d.keyLevel and (v .. " |cff999999+" .. d.keyLevel .. "|r") or tostring(v)
          return text, r and { r = r, g = g, b = b } or C.text
      end },

    -- The modules'.
    { key = "attendance",  label = L["ATT."],         name = L["Attendance"],   min = 50,  weight = 0, align = "CENTER", num = true,
      offered = function() return AmazingHub.RaidTracker ~= nil and enabled("raidTracker") end,
      prepare = function(ctx) ctx.totals = {} end,
      value = function(d, ctx) return AmazingHub.RaidTracker:GetAttendance25ManPercent(d.key, nil, ctx.totals) end,
      text = function(v)
          if v == 0 then return DASH end
          return v .. "%", v >= 75 and C.green or (v >= 50 and C.warn or C.red)
      end },
    { key = "core",        label = L["CORE"],         name = L["Core"],         min = 90,  weight = 1, align = "LEFT", asc = true,
      offered = function() return AmazingHub.CoreManager ~= nil end,
      prepare = function(ctx)
          ctx.cores = {}
          for _, coreName in ipairs(AmazingHub.CoreManager:GetSortedNames()) do
              for key in pairs(AmazingHub.CoreManager:GetMembers(coreName)) do
                  local list = ctx.cores[key] or {}
                  list[#list + 1] = coreName
                  ctx.cores[key] = list
              end
          end
      end,
      value = function(d, ctx) return ctx.cores[d.key] and table.concat(ctx.cores[d.key], " / ") or nil end,
      text = function(v) return v, C.text end },
    { key = "dkp",         label = L["DKP"],          name = L["DKP"],          min = 50,  weight = 0, align = "CENTER", num = true,
      offered = function() return AmazingHub:LootSystemShowsDKP() end,
      value = function(d) return AmazingHub.Points:Get(d.key) end,
      text = function(v) return v, C.text end },
    { key = "loot",        label = L["LOOT"],         name = L["Loot received"], min = 46, weight = 0, align = "CENTER", num = true,
      offered = function() return AmazingHub.LootTracker ~= nil and enabled("lootTracker") end,
      prepare = function(ctx)
          ctx.loot = {}
          for _, e in ipairs(AmazingHub.db.lootHistory or {}) do
              if e.playerKey then ctx.loot[e.playerKey] = (ctx.loot[e.playerKey] or 0) + 1 end
          end
      end,
      value = function(d, ctx) return ctx.loot[d.key] or 0 end,
      text = function(v) return v, C.silver end },

    -- Officers only.
    { key = "trial",       label = L["TRIAL"],        name = L["Trial days left"], min = 64, weight = 0, align = "CENTER", num = true,
      offered = function() return AmazingHub.TrialTracker ~= nil and enabled("trialTracker") and officer() end,
      value = function(d) return AmazingHub.TrialTracker:GetDaysRemaining(d.key) end,
      text = function(v) return v .. "d", v > 14 and C.green or (v > 7 and C.warn or C.red) end },
    -- When the member's current passage started (issue #427, from the member history of #425): "~" when
    -- it is only when Amazing Hub saw them join.
    { key = "joined",      label = L["JOINED"],       name = L["Joined the guild"], min = 70, weight = 0, align = "RIGHT", num = true,
      offered = function() return AmazingHub.MemberHistory ~= nil and officer() end,
      value = function(d) return (AmazingHub.MemberHistory:JoinedAt(d.key)) end,
      text = function(v, d)
          local _, est = AmazingHub.MemberHistory:JoinedAt(d.key)
          return (est and "~" or "") .. AmazingHub:DateText(v, "/%y"), C.silver
      end },
    { key = "gosNote",     label = L["GOS NOTE"],     name = L["Amazing Hub officer note"], min = 140, weight = 2, align = "LEFT", asc = true,
      offered = function() return AmazingHub.OfficerNotes ~= nil and enabled("officerNotes") and officer() end,
      value = function(d)
          local newest = AmazingHub.OfficerNotes:GetNotes(d.key)[1]   -- AddNote inserts at the front
          return newest and textOr(newest.text) or nil
      end,
      text = function(v) return v, C.silver end },
}
local COLUMN_BY_KEY = {}
for _, c in ipairs(COLUMNS) do COLUMN_BY_KEY[c.key] = c end

-- Whether this reader may choose a column here. Member is not a choice.
local function offered(key)
    local c = COLUMN_BY_KEY[key]
    if not c or key == "name" then return false end
    return not c.offered or c.offered()
end

-- What UI:ResolveColumns lays out: Member, then the reader's columns, each worth one less than the
-- one on its left so the rightmost goes first. Also the keys in one string, to tell when it changed.
local function ChosenColumns()
    local spec = { { key = "name", min = COLUMN_BY_KEY.name.min, weight = COLUMN_BY_KEY.name.weight, priority = 100, required = true } }
    local keys = AmazingHub.RosterColumns:Visible(offered)
    for i, key in ipairs(keys) do
        local c = COLUMN_BY_KEY[key]
        spec[#spec + 1] = { key = key, min = c.min, weight = c.weight, priority = 100 - i }
    end
    return spec, table.concat(keys, ",")
end

-- KPI cards resolve through the same primitive, so they disappear in a
-- deliberate order instead of running off the right edge. Listed in
-- VISUAL order (ResolveColumns lays out in spec order); `priority` alone
-- decides who goes first, so the survivors never shuffle sideways.
local KPI_SPEC = {
    { key = "members", min = 96, weight = 1, priority = 100, required = true },
    { key = "players", min = 96, weight = 1, priority = 40 },
    { key = "online",  min = 96, weight = 1, priority = 95,  required = true },
    { key = "ilvl",    min = 96, weight = 1, priority = 90,  required = true },
    { key = "att",     min = 96, weight = 1, priority = 60 },
    { key = "addon",   min = 96, weight = 1, priority = 50 },
}

local ROW_HEIGHT = 24          -- the sketch's table row (#377)
local HEADER_HEIGHT = 36
local RAIL_WIDTH = 0            -- Amazing Hub: no left rail; rank and class are columns
local RAIL_DRAWN = 156          -- the rail is still built, hidden, at its own width
-- +16 over the original 66 so the "Players" card has room for its
-- "of N chars" sub-label under the usual caption; the other cards keep
-- their same anchors, just with a touch more breathing room below.
local KPI_BAND_HEIGHT = 82      -- KPI card band above the table
local COL_GAP = 10              -- space between two table columns
local ROW_INSET = 10            -- x of the first column inside a row
local SCROLL_GUTTER = 18        -- rows stop short of the scrollbar
-- Everything above the first row: KPI band, toolbar, column header, rule.
local TABLE_RESERVED = KPI_BAND_HEIGHT + 28 + HEADER_HEIGHT + 1
local KPI_GAP = 10
local KPI_MARGIN = 12
-- Global frame names must stay unique if a builder ever runs twice. The
-- first instance keeps the historical names so nothing that hardcodes them breaks.
local rosterInstances = 0
-- Every roster panel built, so a change of columns lays them all out again (#178).
local rosterPanels = {}
-- And the frame each one keeps its state on, so the member sheet closing clears every selection (#377).
local rosterHosts = {}

local function ClearSelection()
    for _, h in ipairs(rosterHosts) do
        if h.selectedKey then
            h.selectedKey = nil
            h:UpdateRows()
        end
    end
end

-- The invite field (#377): it left the window's footer for the Members bar. The host's
-- LayoutToolbar shows it to who may invite.
local function InviteField(parent)
    local holder = CreateFrame("Frame", nil, parent)
    local box = UI:CreateInput(holder, 130, 22, { max = 50, placeholder = L["Player name..."] })
    box:SetPoint("LEFT", 0, 0)
    local btn = UI:SetButtonVariant(UI:CreateButton(holder, L["Invite"], 64, 22), "primary")
    btn:SetPoint("LEFT", box, "RIGHT", 4, 0)

    local function invite()
        local target = strtrim(box:GetText() or "")
        if target == "" then
            AmazingHub:Print(L["Enter a player name to invite."])
            return
        end
        local function send()
            if AmazingHub.Compat.GuildInvite(target) then AmazingHub:Print(string.format(L["Guild invite sent to %s."], target)) end
        end
        -- The alliance has banned them: the officer reads why first (#408).
        local BL = AmazingHub.BanList
        if not (BL and BL.HoldInvite and BL:HoldInvite(target, send)) then send() end
        box:SetText("")
    end
    btn:SetScript("OnClick", function() invite(); box:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) invite(); self:ClearFocus() end)

    holder:SetSize(130 + 4 + btn:GetWidth(), 22)   -- the invite label may have grown its button (issue #28)
    holder.box, holder.button = box, btn
    return holder
end

----------------------------------------------------------------------
-- Re-apply loot-system-dependent visibility (the DKP and wishlist tabs)
-- without a reload. Called when the loot system changes.
----------------------------------------------------------------------
function AmazingHub:UpdateLootSystemUI()
    local f = self.RosterFrame
    if f then f:UpdateTabVisibility() end
end

----------------------------------------------------------------------
----------------------------------------------------------------------
-- Raid Hub: one sub-tab bar for the raid organisation's screens (Features/Raids/OrgPanel.lua) and, where an
-- officer switched them on, the original hub's Sessions, Raiders and Cores. One level since 2026-12-26 (admin):
-- Organisation had a bar of its own, and Audit and Raid Tools stood beside it.
----------------------------------------------------------------------
function AmazingHub:CreateRaidHubPanel(container, mainFrame)
    local SUB_H = 28       -- sub-tab bar height
    local SUB_MIN_W = 70   -- narrowest a sub-tab may be drawn
    local SUB_PAD = 20     -- label padding inside a sub-tab

    -- Anchored on the left only: UI:FlowBar reads GetWidth to wrap (as ManagementPanel).
    local subBar = CreateFrame("Frame", nil, container)
    subBar:SetPoint("TOPLEFT", 10, -8)
    subBar:SetSize(400, SUB_H)
    UI:StyleSubTabBar(subBar)

    -- Hung from the bar, so a bar wrapped onto two rows pushes the content down.
    local function MakeSubPanel()
        local p = CreateFrame("Frame", nil, container)
        p:SetPoint("TOPLEFT", subBar, "BOTTOMLEFT", 0, -UI.GAP)
        p:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -10, 0)
        p:Hide()
        return p
    end

    local orgPanel     = MakeSubPanel()
    -- The raid organisation's screens keep the whole width: they have their own small margin, and the sign-up needs it
    -- in the narrowest window.
    orgPanel:SetPoint("TOPLEFT", subBar, "BOTTOMLEFT", -10, -UI.GAP)
    orgPanel:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)
    local sessPanel    = MakeSubPanel()
    local raidersPanel = MakeSubPanel()
    local coresPanel   = MakeSubPanel()
    local wishPanel    = AmazingHub.CreateWishPanel and MakeSubPanel()   -- Amazing Hub (Features/Wishes/WishPanel.lua)
    if wishPanel then AmazingHub:SafeCall(AmazingHub.CreateWishPanel, AmazingHub, wishPanel) end

    -- Populate each sub-panel using the existing builders
    if AmazingHub.CreateOrgPanel then AmazingHub:SafeCall(AmazingHub.CreateOrgPanel, AmazingHub, orgPanel) end
    AmazingHub:CreateRaidsPanel(sessPanel, mainFrame)
    if AmazingHub.CreateRaiderPanel then AmazingHub:CreateRaiderPanel(raidersPanel, mainFrame) end
    AmazingHub:CreateCoresPanel(coresPanel)           -- new signature (no contentTop)

    -- `view`: one of the raid organisation's screens, all in orgPanel.
    local SUBTABS = {}
    for _, v in ipairs(orgPanel.viewList or {}) do
        SUBTABS[#SUBTABS + 1] = { key = v.key, label = v.label, panel = orgPanel, view = v, officerOnly = v.officers }
    end
    if wishPanel then table.insert(SUBTABS, math.min(3, #SUBTABS + 1), { key = "wishes", label = "Wishlists", panel = wishPanel }) end
    -- Sub-tabs the pack hides (Features/Raids/Org.lua; their data stays)
    local hide = (AmazingHub.RaidSubsHidden and AmazingHub.RaidSubsHidden()) or {}
    for _, st in ipairs({
        { key = "sessions",  label = L["Sessions"],   panel = sessPanel },
        { key = "raiders",   label = L["Raiders"],    panel = raidersPanel },
        { key = "cores",     label = L["Cores"],      panel = coresPanel, officerOnly = true },
    }) do
        if not hide[st.key] then SUBTABS[#SUBTABS + 1] = st end
    end
    for i = #SUBTABS, 1, -1 do if hide[SUBTABS[i].key] then table.remove(SUBTABS, i) end end   -- a guest: no wishlists

    local activeSubTab = nil

    local function mayOpen(st) return not st.officerOnly or AmazingHub:IsOfficer() end
    local function mark(key)
        activeSubTab = key
        for _, st in ipairs(SUBTABS) do st.button:SetActive(st.key == key) end
    end

    -- "organisation" was the tab the first five were under: links to it open the one of them that showed last.
    local function SetSubTab(key)
        if key == "organisation" then key = orgPanel.ActiveView and orgPanel.ActiveView() or nil end
        if key == "edit" then key = "planning" end
        -- An unknown, hidden or officers' key leaves the tab as it is: SelectSub is also reached by deep links.
        local def
        for _, st in ipairs(SUBTABS) do if st.key == key and mayOpen(st) then def = st end end
        if not def then return end
        for _, st in ipairs(SUBTABS) do if st.panel ~= def.panel then st.panel:Hide() end end
        mark(key)
        def.panel:Show()
        if def.view then orgPanel.SelectView(key) end
    end

    for _, st in ipairs(SUBTABS) do
        local btn = UI:CreateTab(subBar, st.label, SUB_MIN_W, true)
        btn:SetWidth(math.max(SUB_MIN_W, math.ceil(btn.label:GetStringWidth()) + SUB_PAD))
        btn.key = st.key
        btn:SetScript("OnClick", function() SetSubTab(st.key) end)
        st.button = btn
        if st.view then st.view.button = btn end   -- for the tour
    end
    function container.SubTab(key)   -- a sub-tab's { button, panel }, for the tour's lessons
        for _, st in ipairs(SUBTABS) do if st.key == key then return st end end
    end
    -- A screen opened from inside another one (Planning's Edit, the tour, the raid card).
    orgPanel.OnView = mark

    -- Core Sign-up (#377): it left the window's footer for the screen it belongs to, at the right of
    -- the sub-tab bar so every Raids sub-tab has it. Any member signs up, so no rank gate. Where the
    -- window is too narrow for it beside the tabs it stands down; /amazing signup still opens it.
    local signup = UI:CreateButton(subBar, L["Core Sign-up"], 110, 22)
    signup:SetPoint("RIGHT", subBar, "RIGHT", -UI.GAP, 0)
    signup:SetScript("OnClick", function()
        if AmazingHub.ShowCoreSignupFrame then AmazingHub:ShowCoreSignupFrame() end
    end)
    container.signupButton = signup

    -- The tabs this player has, side by side; an officer's come and go with the rank.
    local function layoutTabs()
        local shown, used = {}, 0
        for _, st in ipairs(SUBTABS) do
            st.button:SetShown(mayOpen(st))
            if mayOpen(st) then
                shown[#shown + 1] = st.button
                used = used + st.button:GetWidth() + 4
            end
        end
        UI:FlowBar(subBar, shown, { gap = 4, rowGap = 4, rowH = SUB_H })
        signup:SetShown(not hide.signup and used + UI.GAP + signup:GetWidth() + UI.GAP <= subBar:GetWidth())
    end
    UI:MakeResponsive(container, function(_, w)
        subBar:SetWidth(math.max(SUB_MIN_W, w - 20))
        layoutTabs()
    end)
    layoutTabs()

    local function openFirst()
        SetSubTab("organisation")
        if not activeSubTab and SUBTABS[1] then SetSubTab(SUBTABS[1].key) end
    end
    container:SetScript("OnShow", function()
        layoutTabs()
        for _, st in ipairs(SUBTABS) do
            if st.key == activeSubTab and not mayOpen(st) then activeSubTab = nil end   -- no officer any more
        end
        if not activeSubTab then openFirst() end
    end)
    openFirst()

    -- Exposed so the hub and /amazing can deep-link a sub-tab (same contract as CommunityPanel).
    container.SelectSub = SetSubTab
end

----------------------------------------------------------------------
-- Roster panel: KPI band + left rail + member table.
-- `parent` is the container to fill; `host` is the frame that owns the
-- roster's state and methods (the main window in expanded mode, the
-- floating window otherwise). Both containers expose the same
-- navigation interface, so nothing in here needs to know which it got.
----------------------------------------------------------------------
function AmazingHub:CreateRosterPanel(parent, host)
    host = host or parent
    rosterInstances = rosterInstances + 1
    local SFW = AmazingHub.StyleForever and AmazingHub.StyleForever.Wire -- Amazing Hub: a thin strip of tiles
    local thin = SFW ~= nil and SFW.On() == true
    local KPI_BAND_HEIGHT = thin and 52 or KPI_BAND_HEIGHT
    local uid = rosterInstances > 1 and tostring(rosterInstances) or ""
    rosterPanels[#rosterPanels + 1] = parent
    rosterHosts[#rosterHosts + 1] = host
    parent:HookScript("OnHide", function() AmazingHub:HideColumnsPanel() end)

    ----------------------------------------------------------------
    -- KPI band (summary cards across the top)
    ----------------------------------------------------------------
    local kpiBand = CreateFrame("Frame", nil, parent)
    kpiBand:SetPoint("TOPLEFT", 0, 0)
    kpiBand:SetPoint("TOPRIGHT", 0, 0)
    kpiBand:SetHeight(KPI_BAND_HEIGHT)

    host.kpiCards = {}

    -- subLabelText: optional; when given, the card gets a second, smaller
    -- caption line below the main label (e.g. "of 62 chars" under "Players").
    -- Returns the value FontString, and the sub-label FontString if requested.
    -- The card frame itself is filed under `key` so the layout pass can
    -- move and hide it; position and width come from ResolveColumns, not
    -- from here.
    local function MakeKpiCard(key, labelText, valueColor, subLabelText)
        local card = UI:CreatePanel(kpiBand)
        -- CreatePanel pins level to 1; raise it above the main window's
        -- backdrop (level ~10) so the card and its text are actually visible.
        card:SetFrameLevel((kpiBand:GetFrameLevel() or 1) + 1)
        card:SetHeight(KPI_BAND_HEIGHT - 16)
        card:SetBackdropColor(C.bg2.r, C.bg2.g, C.bg2.b, 0.95)
        host.kpiCards[key] = card

        local value = UI:CreateText(card, "—", 20, valueColor.r, valueColor.g, valueColor.b)
        -- The game's font sits higher in its box: on Forever the number touched the card's top
        -- edge at 7 (#148). The amazinghub look keeps its 7.
        if thin then -- Amazing Hub: the number at the left, its caption beside it
            AmazingHub:ApplyFont(value, 16)
            value:SetPoint("LEFT", 10, 0)
        else
            value:SetPoint("TOPLEFT", 12, AmazingHub.Style.current == "forever" and -10 or -7)
        end

        local lbl = UI:CreateText(card, labelText, 9, C.textDim.r, C.textDim.g, C.textDim.b)

        local sub
        if subLabelText ~= nil then
            -- Two-line caption: main label pushed up, sub-label takes the
            -- usual bottom-padding slot the single-line siblings use.
            if thin then lbl:SetPoint("LEFT", value, "RIGHT", 8, 6) else lbl:SetPoint("BOTTOMLEFT", 12, 22) end
            sub = UI:CreateText(card, subLabelText, 8, C.textDim.r, C.textDim.g, C.textDim.b)
            if thin then sub:SetPoint("LEFT", value, "RIGHT", 8, -6) else sub:SetPoint("BOTTOMLEFT", 12, 8) end
        else
            if thin then
                lbl:SetPoint("LEFT", value, "RIGHT", 8, 0)
                lbl:SetPoint("RIGHT", -4, 0)      -- two lines in a narrow card
                lbl:SetJustifyH("LEFT")
            else lbl:SetPoint("BOTTOMLEFT", 12, 8) end
        end

        return value, sub
    end

    host.kpiMembers = MakeKpiCard("members", L["MEMBERS"],        C.text)
    host.kpiPlayers, host.kpiPlayersSub =
                      MakeKpiCard("players", L["Players"],        C.text, "—")
    host.kpiOnline  = MakeKpiCard("online",  L["ONLINE"],         C.online)
    host.kpiIlvl    = MakeKpiCard("ilvl",    L["AVG iLVL"],       C.text)
    host.kpiAtt     = MakeKpiCard("att",     L["AVG ATTENDANCE"], C.text)
    host.kpiAddon   = MakeKpiCard("addon",   L["WITH AMAZING HUB"],  C.text)

    -- KPI band bottom separator
    local bandLine = UI:CreateSeparator(parent)
    bandLine:SetPoint("TOPLEFT", 0, -KPI_BAND_HEIGHT)
    bandLine:SetPoint("TOPRIGHT", 0, -KPI_BAND_HEIGHT)

    ----------------------------------------------------------------
    -- Left filter / segment rail
    ----------------------------------------------------------------
    local rail = CreateFrame("Frame", nil, parent)
    rail:SetPoint("TOPLEFT", 0, -KPI_BAND_HEIGHT)
    rail:SetPoint("BOTTOMLEFT", 0, 0)
    rail:SetWidth(RAIL_DRAWN)
    rail:Hide() -- Amazing Hub
    local railBg = rail:CreateTexture(nil, "BACKGROUND")
    railBg:SetAllPoints()
    railBg:SetTexture("Interface\\Buttons\\WHITE8x8")
    railBg:SetVertexColor(C.bg0.r, C.bg0.g, C.bg0.b, 0.55)
    local railDiv = rail:CreateTexture(nil, "ARTWORK")
    railDiv:SetTexture("Interface\\Buttons\\WHITE8x8")
    AmazingHub.UI:Hairline(railDiv, "Width")
    railDiv:SetPoint("TOPRIGHT", 0, 0)
    railDiv:SetPoint("BOTTOMRIGHT", 0, 0)
    railDiv:SetVertexColor(C.separator.r, C.separator.g, C.separator.b, C.separator.a)
    host.rail = rail

    ----------------------------------------------------------------
    -- Table area (toolbar + headers + rows) to the right of the rail
    ----------------------------------------------------------------
    local tableArea = CreateFrame("Frame", nil, parent)
    tableArea:SetPoint("TOPLEFT", RAIL_WIDTH, -KPI_BAND_HEIGHT)
    tableArea:SetPoint("BOTTOMRIGHT", 0, 0)

    -- Toolbar (search + filters) — the former stats bar, scoped to the table
    local statsBar = CreateFrame("Frame", nil, tableArea)
    statsBar:SetPoint("TOPLEFT", 0, 0)
    statsBar:SetPoint("TOPRIGHT", 0, 0)
    statsBar:SetHeight(28)

    local statsBg = statsBar:CreateTexture(nil, "BACKGROUND")
    statsBg:SetTexture("Interface\\Buttons\\WHITE8x8")
    statsBg:SetAllPoints()
    statsBg:SetVertexColor(C.headerBg.r, C.headerBg.g, C.headerBg.b, 1.0)

    -- Active-filter / result summary on the left of the toolbar
    local resultText = UI:CreateText(statsBar, "", 11, C.silver.r, C.silver.g, C.silver.b)
    resultText:SetJustifyH("LEFT")
    resultText:SetWordWrap(false)
    host.resultText = resultText

    -- Filter: Show offline toggle
    local offlineBtn = UI:CreateButton(statsBar, L["Show Offline"], 100, 22)
    offlineBtn.isToggled = true
    local function paintOffline(on)
        offlineBtn.isToggled = on
        if on then
            offlineBtn.label:SetText(L["Show Offline"])
            offlineBtn:SetBaseColor(C.bg2.r, C.bg2.g, C.bg2.b, 0.92)
        else
            offlineBtn.label:SetText(L["Online Only"])
            offlineBtn:SetBaseColor(C.online.r * 0.32, C.online.g * 0.32, C.online.b * 0.32, 0.85)
        end
    end
    offlineBtn:SetScript("OnClick", function(self)
        paintOffline(not self.isToggled)
        AmazingHub.db.settings.showOffline = self.isToggled
        host:RefreshRoster()
    end)
    if not AmazingHub.db.settings.showOffline then paintOffline(false) end   -- saved from the last session
    host.offlineBtn = offlineBtn

    -- Which columns, in what order (#178). A right click on the header opens the same panel.
    local columnsBtn = UI:CreateButton(statsBar, L["Columns"], 80, 22)
    columnsBtn:SetScript("OnClick", function(self) AmazingHub:ToggleColumnsPanel(self) end)

    -- Search box: the shared field (#371). Its placeholder, its gold border while typing and its
    -- Escape are the component's; the filter hooks the text.
    local searchBox = UI:CreateInput(statsBar, 160, 22, { max = 30, placeholder = "Search members" })
    searchBox:HookScript("OnTextChanged", function(self)
        host.searchFilter = self:GetText()
        host:RefreshRoster()
    end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    host.searchBox = searchBox

    -- The guild's make-up by class, level, rank and zone (`/amazing analytics`): every command has a
    -- way in here too (#137).
    local analyticsBtn = UI:CreateButton(statsBar, L["Analytics"], 90, 22)
    analyticsBtn:SetScript("OnClick", function()
        if AmazingHub.GuildAnalytics then AmazingHub.GuildAnalytics:Show() end
    end)

    local invite = InviteField(statsBar)
    host.inviteField = invite

    -- The toolbar left to right, placed by width as the table's columns are (#377): the summary
    -- takes what is left over, and a narrow bar drops the summary first, then Columns (a right click
    -- on the header opens it too), Analytics, the invite field and the search box. Show Offline always
    -- stays. The invite field is only for who may invite: Anniversary only (#256), at a rank that
    -- invites; read again on every refresh.
    -- Amazing Hub: Reset, back to the whole list in its default order: no rank, no class, no search, the
    -- default sort (H35). Always there; with nothing to reset a click changes nothing.
    local resetBtn = UI:CreateButton(statsBar, "Reset", 64, 22)
    local function filtered()
        local s = AmazingHub.db.settings
        return (host.segment or "all") ~= "all" or host.classFilter ~= nil or (host.searchFilter or "") ~= ""
            or (s.sortBy ~= nil and (s.sortBy ~= "level" or s.sortAsc == true))
    end
    resetBtn:SetScript("OnClick", function()
        if not filtered() then return end
        local s = AmazingHub.db.settings
        s.sortBy, s.sortAsc = nil, nil
        host.classFilter, host.segment = nil, "all"
        if host.UpdateRailActive then host:UpdateRailActive() end
        if searchBox:GetText() ~= "" then searchBox:SetText("") end
        searchBox:ClearFocus()
        host:RefreshRoster()
    end)
    host.resetButton = resetBtn
    local TOOLBAR_PAD, TOOLBAR_GAP = 12, 10
    local TOOLBAR = {
        { key = "result",    frame = resultText,   priority = 20, weight = 1, min = 60 },
        { key = "analytics", frame = analyticsBtn, priority = 50 },
        { key = "reset",     frame = resetBtn,     priority = 95 }, -- Amazing Hub
        { key = "search",    frame = searchBox,    priority = 90 },
        { key = "columns",   frame = columnsBtn,   priority = 30 },
        { key = "offline",   frame = offlineBtn,   priority = 100, required = true },
        { key = "invite",    frame = invite,       priority = 70, invite = true },
    }
    function host:LayoutToolbar(w)
        w = w or self.toolbarW
        if not w then return end   -- laid out on the first resize pass
        self.toolbarW = w
        local spec, items = {}, {}
        for _, item in ipairs(TOOLBAR) do
            if (not item.invite or AmazingHub.Compat.AddonMayInvite()) and (not item.active or item.active()) then
                items[#items + 1] = item
                spec[#spec + 1] = { key = item.key, min = item.min or item.frame:GetWidth(), weight = item.weight or 0,
                                    priority = item.priority, required = item.required }
            else
                item.frame:Hide()
            end
        end
        -- Each field shown or not, never hidden and shown again: this runs on every keystroke in the
        -- search and every roster update, and a hidden EditBox loses the keyboard (#377).
        for i, col in ipairs(UI:ResolveColumns(spec, w - 2 * TOOLBAR_PAD, TOOLBAR_GAP)) do
            local item = items[i]
            item.frame:SetShown(col.shown)
            if col.shown then
                item.frame:ClearAllPoints()
                item.frame:SetPoint("LEFT", statsBar, "LEFT", TOOLBAR_PAD + col.x, 0)
                if item.weight then item.frame:SetWidth(col.w) end
            end
        end
    end

    -- Column Headers
    local headerFrame = CreateFrame("Frame", nil, tableArea)
    headerFrame:SetPoint("TOPLEFT", 0, -28)
    headerFrame:SetPoint("TOPRIGHT", 0, -28)
    headerFrame:SetHeight(HEADER_HEIGHT)

    local headerBg = headerFrame:CreateTexture(nil, "BACKGROUND")
    headerBg:SetTexture("Interface\\Buttons\\WHITE8x8")
    headerBg:SetAllPoints()
    headerBg:SetVertexColor(C.headerBg.r, C.headerBg.g, C.headerBg.b, 1.0)

    -- A right click anywhere on the header opens the Columns panel, between the labels too.
    headerFrame:EnableMouse(true)
    headerFrame:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then AmazingHub:ToggleColumnsPanel(self) end
    end)

    -- Header buttons are built once, one per column there is, and placed or hidden by the layout
    -- pass; x and width come from ResolveColumns, never from a constant.
    host.headerButtons = {}
    for _, col in ipairs(COLUMNS) do
        do
            local btn = CreateFrame("Button", nil, headerFrame)
            btn:SetHeight(HEADER_HEIGHT)
            btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

            local text = UI:CreateHeaderText(btn, col.label, 10)
            if col.align == "CENTER" then
                text:SetPoint("CENTER")
            elseif col.align == "RIGHT" then
                text:SetPoint("RIGHT")
            else
                text:SetPoint("LEFT")
            end
            btn.text = text

            -- Sort indicator
            local sortArrow = btn:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(sortArrow, 10)
            sortArrow:SetPoint("LEFT", text, "RIGHT", 3, 0)
            sortArrow:SetTextColor(C.text.r, C.text.g, C.text.b)
            sortArrow:Hide()
            btn.sortArrow = sortArrow

            btn:SetScript("OnClick", function(self, button)
                if button == "RightButton" then
                    AmazingHub:ToggleColumnsPanel(self)
                    return
                end
                local db = AmazingHub.db.settings
                if db.sortBy == col.key then
                    db.sortAsc = not db.sortAsc
                else
                    db.sortBy = col.key
                    db.sortAsc = col.asc or false
                end
                host:RefreshRoster()
            end)

            btn:SetScript("OnEnter", function(self)
                self.text:SetTextColor(C.white.r, C.white.g, C.white.b)
            end)
            btn:SetScript("OnLeave", function(self)
                self.text:SetTextColor(C.label.r, C.label.g, C.label.b)
            end)

            host.headerButtons[col.key] = btn
        end
    end

    -- Header bottom line
    local headerLine = UI:CreateSeparator(tableArea)
    headerLine:SetPoint("TOPLEFT", 0, -(28 + HEADER_HEIGHT))
    headerLine:SetPoint("TOPRIGHT", 0, -(28 + HEADER_HEIGHT))

    -- Scroll Frame for roster rows
    local rosterContainer = CreateFrame("Frame", "AmazingHubRosterContainer" .. uid, tableArea)
    rosterContainer:SetPoint("TOPLEFT", 1, -(28 + HEADER_HEIGHT + 1))
    rosterContainer:SetPoint("BOTTOMRIGHT", -1, 0)

    local scrollFrame = CreateFrame("ScrollFrame", "AmazingHubRosterScroll" .. uid, rosterContainer, "FauxScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 0, 0)
    scrollFrame:SetPoint("BOTTOMRIGHT", 0, 0)
    UI:SkinScrollBar(scrollFrame, "AmazingHubRosterScroll" .. uid)

    host.scrollFrame = scrollFrame
    host.rows = {}
    host.visibleRows = 0

    -- Rows are pooled and grown on demand: how many exist depends on how
    -- tall the window is right now, which changes while the grip is dragged.
    -- A row is created once and reused for the rest of the session.
    host.AcquireRows = function(n)
        for i = #host.rows + 1, n do
            local row = CreateRosterRow(rosterContainer, i, uid, host)
            if host.colLayout then row:ApplyColumns(host.colLayout) end
            host.rows[i] = row
        end
        for i = 1, #host.rows do
            host.rows[i]:SetShown(i <= n)
        end
        host.visibleRows = n
    end

    scrollFrame:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, function()
            host:UpdateRows()
        end)
    end)

    ----------------------------------------------------------------
    -- RAIL CONTENT: segments + dynamic guild ranks + class chips
    ----------------------------------------------------------------
    local WHITE = "Interface\\Buttons\\WHITE8x8"
    local RAIL_PAD = 8
    local RAIL_BTN_W = RAIL_DRAWN - RAIL_PAD * 2 - 2

    host.segment = "all"     -- "all" | "online" | "rank:<index>"
    host.classFilter = nil   -- classFile or nil
    host.segBtns = {}
    host.rankBtns = {}       -- pooled, laid out in UpdateRail
    host.classChips = {}

    local function RailSectionHeader(text, yOff)
        local fs = UI:CreateHeaderText(rail, text)
        fs:SetPoint("TOPLEFT", RAIL_PAD + 2, yOff)
        return fs
    end

    -- Full-width rail button with a label and a right-aligned count
    local function CreateRailButton()
        local b = CreateFrame("Button", nil, rail, "BackdropTemplate")
        b:SetSize(RAIL_BTN_W, 24)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = AmazingHub.UI:Edge(b) })
        b:SetBackdropColor(C.bg1.r, C.bg1.g, C.bg1.b, 0.0)
        b:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, 0.0)

        local lbl = UI:CreateText(b, "", 11, C.silver.r, C.silver.g, C.silver.b)
        lbl:SetPoint("LEFT", 9, 0)
        lbl:SetWidth(RAIL_BTN_W - 44)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        b.label = lbl

        local cnt = UI:CreateText(b, "", 10, C.textDim.r, C.textDim.g, C.textDim.b)
        cnt:SetPoint("RIGHT", -9, 0)
        b.count = cnt

        function b:SetActive(active)
            self.active = active
            if active then
                self:SetBackdropColor(C.accent.r * 0.30, C.accent.g * 0.30, C.accent.b * 0.30, 0.95)
                self:SetBackdropBorderColor(C.accent.r, C.accent.g, C.accent.b, 0.7)
                self.label:SetTextColor(C.gold.r, C.gold.g, C.gold.b)
            else
                self:SetBackdropColor(C.bg1.r, C.bg1.g, C.bg1.b, 0.0)
                self:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, 0.0)
                self.label:SetTextColor(C.silver.r, C.silver.g, C.silver.b)
            end
        end
        b:SetScript("OnEnter", function(self)
            if not self.active then self:SetBackdropColor(C.bg2.r, C.bg2.g, C.bg2.b, 0.9) end
        end)
        b:SetScript("OnLeave", function(self)
            if not self.active then self:SetBackdropColor(C.bg1.r, C.bg1.g, C.bg1.b, 0.0) end
        end)
        return b
    end

    -- VISÃO
    RailSectionHeader(L["VIEW"], -10)
    local segAll = CreateRailButton()
    segAll:SetPoint("TOPLEFT", RAIL_PAD, -26)
    segAll.label:SetText(L["All"])
    segAll:SetScript("OnClick", function() host:SetSegment("all") end)
    host.segBtns.all = segAll

    local segOnline = CreateRailButton()
    segOnline:SetPoint("TOPLEFT", RAIL_PAD, -52)
    segOnline.label:SetText(L["Online"])
    segOnline:SetScript("OnClick", function() host:SetSegment("online") end)
    host.segBtns.online = segOnline

    -- RANKS (dynamic — populated from the guild's actual ranks in UpdateRail)
    RailSectionHeader(L["RANKS"], -86)
    local RANK_TOP, RANK_H = -106, 26

    -- CLASSES (fixed chips, anchored to the bottom of the rail, growing upward)
    local CLASS_ORDER = AmazingHub.Client.classes   -- thirteen on retail
    local CHIP_GAP = 6
    local CHIP_H = 22
    -- Five rows under the rank list: two chips to a row, three for retail's thirteen classes.
    local GRID = UI:ChipGrid(#CLASS_ORDER, RAIL_BTN_W, CHIP_GAP, 5)
    local CHIP_W = GRID.w

    local function CreateClassChip(classFile)
        local chip = CreateFrame("Button", nil, rail, "BackdropTemplate")
        chip:SetSize(CHIP_W, CHIP_H)
        chip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = AmazingHub.UI:Edge(chip) })
        chip:SetBackdropColor(C.bg1.r, C.bg1.g, C.bg1.b, 0.5)
        chip:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, 0.0)

        local icon = chip:CreateTexture(nil, "ARTWORK")
        icon:SetSize(15, 15)
        icon:SetPoint("LEFT", 5, 0)
        icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes")
        if CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile] then
            icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[classFile]))
        end
        chip.icon = icon

        local cnt = UI:CreateText(chip, "0", 10, C.textDim.r, C.textDim.g, C.textDim.b)
        cnt:SetPoint("RIGHT", -6, 0)
        chip.count = cnt

        local cc = AmazingHub.ClassColors[classFile] or C.silver
        function chip:SetActive(active)
            self.active = active
            if active then
                self:SetBackdropColor(cc.r * 0.30, cc.g * 0.30, cc.b * 0.30, 0.95)
                self:SetBackdropBorderColor(cc.r, cc.g, cc.b, 0.85)
                self.count:SetTextColor(C.white.r, C.white.g, C.white.b)
            else
                self:SetBackdropColor(C.bg1.r, C.bg1.g, C.bg1.b, 0.5)
                self:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, 0.0)
                self.count:SetTextColor(C.textDim.r, C.textDim.g, C.textDim.b)
            end
        end
        chip:SetScript("OnEnter", function(self)
            if not self.active then self:SetBackdropBorderColor(cc.r, cc.g, cc.b, 0.5) end
        end)
        chip:SetScript("OnLeave", function(self)
            if not self.active then self:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, 0.0) end
        end)
        chip:SetScript("OnClick", function() host:SetClassFilter(classFile) end)
        return chip
    end

    local CHIP_ROW_H = CHIP_H + 4
    for idx, classFile in ipairs(CLASS_ORDER) do
        local chip = CreateClassChip(classFile)
        local col, rowI = GRID:Cell(idx)
        local x = RAIL_PAD + col * (CHIP_W + CHIP_GAP)
        local y = 10 + (GRID.rows - 1 - rowI) * CHIP_ROW_H   -- bottom-up; row 0 highest
        chip:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", x, y)
        host.classChips[classFile] = chip
    end
    local classHeader = UI:CreateHeaderText(rail, L["CLASSES"])
    classHeader:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", RAIL_PAD + 2, 10 + GRID.rows * CHIP_ROW_H + 2)

    function host:UpdateRailActive()
        self.segBtns.all:SetActive(self.segment == "all")
        self.segBtns.online:SetActive(self.segment == "online")
        for _, b in ipairs(self.rankBtns) do
            b:SetActive(self.segment == ("rank:" .. tostring(b.rankIndex)))
        end
        for classFile, chip in pairs(self.classChips) do
            chip:SetActive(self.classFilter == classFile)
        end
    end

    function host:UpdateRail()
        local total, online = 0, 0
        local rankCount, rankName = {}, {}
        local classCount = {}
        local n = GetNumGuildMembers()
        for i = 1, n do
            local name, rName, rIdx, _, _, _, _, _, isOnline, _, classFile = GetGuildRosterInfo(i)
            if name then
                total = total + 1
                if isOnline then online = online + 1 end
                if rIdx then
                    rankCount[rIdx] = (rankCount[rIdx] or 0) + 1
                    rankName[rIdx] = rName
                end
                if classFile and classFile ~= "" then
                    classCount[classFile] = (classCount[classFile] or 0) + 1
                end
            end
        end

        self.segBtns.all.count:SetText(total)
        self.segBtns.online.count:SetText(online)

        -- Lay out one button per populated rank, sorted by rank index
        local indices = {}
        for idx in pairs(rankCount) do indices[#indices + 1] = idx end
        table.sort(indices)
        for slot, idx in ipairs(indices) do
            local b = self.rankBtns[slot]
            if not b then
                b = CreateRailButton()
                b:SetPoint("TOPLEFT", RAIL_PAD, RANK_TOP - (slot - 1) * RANK_H)
                self.rankBtns[slot] = b
            end
            b.rankIndex = idx
            b.label:SetText(rankName[idx] or string.format(L["Rank %d"], idx))
            b.count:SetText(rankCount[idx] or 0)
            b:SetScript("OnClick", function() host:SetSegment("rank:" .. idx) end)
            b:Show()
        end
        for slot = #indices + 1, #self.rankBtns do
            self.rankBtns[slot]:Hide()
        end

        for classFile, chip in pairs(self.classChips) do
            local c = classCount[classFile] or 0
            chip.count:SetText(c)
            chip:SetAlpha(c == 0 and 0.35 or 1)
        end

        self:UpdateRailActive()
    end

    function host:GetSegmentLabel()
        if self.segment == "online" then
            return L["Online"]
        elseif type(self.segment) == "string" and self.segment:find("^rank:") then
            local ri = tonumber(self.segment:match("^rank:(%d+)"))
            for _, b in ipairs(self.rankBtns) do
                if b.rankIndex == ri then return b.label:GetText() or L["Rank"] end
            end
            return L["Rank"]
        end
        return L["All"]
    end

    function host:SetSegment(id)
        self.segment = id
        self:UpdateRailActive()
        self:RefreshRoster()
    end

    function host:SetClassFilter(classFile)
        -- Toggle: clicking the active class clears it. NOTE: do not use the
        -- "cond and nil or x" idiom here — `and nil` short-circuits so it can
        -- never return nil, which made the filter impossible to clear.
        if self.classFilter == classFile then
            self.classFilter = nil
        else
            self.classFilter = classFile
        end
        self:UpdateRailActive()
        self:RefreshRoster()
    end

    ----------------------------------------------------------------
    -- Data & Methods
    ----------------------------------------------------------------
    host.sortedMembers = {}
    host.searchFilter = ""

    function host:RefreshRoster()
        -- What this reader may see changes under an open window (the loot system, a feature, the
        -- officer rank): the table is laid out again when it would choose other columns now (#178).
        if self.colSig and select(2, ChosenColumns()) ~= self.colSig then
            UI:Relayout(parent)
            AmazingHub:RefreshColumnsPanel()
        end
        self:LayoutToolbar()   -- who may invite can change under an open window (#377)
        self:BuildMemberList()
        self:UpdateSortIndicators()
        self:UpdateRows()
        self:UpdateStats()
    end

    -- The selected row is the member whose sheet a click opened (#377), and the mark goes when the
    -- sheet closes. Hooked once, on the sheet Features/Roster/MemberDetail.lua builds on its first show.
    function host:SelectMember(key)
        self.selectedKey = key
        local sheet = AmazingHub.DetailFrame
        if sheet and not sheet.__rosterSelection then
            sheet.__rosterSelection = true
            sheet:HookScript("OnHide", ClearSelection)
        end
        self:UpdateRows()
    end

    function host:BuildMemberList()
        -- Reuse the existing table to avoid allocating a new one on every refresh.
        wipe(self.sortedMembers)
        local members = self.sortedMembers
        local showOffline = AmazingHub.db.settings.showOffline
        local filter = self.searchFilter and strlower(strtrim(self.searchFilter)) or ""
        local levelMatch = (filter ~= "" and AmazingHub.LevelQuery) and AmazingHub.LevelQuery:Parse(filter) or nil

        -- Only the values a cell draws, and the one sorted by, are worth reading (#178).
        local sortBy = AmazingHub.db.settings.sortBy or "level"
        local wanted, ctx, sortCol = {}, {}, nil
        for _, col in ipairs(COLUMNS) do
            if col.value and ((col.text and self.colKeys and self.colKeys[col.key]) or (col.key == sortBy and offered(col.key))) then
                wanted[#wanted + 1] = col
                if col.prepare then col.prepare(ctx) end
                if col.key == sortBy then sortCol = col end
            end
        end

        -- The hover card's index (issue #427): every member, shown or not, so the card names an alt
        -- in its class colour without walking the roster on each hover.
        local tipIndex = AmazingHub.RosterCard and AmazingHub.RosterCard.NewIndex(AmazingHub.db.altLinks)
        self.tipIndex = tipIndex

        -- Get guild roster info
        local numMembers = GetNumGuildMembers()
        for i = 1, numMembers do
            local name, rankName, rankIndex, level, classLoc, zone, note,
                  officerNote, isOnline, status, classFile = GetGuildRosterInfo(i)

            if name then
                -- Strip realm from name for display
                local displayName = name:match("^([^-]+)") or name
                local realm = name:match("-(.+)$") or GetRealmName()
                local key = AmazingHub:GetPlayerKey(displayName, realm)
                if tipIndex then AmazingHub.RosterCard.IndexRow(tipIndex, key, displayName, classFile, isOnline) end

                -- Apply filters
                local passFilter = true
                if not showOffline and not isOnline then
                    passFilter = false
                end
                if filter ~= "" then
                    if levelMatch then
                        if not levelMatch(level or 0) then passFilter = false end
                    else
                        local searchTarget = strlower(displayName .. " " .. (classLoc or "") .. " " .. (zone or "") .. " " .. (rankName or ""))
                        if not searchTarget:find(filter, 1, true) then
                            passFilter = false
                        end
                    end
                end

                -- Rail segment filter (Todos / Online / by rank)
                local seg = self.segment
                if seg == "online" then
                    if not isOnline then passFilter = false end
                elseif type(seg) == "string" and seg:find("^rank:") then
                    local ri = tonumber(seg:match("^rank:(%d+)"))
                    if ri and rankIndex ~= ri then passFilter = false end
                end

                -- Rail class filter
                if self.classFilter and classFile ~= self.classFilter then
                    passFilter = false
                end

                if passFilter then
                    -- Merge with stored addon data
                    local addonData = AmazingHub.db.members[key] or {}

                    local entry = {
                        index = i,
                        key = key,
                        name = displayName,
                        fullName = name,
                        realm = realm,
                        rank = rankName,
                        rankIndex = rankIndex,
                        level = level or 0,
                        class = classFile or "",
                        classDisplay = classLoc or "",
                        zone = zone or "",
                        note = note or "",
                        officerNote = officerNote or "",
                        isOnline = isOnline,
                        status = status or "",
                        -- Addon data
                        avgIlvl = addonData.avgIlvl or 0,
                        gear = addonData.gear,
                        -- On WoW: Forever a member without the addon (or on a version that sends none)
                        -- still has the professions the guild roster names (issue #31).
                        professions = addonData.professions
                            or (AmazingHub.Professions and AmazingHub.Professions:LegacyList(key)),
                        attunements = addonData.attunements,
                        stats = addonData.stats,
                        mplus = addonData.mplus,   -- retail (issue #187)
                        vault = addonData.vault,
                        race = addonData.race or "",
                        lastUpdate = addonData.lastUpdate or 0,
                        lastSync = addonData.lastSync or 0,
                        lastOnline = (not isOnline and AmazingHub.GuildManager and AmazingHub.GuildManager.LastOnlineTime
                            and AmazingHub.GuildManager:LastOnlineTime(i)) or 0, -- Amazing Hub
                        addonVersion = addonData.addonVersion,
                        hasAddonData = (addonData.lastUpdate ~= nil and addonData.lastUpdate ~= 0),
                        cols = {},
                    }
                    for _, col in ipairs(wanted) do entry.cols[col.key] = col.value(entry, ctx) end
                    members[#members + 1] = entry
                end
            end
        end

        -- Sort
        local sortAsc = AmazingHub.db.settings.sortAsc

        -- A column's sort keys, once: lower-cased text, and all of it text when synced data mixed
        -- numbers in, since comparing a number with a string raises.
        if sortCol then
            local anyText = false
            for _, m in ipairs(members) do
                if type(m.cols[sortBy]) == "string" then anyText = true break end
            end
            for _, m in ipairs(members) do
                local v = m.cols[sortBy]
                m.sortKey = (anyText and v ~= nil) and tostring(v):lower() or v
            end
        end

        table.sort(members, function(a, b)
            -- Amazing Hub: online first only by Last seen, or everywhere with the setting (H4, Features/Pack/SettingsPlus.lua)
            if (sortBy == "lastSeen" or AmazingHub:GetSetting("rosterOnlineFirst") == true)
                and a.isOnline ~= b.isOnline then
                return a.isOnline
            end

            local va, vb
            if sortCol then
                va, vb = a.sortKey, b.sortKey
                -- An empty cell goes last, whichever way the column is sorted.
                if va == nil or vb == nil then
                    if va == vb then return a.name:lower() < b.name:lower() end
                    return va ~= nil
                end
            elseif sortBy == "name" then
                va, vb = a.name:lower(), b.name:lower()
            elseif sortBy == "level" then
                va, vb = a.level, b.level
            elseif sortBy == "class" then
                va, vb = a.classDisplay:lower(), b.classDisplay:lower()
            else
                va, vb = a.level, b.level
            end

            if va == vb then
                return a.name:lower() < b.name:lower()
            end

            if sortAsc then
                return va < vb
            else
                return va > vb
            end
        end)
    end

    function host:UpdateSortIndicators()
        local sortBy = AmazingHub.db.settings.sortBy
        local sortAsc = AmazingHub.db.settings.sortAsc

        for key, btn in pairs(self.headerButtons) do
            if key == sortBy then
                btn.sortArrow:SetText(sortAsc and "|TInterface\\BUTTONS\\Arrow-Up-Up:12:12|t" or "|TInterface\\BUTTONS\\Arrow-Down-Up:12:12|t")
                btn.sortArrow:Show()
            else
                btn.sortArrow:Hide()
            end
        end
    end

    function host:UpdateRows()
        local members = self.sortedMembers
        local numMembers = #members
        local offset = FauxScrollFrame_GetOffset(self.scrollFrame)
        -- How many rows exist is decided by the layout pass, not a
        -- constant: a window dragged short has fewer, and one dragged
        -- tall has more.
        local visible = self.visibleRows or 0
        if visible < 1 then return end

        FauxScrollFrame_Update(self.scrollFrame, numMembers, visible, ROW_HEIGHT)

        for i = 1, visible do
            local row = self.rows[i]
            local dataIndex = offset + i

            if dataIndex <= numMembers then
                local data = members[dataIndex]
                UpdateRosterRow(row, data)
                row:Show()
            else
                row:Hide()
            end
        end
    end

    function host:UpdateStats()
        local numTotal = GetNumGuildMembers()
        local numOnline = 0

        for i = 1, numTotal do
            local _, _, _, _, _, _, _, _, isOnline = GetGuildRosterInfo(i)
            if isOnline then numOnline = numOnline + 1 end
        end

        -- Addon coverage + average item level (members with stored addon data)
        local numWithAddon, ilvlSum, ilvlCount = 0, 0, 0
        for _, data in pairs(AmazingHub.db.members) do
            if data.lastUpdate and data.lastUpdate > 0 then
                numWithAddon = numWithAddon + 1
                if data.avgIlvl and data.avgIlvl > 0 then
                    ilvlSum = ilvlSum + data.avgIlvl
                    ilvlCount = ilvlCount + 1
                end
            end
        end
        local avgIlvl = ilvlCount > 0 and math.floor(ilvlSum / ilvlCount + 0.5) or 0

        -- Average 25-man raid attendance across known members
        local attSum, attCount = 0, 0
        if AmazingHub.RaidTracker and AmazingHub.RaidTracker.GetAttendance25ManPercent then
            local totals = {}   -- each core's count once, not once per member
            for key in pairs(AmazingHub.db.members) do
                local p = AmazingHub.RaidTracker:GetAttendance25ManPercent(key, nil, totals)
                if p and p > 0 then
                    attSum = attSum + p
                    attCount = attCount + 1
                end
            end
        end
        local avgAtt = attCount > 0 and math.floor(attSum / attCount + 0.5) or 0

        -- True Roster: unique players behind the guild's alt/main links.
        if self.kpiPlayers and AmazingHub.GetTrueRoster then
            local tr = AmazingHub:GetTrueRoster()
            self.kpiPlayers:SetText(tr.uniqueCount)
            if self.kpiPlayersSub then
                self.kpiPlayersSub:SetText(string.format(L["of %d chars"], tr.totalChars))
            end
        end

        -- KPI cards
        if self.kpiMembers then self.kpiMembers:SetText(numTotal) end
        if self.kpiOnline then self.kpiOnline:SetText(numOnline) end
        if self.kpiIlvl then self.kpiIlvl:SetText(avgIlvl > 0 and avgIlvl or "—") end
        if self.kpiAtt then self.kpiAtt:SetText(avgAtt > 0 and (avgAtt .. "%") or "—") end
        if self.kpiAddon then self.kpiAddon:SetText(numWithAddon) end

        -- Toolbar result summary (reflects the active filters)
        if self.resultText then
            local shown = self.sortedMembers and #self.sortedMembers or 0
            local segLabel = self.GetSegmentLabel and self:GetSegmentLabel() or L["All"]
            self.resultText:SetText(string.format(
                L["%s  |cff6a6a76·|r  |cffffffff%d|r of %d"], segLabel, shown, numTotal))
        end

        -- Rail counts + active highlight
        if self.UpdateRail then self:UpdateRail() end
    end

    ----------------------------------------------------------------
    -- Layout: everything that depends on how big the container is right
    -- now. Runs once on first show and once per frame while the grip is
    -- dragged (UI:MakeResponsive coalesces the burst).
    ----------------------------------------------------------------
    UI:MakeResponsive(parent, function(_, w, h)
        -- KPI band. Same drop-by-priority rule as the table, so the cards
        -- vanish in a chosen order instead of sliding off the edge.
        local kpi = UI:ResolveColumns(KPI_SPEC, w - KPI_MARGIN * 2, KPI_GAP)
        for _, entry in ipairs(kpi) do
            local card = host.kpiCards[entry.key]
            if card then
                card:SetShown(entry.shown)
                if entry.shown then
                    card:ClearAllPoints()
                    card:SetPoint("TOPLEFT", KPI_MARGIN + entry.x, -8)
                    card:SetWidth(entry.w)
                end
            end
        end

        host:LayoutToolbar(w - RAIL_WIDTH)

        -- Table columns.
        local tableW = w - RAIL_WIDTH - ROW_INSET - SCROLL_GUTTER
        local spec
        spec, host.colSig = ChosenColumns()
        local layout = UI:ResolveColumns(spec, tableW, COL_GAP)
        host.colLayout = layout
        host.colKeys = {}
        for _, btn in pairs(host.headerButtons) do btn:Hide() end
        for _, col in ipairs(layout) do
            local btn = host.headerButtons[col.key]
            if btn and col.shown then
                host.colKeys[col.key] = true
                btn:Show()
                btn:ClearAllPoints()
                btn:SetPoint("LEFT", ROW_INSET + col.x, 0)
                btn:SetWidth(col.w)
            end
        end

        -- Rows: how many fit, and where their cells sit.
        host.AcquireRows(UI:ResolveRows(h - TABLE_RESERVED, ROW_HEIGHT, 0))
        for i = 1, host.visibleRows do
            host.rows[i]:ApplyColumns(layout)
        end

        AmazingHub:RefreshRosterUI()
    end)

    return parent
end

----------------------------------------------------------------------
-- Create a single roster row
----------------------------------------------------------------------

-- One fill per state, the sketch's (#377): the table's well, panel under the cursor, popup for the
-- selected member, who also gets the gold edge. A selected row stays popup under the cursor.
local function PaintRow(row)
    local c = (row.selected and C.popup) or (row.hovered and C.panel) or C.well
    row:SetBackdropColor(c.r, c.g, c.b, 1)
    row.selMark:SetShown(row.selected == true)
    local W = AmazingHub.StyleForever and AmazingHub.StyleForever.Wire -- Amazing Hub: the Classic look's rows
    if W and W.Row then W.Row(row) end
end

function CreateRosterRow(parent, rowIndex, uid, host)
    local row = CreateFrame("Button", "AmazingHubRow" .. (uid or "") .. rowIndex, parent, "BackdropTemplate")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.rowIndex = rowIndex -- Amazing Hub
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -((rowIndex - 1) * ROW_HEIGHT))
    row:SetPoint("RIGHT", parent, "RIGHT", -18, 0)
    row:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
    })
    row.host = host

    -- No zebra (#377): a 1px line parts the rows. The selected one has a 2px gold edge on its
    -- left, through UI:Px so a scaled-down interface does not round it away.
    local rule = UI:CreateSeparator(row)
    rule:SetPoint("BOTTOMLEFT", 0, 0)
    rule:SetPoint("BOTTOMRIGHT", 0, 0)
    row.rule = rule
    local mark = row:CreateTexture(nil, "OVERLAY")
    mark:SetTexture("Interface\\Buttons\\WHITE8x8")
    mark:SetVertexColor(C.gold.r, C.gold.g, C.gold.b, 1)
    mark:SetPoint("TOPLEFT", 0, 0)
    mark:SetPoint("BOTTOMLEFT", 0, 0)
    mark:SetWidth(UI:Px(mark, 2))
    row.selMark = mark
    PaintRow(row)

    -- Row elements. None of them is positioned here: ApplyColumns below
    -- places every cell from a resolved layout, so the same row works at
    -- any window width.

    -- Status indicator (online dot) — rides inside the name cell
    local statusDot = row:CreateTexture(nil, "OVERLAY")
    statusDot:SetSize(8, 8)
    statusDot:SetTexture("Interface\\COMMON\\Indicator-Green")
    row.statusDot = statusDot

    -- Class icon + Name. 16px: the 24px row leaves a 20px icon no room (#377).
    local classIcon = row:CreateTexture(nil, "OVERLAY")
    classIcon:SetSize(16, 16)
    classIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.classIcon = classIcon

    local nameText = row:CreateFontString(nil, "OVERLAY")
    AmazingHub:ApplyFont(nameText, nil, "memberName")   -- Plex Sans Medium 12, as the sketch's names
    nameText:SetPoint("LEFT", classIcon, "RIGHT", 5, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    row.nameText = nameText

    -- Addon indicator (tiny dot)
    local addonDot = row:CreateTexture(nil, "OVERLAY")
    addonDot:SetSize(6, 6)
    addonDot:SetPoint("LEFT", nameText, "RIGHT", 2, 0)
    addonDot:SetTexture("Interface\\Buttons\\WHITE8x8")
    addonDot:SetVertexColor(C.accent.r, C.accent.g, C.accent.b, 0.8)
    addonDot:Hide()
    row.addonDot = addonDot

    local function cell(size, justify, colour, role)
        local fs = row:CreateFontString(nil, "OVERLAY")
        AmazingHub:ApplyFont(fs, size, role)
        fs:SetJustifyH(justify)
        fs:SetWordWrap(false)
        if colour then fs:SetTextColor(colour.r, colour.g, colour.b) end
        return fs
    end

    row.levelText    = cell(nil, "CENTER", nil, "tableNum")
    row.classText    = cell(11, "LEFT")
    row.raceText     = cell(11, "LEFT", C.silver)
    row.ilvlText     = cell(nil, "CENTER", nil, "tableNum")
    row.profText     = cell(10, "LEFT")
    row.zoneText     = cell(10, "LEFT")
    row.lastSeenText = cell(10, "RIGHT", C.silver)

    -- Which elements belong to which column, so a dropped column takes
    -- everything it owns with it.
    row.cells = {
        name        = { nameText, classIcon, statusDot, addonDot },
        level       = { row.levelText },
        class       = { row.classText },
        avgIlvl     = { row.ilvlText },
        race        = { row.raceText },
        lastSeen    = { row.lastSeenText },
        professions = { row.profText },
        zone        = { row.zoneText },
    }
    -- One plain cell per column that draws through its `text` (#178); a `num` column draws in IBM Plex Mono.
    row.textCells = {}
    for _, col in ipairs(COLUMNS) do
        if col.text then
            local fs = cell(11, col.align, nil, col.num and "tableNum" or nil)
            row.textCells[col.key] = fs
            row.cells[col.key] = { fs }
        end
    end

    -- Reposition every cell from a resolved layout. Runs once per row per
    -- resize, never per data update. A column the layout does not name is
    -- one the reader has not chosen, so everything starts hidden.
    function row:ApplyColumns(layout)
        for _, group in pairs(self.cells) do
            for _, el in ipairs(group) do el:Hide() end
        end
        for _, col in ipairs(layout) do
            local group = self.cells[col.key]
            if group and col.shown then
                for _, el in ipairs(group) do el:Show() end
            end
        end
        -- addonDot has its own visibility rule (set per member in
        -- UpdateRosterRow); the layout must not force it back on.
        if not self.__hasAddon then self.addonDot:Hide() end

        local byKey = layout.byKey
        local nameCol = byKey.name
        if nameCol and nameCol.shown then
            self.statusDot:ClearAllPoints()
            self.statusDot:SetPoint("LEFT", ROW_INSET + nameCol.x + 6, 0)
            self.classIcon:ClearAllPoints()
            self.classIcon:SetPoint("LEFT", ROW_INSET + nameCol.x + 20, 0)
            self.nameText:SetWidth(math.max(20, nameCol.w - 48))
        end

        local function place(key, fs)
            local col = byKey[key]
            if not col or not col.shown then return end
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", ROW_INSET + col.x, 0)
            fs:SetWidth(col.w)
        end
        place("level",       self.levelText)
        place("class",       self.classText)
        place("avgIlvl",     self.ilvlText)
        place("race",        self.raceText)
        place("lastSeen",    self.lastSeenText)
        place("professions", self.profText)
        place("zone",        self.zoneText)
        for key, fs in pairs(self.textCells) do place(key, fs) end
    end

    -- Hover effects
    row:SetScript("OnEnter", function(self)
        self.hovered = true
        PaintRow(self)
        if self.memberData then
            ShowRowTooltip(self)
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.hovered = nil
        PaintRow(self)
        GameTooltip:Hide()
    end)

    -- Click: left = detail, right = context menu
    row:SetScript("OnClick", function(self, button)
        if not self.memberData then return end
        if button == "RightButton" then
            AmazingHub:ShowMemberContextMenu(self, self.memberData)
        elseif AmazingHub.RosterCard and IsShiftKeyDown and IsShiftKeyDown() then
            -- Shift+click keeps the card open; Escape lets it go (issue #427).
            AmazingHub.RosterCard:Toggle(self, ShowRowTooltip)
        else
            AmazingHub:ShowMemberDetail(self.memberData)
            if self.host and self.host.SelectMember then self.host:SelectMember(self.memberData.key) end
        end
    end)

    return row
end

----------------------------------------------------------------------
-- Update a roster row with member data
----------------------------------------------------------------------
function UpdateRosterRow(row, data)
    row.memberData = data

    -- The list is virtual (#377): a row shows another member on every scroll, so whether it is the
    -- selected one is read from the member each time, never left on the row.
    local host = row.host
    row.selected = host ~= nil and host.selectedKey ~= nil and host.selectedKey == data.key
    PaintRow(row)

    -- Grayscale helper for offline members
    local function textColor(r, g, b)
        if data.isOnline then
            return r, g, b
        else
            local gray = r * 0.299 + g * 0.587 + b * 0.114
            return gray, gray, gray
        end
    end

    -- Online status
    if data.isOnline then
        row.statusDot:SetTexture("Interface\\COMMON\\Indicator-Green")
        row.statusDot:SetVertexColor(C.online.r, C.online.g, C.online.b)
    else
        row.statusDot:SetTexture("Interface\\COMMON\\Indicator-Gray")
        row.statusDot:SetVertexColor(C.offline.r, C.offline.g, C.offline.b)
    end

    -- Class icon
    local classCoords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[data.class]
    if classCoords then
        row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes")
        row.classIcon:SetTexCoord(unpack(classCoords))
        row.classIcon:SetDesaturated(not data.isOnline)
    else
        row.classIcon:SetTexture("")
    end

    -- Name (class-colored, grayscale if offline)
    local cr, cg, cb = AmazingHub:GetClassColor(data.class)
    local nr, ng, nb = textColor(cr, cg, cb)
    -- A founding member's scroll (WoW: Forever, issue #209).
    local founder = AmazingHub.Founding and data.key and AmazingHub.Founding:IsFounder(data.key)
    row.nameText:SetText(founder and (data.name .. " " .. AmazingHub.Founding.BADGE) or data.name)
    row.nameText:SetTextColor(nr, ng, nb)

    -- Addon data indicator. __hasAddon is remembered so a later layout
    -- pass (which shows every element the name column owns) does not
    -- resurrect the dot on a member who has no addon data.
    row.__hasAddon = data.hasAddonData and true or false
    if data.hasAddonData then
        row.addonDot:Show()
        if data.addonVersion and CompareVersions(data.addonVersion, AmazingHub.VERSION) < 0 then
            row.addonDot:SetVertexColor(C.red.r, C.red.g, C.red.b, 0.9)
        else
            row.addonDot:SetVertexColor(C.accent.r, C.accent.g, C.accent.b, 0.8)
        end
    else
        row.addonDot:Hide()
    end

    -- Level with color coding: paper at the cap, green within ten of it
    local level = data.level
    local lr, lg, lb
    if level >= AmazingHub.Client.maxLevel then
        lr, lg, lb = C.text.r, C.text.g, C.text.b
    elseif level >= AmazingHub.Client.maxLevel - 10 then
        lr, lg, lb = C.green.r, C.green.g, C.green.b
    else
        lr, lg, lb = C.white.r, C.white.g, C.white.b
    end
    row.levelText:SetTextColor(textColor(lr, lg, lb))
    row.levelText:SetText(level)

    -- Class display
    row.classText:SetText(data.classDisplay)
    row.classText:SetTextColor(textColor(cr, cg, cb))

    -- Race
    row.raceText:SetText(data.race ~= "" and data.race or "-")
    row.raceText:SetTextColor(textColor(C.silver.r, C.silver.g, C.silver.b))

    -- Average iLvl
    if data.avgIlvl and data.avgIlvl > 0 then
        row.ilvlText:SetText(AmazingHub:FormatItemLevel(data.avgIlvl))
    else
        row.ilvlText:SetText("|cff666666-|r")
    end

    -- Professions
    if data.professions and #data.professions > 0 then
        local parts = {}
        for _, prof in ipairs(data.professions) do
            if prof.isPrimary then
                local pr, pg, pb = textColor(C.text.r, C.text.g, C.text.b)
                -- A profession known from the guild roster only has no rank (issue #31).
                local label = AmazingHub:Utf8Head(L[prof.name], 5) .. (prof.rank and (" " .. prof.rank) or "")
                table.insert(parts, AmazingHub:ColorText(label, pr, pg, pb))
            end
        end
        row.profText:SetText(table.concat(parts, " / "))
    else
        row.profText:SetText(L["|cff666666No data|r"])
    end

    -- Zone (only shown for online members)
    if data.isOnline and data.zone and data.zone ~= "" then
        row.zoneText:SetTextColor(textColor(C.silver.r, C.silver.g, C.silver.b))
        row.zoneText:SetText(data.zone)
    else
        row.zoneText:SetText("|cff666666-|r")
    end

    -- Last seen
    if data.isOnline then
        row.lastSeenText:SetText(L["|cff4CFF4CNow|r"])
    elseif math.max(data.lastUpdate, data.lastOnline or 0) > 0 then -- Amazing Hub: or the game's last login
        row.lastSeenText:SetText(AmazingHub:TimeAgo(math.max(data.lastUpdate, data.lastOnline or 0)))
    else
        row.lastSeenText:SetText("-")
    end

    -- The columns that draw through `text` (#178); a cell the reader has not chosen has no value.
    for key, fs in pairs(row.textCells) do
        if fs:IsShown() then
            local v = data.cols[key]
            if v == nil then
                fs:SetText(DASH)
            else
                local s, colour = COLUMN_BY_KEY[key].text(v, data)
                colour = colour or C.white
                fs:SetText(s)
                fs:SetTextColor(textColor(colour.r, colour.g, colour.b))
            end
        end
    end
end

----------------------------------------------------------------------
-- Columns panel (#178): a box per column this reader may show, the shown ones first and in their
-- order with ▲▼, then the rest. Opened from the toolbar's Columns button and by a right click on
-- the header. The choice is the account's (Features/Roster/RosterColumns.lua).
----------------------------------------------------------------------
local columnsPanel
local PANEL_TOP, PANEL_ROW, PANEL_BOTTOM = 58, 22, 46

local function RelayoutRosters()
    for _, p in ipairs(rosterPanels) do UI:Relayout(p) end
end

local function BuildColumnsPanel()
    local f = CreateFrame("Frame", "AmazingHubColumnsPanel", UIParent, "BackdropTemplate")
    f:SetWidth(280)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = AmazingHub.UI:Edge(f) })
    f:SetBackdropColor(C.dialog.r, C.dialog.g, C.dialog.b, 0.98)
    f:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, C.border.a)
    UI:StylePopup(f)
    tinsert(UISpecialFrames, "AmazingHubColumnsPanel")

    UI:CreateTitle(f, L["Columns"], 14):SetPoint("TOPLEFT", 14, -12)
    local close = UI:CreateCloseButton(f)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)
    local hint = UI:CreateText(f, L["Saved for every character on this account."], 9, C.textDim.r, C.textDim.g, C.textDim.b)
    hint:SetPoint("TOPLEFT", 14, -34)

    local rows = {}
    local function arrow(row, texture, x, delta)
        local b = CreateFrame("Button", nil, row)
        b:SetSize(18, 18)
        b:SetPoint("RIGHT", x, 0)
        b:SetNormalTexture(texture)
        b:SetHighlightTexture(texture)
        b:SetScript("OnClick", function()
            AmazingHub.RosterColumns:Move(row.key, delta, offered)
            f:Refresh()
            RelayoutRosters()
        end)
        return b
    end
    local function rowAt(i)
        if rows[i] then return rows[i] end
        local row = CreateFrame("Frame", nil, f)
        row:SetSize(252, PANEL_ROW)
        row:SetPoint("TOPLEFT", 14, -(PANEL_TOP + (i - 1) * PANEL_ROW))
        row.box = UI:CreateCheckbox(row, "", 18)
        row.box:SetPoint("LEFT", 0, 0)
        row.box.checkbox.onChanged = function(_, checked)
            AmazingHub.RosterColumns:SetShown(row.key, checked and true or false)
            f:Refresh()
            RelayoutRosters()
        end
        row.up = arrow(row, "Interface\\BUTTONS\\Arrow-Up-Up", -20, -1)
        row.down = arrow(row, "Interface\\BUTTONS\\Arrow-Down-Up", 0, 1)
        rows[i] = row
        return row
    end

    local reset = UI:CreateButton(f, L["Restore defaults"], 140, 22)
    reset:SetPoint("BOTTOMLEFT", 14, 12)
    reset:SetScript("OnClick", function()
        AmazingHub.RosterColumns:Reset()
        f:Refresh()
        RelayoutRosters()
    end)

    -- Member first and fixed, then the shown columns in order, then everything else on offer.
    function f:Refresh()
        local shown = AmazingHub.RosterColumns:Visible(offered)
        local list, isShown = { "name" }, { name = true }
        for _, k in ipairs(shown) do list[#list + 1] = k; isShown[k] = true end
        for _, c in ipairs(COLUMNS) do
            if not isShown[c.key] and offered(c.key) then list[#list + 1] = c.key end
        end
        for i, key in ipairs(list) do
            local row = rowAt(i)
            row.key = key
            row.box.label:SetText(COLUMN_BY_KEY[key].name)
            row.box.checkbox:SetChecked(isShown[key])
            row.box.checkbox:SetEnabled(key ~= "name")
            -- Member is the first place, so the first column after it has nowhere up to go.
            row.up:SetShown(isShown[key] and i > 2)
            row.down:SetShown(isShown[key] and key ~= "name" and i <= #shown)
            row:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        self:SetHeight(PANEL_TOP + #list * PANEL_ROW + PANEL_BOTTOM)
    end

    f:Hide()
    return f
end

function AmazingHub:ToggleColumnsPanel(anchor)
    columnsPanel = columnsPanel or BuildColumnsPanel()
    if columnsPanel:IsShown() and columnsPanel.anchor == anchor then
        columnsPanel:Hide()
        return
    end
    columnsPanel.anchor = anchor
    columnsPanel:ClearAllPoints()
    columnsPanel:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
    columnsPanel:Refresh()
    columnsPanel:Show()
end

function AmazingHub:HideColumnsPanel()
    if columnsPanel then columnsPanel:Hide() end
end

-- An open panel follows what the reader may see, as the table does.
function AmazingHub:RefreshColumnsPanel()
    if columnsPanel and columnsPanel:IsShown() then columnsPanel:Refresh() end
end

----------------------------------------------------------------------
-- Right-click context menu (mimics default guild roster menu)
----------------------------------------------------------------------
local memberDropdown = CreateFrame("Frame", "AmazingHubMemberDropdown", UIParent, "UIDropDownMenuTemplate")

local function MemberDropdown_Initialize(self, level, menuList)
    local data = self.memberData
    if not data then return end

    -- Submenu: "Definir Rank" rank picker (level 2)
    if level == 2 and menuList == "SETRANK" then
        local GM = AmazingHub.GuildManager
        if not GM then return end
        local currentRank = GM:GetRankIndex(data.fullName or data.name)   -- the realm tells namesakes apart (#184)
        for _, rank in ipairs(GM:GetRanks()) do
            -- Skip Guild Master (rank 0): GuildPromote cannot grant GM rank.
            if rank.index > 0 then
                local rinfo = UIDropDownMenu_CreateInfo()
                rinfo.text = rank.name
                rinfo.checked = (rank.index == currentRank)
                rinfo.disabled = (rank.index == currentRank)
                local targetRank = rank.index
                rinfo.func = function()
                    AmazingHub.GuildManager:ConfirmSetRank(data.name, targetRank)
                    if CloseDropDownMenus then CloseDropDownMenus() end
                end
                UIDropDownMenu_AddButton(rinfo, level)
            end
        end
        return
    end

    local info = UIDropDownMenu_CreateInfo()
    local myName = AmazingHub.Compat.PlayerName()
    local isMe = (data.name == myName)

    -- Header: player name
    info.text = data.name
    info.isTitle = true
    info.notCheckable = true
    UIDropDownMenu_AddButton(info, level)

    info = UIDropDownMenu_CreateInfo()
    info.notCheckable = true

    -- Whisper
    if not isMe and data.isOnline then
        info.text = WHISPER_MESSAGE or L["Whisper"]
        info.func = function()
            ChatFrame_SendTell(data.name)
        end
        UIDropDownMenu_AddButton(info, level)
    end

    -- Invite to group
    if not isMe and data.isOnline then
        info = UIDropDownMenu_CreateInfo()
        info.notCheckable = true
        info.text = PARTY_INVITE or L["Invite"]
        info.func = function() AmazingHub.Compat.InviteUnit(data.name) end
        UIDropDownMenu_AddButton(info, level)
    end

    -- Inspect (target must be nearby)
    if not isMe and data.isOnline then
        info = UIDropDownMenu_CreateInfo()
        info.notCheckable = true
        info.text = INSPECT or L["Inspect"]
        info.func = function()
            InspectUnit(data.name)
        end
        UIDropDownMenu_AddButton(info, level)
    end

    -- Rank management (gated on actual guild permission, not just GM)
    if not isMe and AmazingHub.GuildManager then
        local GM = AmazingHub.GuildManager
        local canPromote, canDemote = GM:CanPromote(), GM:CanDemote()

        if canPromote then
            info = UIDropDownMenu_CreateInfo()
            info.notCheckable = true
            info.text = "|cff66FF66" .. (GUILD_PROMOTE or L["Promote"]) .. "|r"
            info.func = function()
                AmazingHub.GuildManager:Promote(data.name)
                AmazingHub.GuildManager:RefreshUI()
            end
            UIDropDownMenu_AddButton(info, level)
        end

        if canDemote then
            info = UIDropDownMenu_CreateInfo()
            info.notCheckable = true
            info.text = "|cffFFCC66" .. (GUILD_DEMOTE or L["Demote"]) .. "|r"
            info.func = function()
                AmazingHub.GuildManager:Demote(data.name)
                AmazingHub.GuildManager:RefreshUI()
            end
            UIDropDownMenu_AddButton(info, level)
        end

        if canPromote or canDemote then
            info = UIDropDownMenu_CreateInfo()
            info.notCheckable = true
            info.hasArrow = true
            info.text = L["Set Rank"]
            info.menuList = "SETRANK"
            UIDropDownMenu_AddButton(info, level)
        end
    end

    -- Guild remove (with confirmation + action logging)
    if not isMe and AmazingHub.GuildManager and AmazingHub.GuildManager:CanKick() then
        info = UIDropDownMenu_CreateInfo()
        info.notCheckable = true
        info.text = "|cffFF6666" .. (GUILD_UNINVITE or L["Remove from guild"]) .. "|r"
        info.func = function()
            AmazingHub.GuildManager:ConfirmKick(data.name)
        end
        UIDropDownMenu_AddButton(info, level)
    end

    -- Who
    info = UIDropDownMenu_CreateInfo()
    info.notCheckable = true
    info.text = WHO or L["Who"]
    info.func = function()
        AmazingHub.Compat.SendWho(AmazingHub.Compat.WhoExact(data.name))
    end
    UIDropDownMenu_AddButton(info, level)

    -- View detail
    info = UIDropDownMenu_CreateInfo()
    info.notCheckable = true
    info.text = L["Amazing Hub Detail"]
    info.func = function()
        AmazingHub:ShowMemberDetail(data)
    end
    UIDropDownMenu_AddButton(info, level)

    -- The public note everybody sees (issue #162): for whoever the rank lets edit it, officer or
    -- not, their own included.
    if AmazingHub.NoteCommand and AmazingHub.Compat.CanEditPublicNote() then
        info = UIDropDownMenu_CreateInfo()
        info.notCheckable = true
        info.text = L["Add note"]
        info.func = function() ShowPublicNote(data) end
        UIDropDownMenu_AddButton(info, level)
    end

    -- Officer actions
    if not isMe and AmazingHub:IsOfficer() then
        -- Mark as trial
        if AmazingHub.TrialTracker then
            local key = data.key or AmazingHub:GetPlayerKey(data.name, data.realm or GetRealmName())
            if not AmazingHub.TrialTracker:IsTrial(key) then
                info = UIDropDownMenu_CreateInfo()
                info.notCheckable = true
                info.text = L["|cffFFAA00Mark as Trial|r"]
                info.func = function()
                    AmazingHub.TrialTracker:AddTrial(key)
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end

        -- Add officer note: Amazing Hub's own, private to officers — said in its name, beside the public one.
        if AmazingHub.OfficerNotes then
            info = UIDropDownMenu_CreateInfo()
            info.notCheckable = true
            info.text = L["|cff8888FFAdd officer note|r"]
            info.func = function()
                -- A box to type it in (issue #49): only printing the slash command left a Forever
                -- officer with a command that read "Lethaniel" for "Lethaniel Blightwood".
                AmazingHub:ShowDialog("AMAZINGHUB_OFFICER_NOTE", data.name, nil, { key = data.key, name = data.name })
            end
            UIDropDownMenu_AddButton(info, level)

            -- The member's sheet, the long text (issue #427).
            info = UIDropDownMenu_CreateInfo()
            info.notCheckable = true
            info.text = L["|cff8888FFEdit officer sheet|r"]
            info.func = function() AmazingHub:ShowOfficerSheetEditor(data.key, data.name) end
            UIDropDownMenu_AddButton(info, level)
        end
    end

    -- Cancel
    info = UIDropDownMenu_CreateInfo()
    info.notCheckable = true
    info.text = CANCEL or L["Cancel"]
    UIDropDownMenu_AddButton(info, level)
end

function AmazingHub:ShowMemberContextMenu(_anchor, memberData)
    memberDropdown.memberData = memberData
    UIDropDownMenu_Initialize(memberDropdown, MemberDropdown_Initialize, "MENU")
    ToggleDropDownMenu(1, nil, memberDropdown, "cursor", 3, -3)
end

----------------------------------------------------------------------
-- Row tooltip (rich info on hover)
----------------------------------------------------------------------
-- `tip` is the GameTooltip by default, or the card kept open (RosterCard:Toggle, issue #427).
function ShowRowTooltip(row, tip, locked)
    tip = tip or GameTooltip
    local data = row.memberData
    if not data then return end

    if not locked then tip:SetOwner(row, "ANCHOR_BOTTOM", 0, -5) end

    -- Header: Name colored by class
    local cr, cg, cb = AmazingHub:GetClassColor(data.class)
    tip:AddLine(data.name, cr, cg, cb)
    tip:AddLine(string.format(L["Level %d %s %s"], data.level, data.race, data.classDisplay), 0.8, 0.8, 0.8)
    tip:AddLine(data.rank, C.text.r, C.text.g, C.text.b)
    -- The officers' nickname and the safe list (issue #429).
    if AmazingHub.MemberMarks then AmazingHub.MemberMarks:TooltipLines(tip, data.key, data.note, data.officerNote) end

    -- What this member earned for the guild (issue #216).
    for _, title in ipairs(AmazingHub.Achievements and AmazingHub.Achievements:Of(data.key) or {}) do
        tip:AddLine(title, C.text.r, C.text.g, C.text.b)
    end

    -- Alts and main, the rating and, to officers, the join, the sheet and the notes (issue #427).
    if AmazingHub.RosterCard then AmazingHub.RosterCard:AddLines(tip, data, row.host and row.host.tipIndex) end

    -- First seen by Amazing Hub (approximate "member since")
    local firstSeen = AmazingHub.GetFirstSeen and AmazingHub:GetFirstSeen(data.key)
    if firstSeen then
        tip:AddLine(string.format(L["Tracked since %s"], date("%Y-%m-%d", firstSeen)), C.silver.r, C.silver.g, C.silver.b)
    end

    -- Talent spec
    if AmazingHub.SpecChecker then
        local memberKey = AmazingHub:GetPlayerKey(data.name, data.realm or GetRealmName())
        local specLabel = AmazingHub.SpecChecker:GetSpecLabel(memberKey)
        if specLabel then
            tip:AddLine(" ")
            tip:AddLine(string.format(L["Spec: %s"], specLabel), cr, cg, cb)
        end
    end

    if data.zone and data.zone ~= "" then
        tip:AddLine(" ")
        tip:AddLine(string.format(L["Zone: %s"], data.zone), C.silver.r, C.silver.g, C.silver.b)
    end

    if data.note and data.note ~= "" then
        tip:AddLine(string.format(L["Note: %s"], data.note), 0.6, 0.6, 0.6, true)
    end

    -- Gear summary
    if data.avgIlvl and data.avgIlvl > 0 then
        tip:AddLine(" ")
        tip:AddLine(string.format(L["Average Item Level: %s"], data.avgIlvl), C.text.r, C.text.g, C.text.b)
    end

    -- Professions detail
    if data.professions and #data.professions > 0 then
        tip:AddLine(" ")
        tip:AddLine(L["Professions:"], C.text.r, C.text.g, C.text.b)
        for _, prof in ipairs(data.professions) do
            local profColor = prof.isPrimary and C.text or C.silver
            local line = prof.rank and string.format("  %s  %d / %d", L[prof.name], prof.rank, prof.maxRank or 0)
                or ("  " .. L[prof.name])   -- known from the guild roster only: no rank (issue #31)
            tip:AddLine(line, profColor.r, profColor.g, profColor.b)
        end
    end

    -- Attunement detail
    -- Uses GetEffectiveAttunements so only game-API-verified data is shown
    -- (no alt-propagation that could produce false "Done" for cross-account alts).
    local effAtts = AmazingHub.AttunementTracker and AmazingHub.AttunementTracker:GetEffectiveAttunements(data.key)
    if effAtts and #effAtts > 0 then
        local done, inProg, pending = {}, {}, {}
        for _, att in ipairs(effAtts) do
            if att.complete then
                tinsert(done, att)
            elseif att.progress and att.progress > 0 then
                tinsert(inProg, att)
            else
                tinsert(pending, att)
            end
        end

        tip:AddLine(" ")
        tip:AddLine(
            string.format(L["Attunements: (%d/%d)"], #done, #effAtts),
            C.text.r, C.text.g, C.text.b)

        for _, att in ipairs(done) do
            tip:AddLine(
                string.format("  [%s] %s", att.tier, att.name) .. "  " .. L["Done"],
                C.green.r, C.green.g, C.green.b)
        end
        for _, att in ipairs(inProg) do
            tip:AddLine(
                string.format("  [%s] %s  %d%%", att.tier, att.name,
                    math.floor((att.progress or 0) * 100)),
                C.textSoft.r, C.textSoft.g, C.textSoft.b)
        end
        for _, att in ipairs(pending) do
            tip:AddLine(
                string.format(L["  [%s] %s  Not started"], att.tier, att.name),
                C.red.r, C.red.g, C.red.b)
        end
    end

    if not data.hasAddonData then
        tip:AddLine(" ")
        tip:AddLine(L["Player does not have Amazing Hub installed"], C.red.r, C.red.g, C.red.b)
    elseif data.addonVersion and data.addonVersion ~= AmazingHub.VERSION then
        tip:AddLine(" ")
        if CompareVersions(data.addonVersion, AmazingHub.VERSION) < 0 then
            tip:AddLine(string.format(L["Amazing Hub v%s (outdated)"], data.addonVersion), C.red.r, C.red.g, C.red.b)
        else
            tip:AddLine(string.format("Amazing Hub v%s", data.addonVersion), C.label.r, C.label.g, C.label.b)
        end
    end

    -- Wishlist info (native)
    if AmazingHub.db.guildWishlists and AmazingHub.Wishlist then
        local wData = AmazingHub.Wishlist:ListFor(data.key, data.name)   -- by the whole key on retail (#185)
        if wData and wData.wishlist and #wData.wishlist > 0 then
            local wColor = AmazingHub.Wishlist and AmazingHub.Wishlist.TypeColors.wishlist or { r=0.3, g=0.7, b=1.0 }
            tip:AddLine(" ")
            tip:AddLine(L["Wishlist:"], C.text.r, C.text.g, C.text.b)
            local shown = math.min(#wData.wishlist, 5)
            for j = 1, shown do
                local item = wData.wishlist[j]
                local iName = AmazingHub.Wishlist and AmazingHub.Wishlist:GetItemName(item.itemId) or string.format(L["Item #%s"], item.itemId or "?")
                local os = item.isOffspec and (" (" .. L["OS"] .. ")") or ""
                tip:AddLine("  #" .. (item.order or j) .. ": " .. iName .. os,
                    wColor.r, wColor.g, wColor.b)
            end
            if #wData.wishlist > 5 then
                tip:AddLine(string.format(L["  +%d more..."], #wData.wishlist - 5), 0.5, 0.5, 0.5)
            end
        end
    end

    tip:AddLine(" ")
    tip:AddLine(L["Left-click: detailed view"], 0.5, 0.5, 0.5)
    tip:AddLine(L["Right-click: whisper, invite, etc."], 0.5, 0.5, 0.5)
    if not locked then tip:AddLine(L["Shift-click: keep this card open (Esc closes it)"], 0.5, 0.5, 0.5) end

    tip:Show()
end

----------------------------------------------------------------------
-- Lista de Desejos (Wishlist) Guild Panel UI
----------------------------------------------------------------------
function AmazingHub:CreateWishlistGuildPanel(parent, _mainFrame)
    local expandedChar = nil  -- key of currently expanded character
    local GAP = UI.GAP

    ----------------------------------------------------------------
    -- Top bar: status text. Flush with the Lists view's buttons above it, at x = 0 (#371): the
    -- whole panel sat 15px in.
    ----------------------------------------------------------------
    local topBar = CreateFrame("Frame", nil, parent)
    topBar:SetPoint("TOPLEFT", 0, 0)
    topBar:SetPoint("TOPRIGHT", 0, 0)
    topBar:SetHeight(26)

    local statusText = UI:CreateText(topBar, "", 11, C.text.r, C.text.g, C.text.b)
    statusText:SetPoint("LEFT", 0, 0)
    statusText:SetWidth(280)
    statusText:SetJustifyH("LEFT")

    -- "Minha Wishlist" button: open personal wishlist manager
    local myWishBtn = UI:CreateButton(topBar, L["My Wishlist"], 120, 24)
    myWishBtn:SetPoint("RIGHT", -134, 0)
    myWishBtn:SetScript("OnClick", function() AmazingHub:ShowWishlistFrame() end)

    -- "Gerenciar Prios" button: officer only, opens prio modal
    local managePrioBtn = UI:CreateButton(topBar, L["Manage Prios"], 120, 24)
    managePrioBtn:SetPoint("RIGHT", 0, 0)
    managePrioBtn:SetScript("OnClick", function() AmazingHub:ShowPrioModal() end)

    -- Hide officer button for non-officers; refresh on show
    parent:HookScript("OnShow", function()
        if AmazingHub:IsOfficer() then
            managePrioBtn:Show()
        else
            managePrioBtn:Hide()
        end
    end)

    ----------------------------------------------------------------
    -- Search bar: a form label in the text colour and the shared field (#371), the count it
    -- filters right after it instead of floating at the far right.
    ----------------------------------------------------------------
    local SEARCH_Y = -26 - GAP
    local searchBar = CreateFrame("Frame", nil, parent)
    searchBar:SetPoint("TOPLEFT", 0, SEARCH_Y)
    searchBar:SetPoint("TOPRIGHT", 0, SEARCH_Y)
    searchBar:SetHeight(22)

    local searchIcon = UI:CreateText(searchBar, L["Search:"], 11, C.text.r, C.text.g, C.text.b)
    searchIcon:SetPoint("LEFT", 0, 0)

    local wishSearch = UI:CreateInput(searchBar, 200, 22, { max = 30, placeholder = L["Player name..."] })
    wishSearch:SetPoint("LEFT", searchIcon, "RIGHT", 8, 0)

    local charCountText = UI:CreateText(searchBar, "", 10, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    charCountText:SetPoint("LEFT", wishSearch, "RIGHT", 12, 0)

    ----------------------------------------------------------------
    -- Column header: the shared header, no band, a 1px rule under it (#371)
    ----------------------------------------------------------------
    local HEADER_Y = SEARCH_Y - 22 - GAP
    local colHeader = UI:CreateTableHeader(parent)
    colHeader:SetPoint("TOPLEFT", 0, HEADER_Y)
    colHeader:SetPoint("TOPRIGHT", 0, HEADER_Y)

    local hName = UI:CreateHeaderText(colHeader, L["Character"], 10)
    hName:SetPoint("LEFT", 28, 0)
    local hClass = UI:CreateHeaderText(colHeader, L["Class"], 10)
    hClass:SetPoint("LEFT", 180, 0)
    local hWish = UI:CreateHeaderText(colHeader, L["Wishlist"], 10)
    hWish:SetPoint("LEFT", 310, 0)
    local hAtt = UI:CreateHeaderText(colHeader, L["Att%"], 10)
    hAtt:SetPoint("LEFT", 400, 0)

    ----------------------------------------------------------------
    -- Scrollable character list. The child keeps the scroll frame's width less the bar's gutter, and
    -- every row hangs from its two top corners (#371): the width was read once, as 720 while the tab
    -- was hidden, and the rows ran under the bar.
    ----------------------------------------------------------------
    local listScroll = CreateFrame("ScrollFrame", "AmazingHubWishlistGuildScroll", parent, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", colHeader, "BOTTOMLEFT", 0, -2)
    listScroll:SetPoint("BOTTOMRIGHT", 0, 0)
    UI:SkinScrollBar(listScroll, "AmazingHubWishlistGuildScroll")

    local listChild = CreateFrame("Frame", "AmazingHubWishlistGuildChild", listScroll)
    listChild:SetSize(1, 1)
    listScroll:SetScrollChild(listChild)
    UI:BindScrollChildWidth(listScroll, listChild)

    -- A row of the list, hung by both top corners from `left` in.
    local function hang(frame, left, y, h)
        frame:SetPoint("TOPLEFT", left, y)
        frame:SetPoint("TOPRIGHT", 0, y)
        frame:SetHeight(h)
        frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        frame:Show()
    end

    ----------------------------------------------------------------
    -- Populate character list
    ----------------------------------------------------------------
    local function PopulateWishlistPanel(filter)
        -- Clear previous
        local children = { listChild:GetChildren() }
        for _, ch in ipairs(children) do ch:Hide() end
        local regions = { listChild:GetRegions() }
        for _, rg in ipairs(regions) do rg:Hide() end

        local guildWl = AmazingHub.Wishlist and AmazingHub.Wishlist:AllLists() or AmazingHub.db.guildWishlists
        -- Once per refresh. Retail has no LootMaster (personal loot, ADR-0026): the game's own table, as before.
        local allPrios, prioFromSite = AmazingHub.db.lootPrios or {}, false
        if AmazingHub.LootMaster then allPrios, prioFromSite = AmazingHub.LootMaster:AllPrios() end
        local ly = -2
        local count = 0
        local totalCount = 0

        local sorted = {}
        if guildWl then
            for key, charData in pairs(guildWl) do
                totalCount = totalCount + 1
                if not filter or filter == "" or strlower(charData.name or key):find(strlower(filter), 1, true) then
                    table.insert(sorted, { key = key, data = charData })
                end
            end
        end
        table.sort(sorted, function(a, b)
            return (a.data.name or a.key) < (b.data.name or b.key)
        end)

        for _, entry in ipairs(sorted) do
            local charData = entry.data
            local charKey = entry.key
            local isExpanded = expandedChar == charKey
            count = count + 1

            local rowBg = (count % 2 == 0) and C.row2 or C.row1

            -- Character row (clickable)
            local charRow = CreateFrame("Button", nil, listChild, "BackdropTemplate")
            hang(charRow, 0, ly, 24)
            charRow:SetBackdropColor(rowBg.r, rowBg.g, rowBg.b, rowBg.a)

            -- Expand indicator
            local arrow = charRow:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(arrow, 10)
            arrow:SetPoint("LEFT", 8, 0)
            arrow:SetTextColor(C.label.r, C.label.g, C.label.b)
            arrow:SetText(isExpanded and "v" or ">")

            -- Character name
            local cc = AmazingHub.ClassColors and AmazingHub.ClassColors[(charData.class or ""):upper()] or C.text
            local nameStr = charRow:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(nameStr, 11)
            nameStr:SetPoint("LEFT", 24, 0)
            nameStr:SetTextColor(cc.r, cc.g, cc.b)
            nameStr:SetText(charData.name or charKey)

            -- Class
            local classStr = charRow:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(classStr, 10)
            classStr:SetPoint("LEFT", 180, 0)
            classStr:SetTextColor(cc.r, cc.g, cc.b, 0.7)
            classStr:SetText(charData.class or "")

            -- Wishlist count, in the text colours: no blue of its own (#371)
            local wishItems = charData.wishlist or {}
            local wishCount = charRow:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(wishCount, 10)
            wishCount:SetPoint("LEFT", 310, 0)
            wishCount:SetWidth(60)
            if #wishItems > 0 then
                wishCount:SetTextColor(C.text.r, C.text.g, C.text.b)
                wishCount:SetText(string.format(L["%d items"], #wishItems))
            else
                wishCount:SetTextColor(C.labelDim.r, C.labelDim.g, C.labelDim.b)
                wishCount:SetText("-")
            end

            -- ATT%, in the status colours (#371: they were hand-mixed greens and reds)
            local attStr = "-"
            local attInk = C.labelDim
            if AmazingHub.RaidTracker then
                -- On retail a list's name is its owner's whole key already (issue #185).
                local pKey = AmazingHub.Client.isRetail and charData.name
                    or AmazingHub:GetPlayerKey(charData.name or charKey, GetRealmName())
                local attVal = AmazingHub.RaidTracker:GetAttendance25ManPercent(pKey) or 0
                if attVal > 0 then
                    attStr = attVal .. "%"
                    attInk = (attVal >= 60 and C.ok) or (attVal >= 40 and C.warn) or C.danger
                end
            end
            local attPct = charRow:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(attPct, nil, "tableNum")
            attPct:SetPoint("LEFT", 400, 0)
            attPct:SetWidth(50)
            attPct:SetTextColor(attInk.r, attInk.g, attInk.b)
            attPct:SetText(attStr)

            -- Officer prio indicator: a star if this character has any prios
            local hasPrio = false
            for _, prioList in pairs(allPrios) do
                for _, prioEntry in ipairs(prioList) do
                    if strlower(prioEntry.name or "") == charKey then
                        hasPrio = true
                        break
                    end
                end
                if hasPrio then break end
            end
            if hasPrio then
                local prioStar = charRow:CreateFontString(nil, "OVERLAY")
                AmazingHub:ApplyFont(prioStar, 12)
                prioStar:SetPoint("LEFT", 460, 0)
                prioStar:SetTextColor(C.text.r, C.text.g, C.text.b)
                prioStar:SetText("*")
            end

            -- Hover
            charRow:SetScript("OnEnter", function(self)
                self:SetBackdropColor(C.rowHover.r, C.rowHover.g, C.rowHover.b, C.rowHover.a)
            end)
            charRow:SetScript("OnLeave", function(self)
                self:SetBackdropColor(rowBg.r, rowBg.g, rowBg.b, rowBg.a)
            end)

            -- Click to expand/collapse
            charRow:SetScript("OnClick", function()
                if expandedChar == charKey then
                    expandedChar = nil
                else
                    expandedChar = charKey
                end
                PopulateWishlistPanel(wishSearch:GetText())
            end)

            ly = ly - 26

            ----------------------------------------------------
            -- Expanded: wishlist items, on the table's own surfaces: no blue or gold bars, no gold
            -- wash, its captions the column headers' (#371)
            ----------------------------------------------------
            if isExpanded and (#wishItems > 0 or hasPrio) then
                local detailBg = CreateFrame("Frame", nil, listChild, "BackdropTemplate")
                hang(detailBg, 0, ly, 1)
                detailBg:SetBackdropColor(C.well.r, C.well.g, C.well.b, 1)

                local detailLy = -4

                -- Section label
                local secLabel = listChild:CreateFontString(nil, "OVERLAY")
                AmazingHub:ApplyFont(secLabel, nil, "colHeader")
                secLabel:SetPoint("TOPLEFT", 10, ly + detailLy)
                secLabel:SetTextColor(C.label.r, C.label.g, C.label.b)
                secLabel:SetText(string.format(L["WISHLIST  (%d)"], #wishItems))
                secLabel:Show()
                detailLy = detailLy - 16

                for _, item in ipairs(wishItems) do
                    local iRow = CreateFrame("Frame", nil, listChild, "BackdropTemplate")
                    hang(iRow, 20, ly + detailLy, 18)
                    iRow:SetBackdropColor(C.row1.r, C.row1.g, C.row1.b, C.row1.a)

                    -- Order
                    local orderStr = iRow:CreateFontString(nil, "OVERLAY")
                    AmazingHub:ApplyFont(orderStr, nil, "tableNum")
                    orderStr:SetPoint("LEFT", 8, 0)
                    orderStr:SetWidth(22)
                    orderStr:SetJustifyH("RIGHT")
                    orderStr:SetTextColor(C.textSoft.r, C.textSoft.g, C.textSoft.b)
                    orderStr:SetText("#" .. (item.order or "?"))

                    -- Item name, up to the badges on the right
                    local qColor = C.text
                    if AmazingHub.Wishlist and AmazingHub.QualityColors then
                        local q = AmazingHub.Wishlist:GetItemQuality(item.itemId)
                        qColor = AmazingHub.QualityColors[q] or C.text
                    end
                    local itemName = AmazingHub.Wishlist and AmazingHub.Wishlist:GetItemName(item.itemId) or string.format(L["Item #%s"], item.itemId or "?")
                    local itemStr = iRow:CreateFontString(nil, "OVERLAY")
                    AmazingHub:ApplyFont(itemStr, 10)
                    itemStr:SetPoint("LEFT", 34, 0)
                    itemStr:SetPoint("RIGHT", -76, 0)
                    itemStr:SetJustifyH("LEFT")
                    itemStr:SetWordWrap(false)
                    itemStr:SetTextColor(qColor.r, qColor.g, qColor.b)
                    itemStr:SetText(itemName)

                    -- OS badge
                    if item.isOffspec then
                        local osBadge = iRow:CreateFontString(nil, "OVERLAY")
                        AmazingHub:ApplyFont(osBadge, 8)
                        osBadge:SetPoint("RIGHT", -8, 0)
                        osBadge:SetTextColor(C.textSoft.r, C.textSoft.g, C.textSoft.b)
                        osBadge:SetText(L["OS"])
                    end

                    -- Officer prio badge for this item + this character
                    local itemPrios = allPrios[item.itemId]
                    if itemPrios then
                        for prioIdx, prioEntry in ipairs(itemPrios) do
                            if strlower(prioEntry.name or "") == charKey then
                                local prioBadge = iRow:CreateFontString(nil, "OVERLAY")
                                AmazingHub:ApplyFont(prioBadge, nil, "tableNum")
                                local rightOff = item.isOffspec and -28 or -8
                                prioBadge:SetPoint("RIGHT", rightOff, 0)
                                prioBadge:SetTextColor(C.text.r, C.text.g, C.text.b)
                                prioBadge:SetText("* #" .. (prioFromSite and prioEntry.order or prioIdx))
                                break
                            end
                        end
                    end

                    -- Tooltip
                    iRow:EnableMouse(true)
                    iRow:SetScript("OnEnter", function(self)
                        self:SetBackdropColor(C.rowHover.r, C.rowHover.g, C.rowHover.b, C.rowHover.a)
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetHyperlink("item:" .. (item.itemId or 0))
                        GameTooltip:Show()
                    end)
                    iRow:SetScript("OnLeave", function(self)
                        self:SetBackdropColor(C.row1.r, C.row1.g, C.row1.b, C.row1.a)
                        GameTooltip:Hide()
                    end)

                    detailLy = detailLy - 20
                end

                -- Officer prio section: items where this character has prio but may not be on wishlist
                local prioBadges = {}
                for itemId, prioList in pairs(allPrios) do
                    for prioIdx, prioEntry in ipairs(prioList) do
                        if strlower(prioEntry.name or "") == charKey then
                            table.insert(prioBadges, { itemId = itemId, order = prioFromSite and prioEntry.order or prioIdx })
                            break
                        end
                    end
                end
                if #prioBadges > 0 then
                    table.sort(prioBadges, function(a, b) return a.order < b.order end)

                    -- Section separator: a 1px line, not gold (#371)
                    detailLy = detailLy - 4
                    local prioSep = UI:CreateSeparator(listChild)
                    prioSep:SetPoint("TOPLEFT", 20, ly + detailLy)
                    prioSep:SetPoint("TOPRIGHT", -20, ly + detailLy)
                    prioSep:Show()
                    detailLy = detailLy - 5

                    local prioLabel = listChild:CreateFontString(nil, "OVERLAY")
                    AmazingHub:ApplyFont(prioLabel, nil, "colHeader")
                    prioLabel:SetPoint("TOPLEFT", 10, ly + detailLy)
                    prioLabel:SetTextColor(C.label.r, C.label.g, C.label.b)
                    prioLabel:SetText(string.format(L["OFFICIAL PRIORITY  (%d)"], #prioBadges))
                    prioLabel:Show()
                    detailLy = detailLy - 16

                    for _, badge in ipairs(prioBadges) do
                        local pRow = CreateFrame("Frame", nil, listChild, "BackdropTemplate")
                        hang(pRow, 20, ly + detailLy, 18)
                        pRow:SetBackdropColor(C.row1.r, C.row1.g, C.row1.b, C.row1.a)

                        local starStr = pRow:CreateFontString(nil, "OVERLAY")
                        AmazingHub:ApplyFont(starStr, 10, "tableNum")
                        starStr:SetPoint("LEFT", 8, 0)
                        starStr:SetWidth(32)  -- "* #12" at 10px mono needs 30px
                        starStr:SetJustifyH("RIGHT")
                        starStr:SetTextColor(C.text.r, C.text.g, C.text.b)
                        starStr:SetText("* #" .. badge.order)

                        local pName = AmazingHub.Wishlist and AmazingHub.Wishlist:GetItemName(badge.itemId) or string.format(L["Item #%s"], badge.itemId)
                        local pqColor = C.text
                        if AmazingHub.QualityColors and AmazingHub.Wishlist then
                            local q = AmazingHub.Wishlist:GetItemQuality(badge.itemId)
                            pqColor = AmazingHub.QualityColors[q] or C.text
                        end
                        local pItemStr = pRow:CreateFontString(nil, "OVERLAY")
                        AmazingHub:ApplyFont(pItemStr, 10)
                        pItemStr:SetPoint("LEFT", 40, 0)
                        pItemStr:SetPoint("RIGHT", -80, 0)
                        pItemStr:SetJustifyH("LEFT")
                        pItemStr:SetWordWrap(false)
                        pItemStr:SetTextColor(pqColor.r, pqColor.g, pqColor.b)
                        pItemStr:SetText(pName)

                        pRow:EnableMouse(true)
                        pRow:SetScript("OnEnter", function(self)
                            self:SetBackdropColor(C.rowHover.r, C.rowHover.g, C.rowHover.b, C.rowHover.a)
                            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                            GameTooltip:SetHyperlink("item:" .. (badge.itemId or 0))
                            GameTooltip:Show()
                        end)
                        pRow:SetScript("OnLeave", function(self)
                            self:SetBackdropColor(C.row1.r, C.row1.g, C.row1.b, C.row1.a)
                            GameTooltip:Hide()
                        end)

                        detailLy = detailLy - 20
                    end
                end

                local detailHeight = math.abs(detailLy) + 4
                detailBg:SetHeight(detailHeight)
                ly = ly - detailHeight - 2
            end
        end

        -- An empty list says so, left-aligned under the header (#371): it was centred.
        if count == 0 and totalCount == 0 then
            local noData = listChild:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(noData, 11)
            noData:SetPoint("TOPLEFT", listChild, "TOPLEFT", 6, ly - 6)
            noData:SetTextColor(C.textSoft.r, C.textSoft.g, C.textSoft.b)
            noData:SetText(L["No member has synced their wishlist yet.\nUse the Sync button in the My Wishlist window to send your data."])
            noData:SetJustifyH("LEFT")
            noData:Show()
            ly = ly - 40
        elseif count == 0 then
            local noMatch = listChild:CreateFontString(nil, "OVERLAY")
            AmazingHub:ApplyFont(noMatch, 11)
            noMatch:SetPoint("TOPLEFT", listChild, "TOPLEFT", 6, ly - 6)
            noMatch:SetTextColor(C.textSoft.r, C.textSoft.g, C.textSoft.b)
            noMatch:SetText(L["No character found."])
            noMatch:SetJustifyH("LEFT")
            noMatch:Show()
            ly = ly - 26
        end

        local total = 0
        for _ in pairs(guildWl or {}) do total = total + 1 end
        charCountText:SetText(string.format(L["%d / %d members"], count, total))
        listChild:SetHeight(math.abs(ly) + 20)

        -- Update status text
        if total > 0 then
            statusText:SetText(string.format(L["|cff4CFF4C%d|r members synced their wishlist"], total))
        else
            statusText:SetText(L["|cffAAAAAANo wishlist data received|r"])
        end
    end

    -- Hooked: the field shows and hides its own placeholder (#371).
    wishSearch:HookScript("OnTextChanged", function(self)
        PopulateWishlistPanel(self:GetText())
    end)

    -- Re-render when the client finishes loading a queued item (async cache population).
    -- Debounce: batch rapid arrivals into a single repopulate 0.3 s later.
    AmazingHub.Compat.RegisterEvent(parent, "GET_ITEM_INFO_RECEIVED")
    parent:SetScript("OnEvent", function(self, event)
        if event == "GET_ITEM_INFO_RECEIVED" and self:IsVisible() then
            if not self._itemInfoTimer then
                self._itemInfoTimer = true
                C_Timer.After(0.3, function()
                    self._itemInfoTimer = nil
                    if parent:IsVisible() then
                        PopulateWishlistPanel(wishSearch:GetText())
                    end
                end)
            end
        end
    end)

    parent:SetScript("OnShow", function()
        PopulateWishlistPanel(wishSearch:GetText())
    end)
end
