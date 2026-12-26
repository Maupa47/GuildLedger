-- Guests (addon/AmazingHub/Features/Roster/Guest.lua): who is one, what they see and send, the way to
-- an officer and back, accepting, free seats only. Two clients in turn in one Lua state: `me` says who is playing.
-- Synthetic names only. Run by addon/tests/test_hub_roster.py.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local NOW = 1796900000            -- Thursday 2026-12-10 (week 1093)
local clock = NOW
function GetServerTime() return clock end
function GetTime() return clock end
function time() return clock end
function UnitLevel() return 60 end
function UnitClass() return "Mage", "MAGE" end
function GetRealmName() return "Realm" end
local guild = "Amazing"
function IsInGuild() return guild ~= nil end
function GetGuildInfo() return guild end
local inRaid, inGroup = false, true
function IsInRaid() return inRaid end
function IsInGroup() return inGroup end
AmazingHubDB = {}

local roster = {}
for _, r in ipairs({ { "Lead One", "WARRIOR" }, { "Tank Two", "DRUID" }, { "Heal One", "PRIEST" }, { "Heal Two", "SHAMAN" },
  { "Dps One", "MAGE" }, { "Dps Two", "ROGUE" }, { "Dps Three", "HUNTER" }, { "Dps Four", "WARLOCK" }, { "Dps Five", "PALADIN" },
  { "Cid Officer", "PRIEST" } }) do roster[#roster + 1] = r end
function GetNumGuildMembers() return #roster end
function GetGuildRosterInfo(i)
  local r = roster[i]
  return r[1], "Member", 3, 60, nil, nil, nil, nil, true, nil, r[2]
end

local published, wire, timers, tab = {}, {}, {}, nil
local me = "Cid Officer"
local officers = { ["Cid Officer"] = true }
local handlers, stored = {}, {}
local onRoster = function(name) for _, r in ipairs(roster) do if r[1] == name then return true end end return false end
local memberDB, window, made = { profile = {}, members = {} }, nil, {}
-- The fakes ask guest mode by name, as the real functions do (cleanup C4b): G() is Guest for a guest, else nil.
local function G() local g = AmazingHub.Guest; return g and g.Is() and g or nil end
AmazingHub = {
  db = memberDB,
  UI = { GetFeature = function() return nil end,
    IsFeatureAllowed = function(_, def) if G() and not G().Tab(def) then return false end return def.id ~= "broken" end,
    AllFeatures = function()
      local out = { { id = "home" }, { id = "raids" }, { id = "loot" } }
      if G() then out = G().Tabs(out) end
      return out
    end,
    ToggleMain = function() tab = "main" end,
    OnMainWindow = function(_, fn) made[#made + 1] = fn end,
    GetMainWindow = function()
      if not window then
        window = { SetActiveTab = function(_, key) key = AmazingHub.Guest.TabKey(key); tab = key; return true end,
          packSearchBox = { Hide = function(b) b.hidden = true end }, UpdateTabVisibility = function() end }
        for _, fn in ipairs(made) do fn(window) end
      end
      return window
    end },
  Colors = {},
  Compat = { PlayerName = function() return me end, RealmOffset = function() return 3600 end,
    After = function(s, fn) timers[#timers + 1] = fn end, EpochOfRealm = function() return 0 end,
    IsSecret = function() return false end, InOurGuild = onRoster },
  CommSystem = { HandleBroadcast = function(_, sender, _, channel)
    if not AmazingHub.Guest.FromGuild(sender, channel) then return end
    stored[#stored + 1] = sender
  end },
  SyncService = { OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {},
    On = function(_, dom, fn) handlers[dom] = fn end,
    Publish = function(_, dom, act, data) published[#published + 1] = { dom = dom, act = act, data = data }; return "id" end,
    GetRevision = function() return 1 end },
  Points = { Get = function() return 30 end },
  PackTour = { Start = function() if G() then return false end return "tour" end,
    MaybeStart = function() if G() then return end return "tour" end },
  LootHidden = function(key) if G() and G().LootSubHidden(key) then return true end return false end,
}
local Compat = AmazingHub.Compat
function Compat.AllowedOutbound(channel, target)
  local yes = AmazingHub.Guest and AmazingHub.Guest.Outbound(channel, target)
  if yes ~= nil then return yes end
  return channel == "GUILD" or channel == "PARTY" or channel == "RAID" or (channel == "WHISPER" and onRoster(target))
end
function Compat.SendAddonMessage(prefix, text, channel, target)
  if Compat.AllowedOutbound(channel, target) then
    wire[#wire + 1] = { prefix = prefix, text = text, channel = channel, target = target }
  end
end
function AmazingHub:GetPlayerKey(name) return name .. "-Realm" end
function AmazingHub:KeyOfRosterName(full) return full .. "-Realm" end
function AmazingHub:LocalMemberKey(key) return (key:match("^([^-]+)") or key) .. "-Realm" end
function AmazingHub:WholeRoster() return roster end
function AmazingHub:IsOfficer() if G() then return false end return officers[me] or false end
function AmazingHub:IsOfficerByName(sender) return officers[sender:match("^([^-]+)") or sender] or false end
function AmazingHub:SafeCall(fn, ...) return fn(...) end
function AmazingHub:ShowDialog() end
function AmazingHub:IsGuildButtonHijacked() if G() then return false end return true end
function AmazingHub:ToggleRoster() if G() then return G().ToggleRoster() end tab = "roster" end
function AmazingHub:MaybeShowOnboarding() if G() then return end return "wizard" end

strmatch, strfind = string.match, string.find
dofile(ADDON .. "/Libs/LibStub.lua")
dofile(ADDON .. "/Libs/LibDeflate.lua")
dofile(ADDON .. "/Libs/LibSerialize.lua")
for _, f in ipairs({ "Raids/OrgSolver", "Raids/OrgSeats", "Raids/Org", "Raids/OrgAlts", "Raids/OrgPool", "Raids/OrgPlan", "Raids/OrgDraft", "Raids/OrgNight",
                     "Roster/Guest" }) do dofile(ADDON .. "/Features/" .. f .. ".lua") end
local Org, Plan, Guest, UI = AmazingHub.Org, AmazingHub.OrgPlan, AmazingHub.Guest, AmazingHub.UI
local K = function(name) return name .. "-Realm" end

local function play(name, g) me, guild = name, g end
local function guest() play("Gil Guest", nil) end
local function boss() play("Cid Officer", "Amazing") end
local function deliver(list, sender)
  for _, m in ipairs(list) do Guest.OnAddonMessage(m.prefix, m.text, m.channel, sender) end
end
local function take(list) local out = {}; for i, m in ipairs(list) do out[i] = m; list[i] = nil end; return out end
local function run() for _, fn in ipairs(take(timers)) do fn() end end

-- 1. Who is a guest, and that a member sees nothing of it.
boss();                        check(not Guest.Is(), "a member of ours")
play("Cid Officer", "amazing"); check(not Guest.Is(), "case does not matter")
play("Gil Guest", "Others");   check(Guest.Is(), "another guild is a guest")
guest();                       check(Guest.Is(), "no guild is a guest")
GetGuildInfo = function() return nil end
play("Cid Officer", "Amazing"); check(not Guest.Is(), "a name not there yet counts as ours")
GetGuildInfo = function() return guild end
boss()
check(UI:IsFeatureAllowed({ id = "home" }) and #UI:AllFeatures() == 3 and AmazingHub:IsGuildButtonHijacked()
  and AmazingHub:IsOfficer() and AmazingHub.PackTour.Start() == "tour" and AmazingHub:MaybeShowOnboarding() == "wizard", "members as before")
AmazingHub:ToggleRoster(); check(tab == "roster", "a member's window as before")
UI:GetMainWindow():SetActiveTab("home"); check(tab == "home" and not window.packSearchBox.hidden, "a member's tabs as before")
check(Org.DB() == memberDB.org, "a member's data in the guild's")

-- 2. A guest's hub.
guest()
check(not UI:IsFeatureAllowed({ id = "home" }) and not UI:IsFeatureAllowed({ id = "settings" })
  and UI:IsFeatureAllowed({ id = "raids" }) and UI:IsFeatureAllowed({ id = "loot" }), "only raids and loot")
check(#UI:AllFeatures() == 2, "the menu too")
check(not AmazingHub:IsGuildButtonHijacked(), "J is the game's")
check(not AmazingHub.PackTour.Start() and not AmazingHub:MaybeShowOnboarding(), "no tour, no wizard")
AmazingHub:ToggleRoster(); check(tab == "main", "the window, not a guild finder")
window:SetActiveTab("home"); check(tab == "raids", "Now becomes Raids")
check(AmazingHub.RaidSubsHidden().sessions and AmazingHub.LootHidden("sub:accounts") and not AmazingHub.LootHidden("sub:rule"), "sub-tabs")
check(Org.DB() == AmazingHubDB.packGuest, "a guest's data is apart")
check(not Compat.AllowedOutbound("GUILD") and not Compat.AllowedOutbound("WHISPER", "Cid Officer") and Compat.AllowedOutbound("PARTY"), "a guest's hub is quiet")
officers["Gil Guest"] = true
check(not AmazingHub:IsOfficer(), "an officer elsewhere is none here")
officers["Gil Guest"] = nil

-- 3. Sign up; nothing is sent before.
check(not Guest.Tick() and #wire == 0, "no sign-up, no message")
local rec, why = Org.Save({ r = "D", s = 1, n = 1, w = "WWNNNNN", l = true, b = "Some Friend" })
check(rec, "saved: " .. tostring(why))
check(rec.gc == "MAGE" and rec.gl == 60 and not rec.l and rec.b == "Some Friend", "class and level, never a lead")
check(Org.Outgoing() == nil, "not in member data")
check(Guest.Tick() == "group" and #wire > 0, "into the group")
for _, m in ipairs(wire) do
  check(m.prefix == Guest.PREFIX and m.channel == "PARTY" and #m.text <= 255, "own prefix, the group, short enough")
end
local first = take(wire)
clock = clock + 60
check(not Guest.Tick(), "not again at once")

-- 4. A plain member passes it on; the officer stores it, answers; nobody else's key is taken.
take(timers); take(published)
play("Dps One", "Amazing")
deliver(first, "Gil Guest")
run()
local fwd
for _, p in ipairs(published) do if p.act == "guest" then fwd = p end end
check(fwd and fwd.data.k == K("Gil Guest") and not fwd.data.done, "passed on to the officers")
check(not Org.DB().signups[K("Gil Guest")], "a member keeps nothing")
deliver(first, "Dps Two")
run()
local n = 0
for _, p in ipairs(published) do if p.act == "guest" then n = n + 1 end end
check(n == 1, "a guild member is never a guest")
check(AmazingHub.SyncService.MEMBER_ACTIONS.org.guest and not AmazingHub.SyncService.MEMBER_ACTIONS.org.guests, "members may pass on, not accept")

boss()
take(timers); take(published)
handlers.org({ act = "guest", data = fwd.data }, "Dps One")
check(Org.DB().signups[K("Gil Guest")].rec.gc == "MAGE", "the officer has it")
local forged = Plan.Copy(fwd.data); forged.k = K("Dps Two")
handlers.org({ act = "guest", data = forged }, "Dps One")
check(not Org.DB().signups[K("Dps Two")], "a forged member is refused")
local future = Plan.Copy(fwd.data); future.k = K("Fay Future"); future.r.at = clock + 99999
handlers.org({ act = "guest", data = future }, "Dps One")
check(not Org.DB().signups[K("Fay Future")], "a time in the future is refused")
run()
check(#wire > 0 and wire[1].channel == "WHISPER" and wire[1].target == "Gil Guest", "the answer is whispered")
check(not Compat.AllowedOutbound("WHISPER", "Gil Guest"), "and the guard is closed again")
local reply = take(wire)
guest()
check(Org.StatusLine():find("It reaches the guild", 1, true), "not received yet")
deliver({ { prefix = Guest.PREFIX, text = "x", channel = "WHISPER" } }, "Bad One")
deliver(reply, "Cid Officer")
check(Org.StatusLine():find("Received by Cid Officer", 1, true) and Org.StatusLine():find("Waiting", 1, true)
  and Org.StatusLine():find("30", 1, true), "received, waiting, points: " .. Org.StatusLine())
check(Guest.DB().officers[1] == "Cid Officer", "the officer is remembered")
check(not Guest.Tick(), "answered: quiet")

-- 5. Waiting, accepted; only open seats.
boss()
local function signup(name, roles, l)
  Org.DB().signups[K(name)] = { rec = { v = 1, at = NOW - 60, ok = NOW - 60, r = roles, s = 1, n = 1, w = "WCNNNNN", l = l }, src = "own", got = NOW }
end
signup("Lead One", "TD", true); signup("Tank Two", "TD"); signup("Heal One", "HD"); signup("Heal Two", "HD")
for _, d in ipairs({ "One", "Two", "Three", "Four", "Five" }) do signup("Dps " .. d, "D") end
Org.SetLead(K("Lead One"), true)
local WEEK = Plan.WeeksNow()[2] or Plan.WeeksNow()[1] + 1
local built, cfg = Plan.PoolFor(WEEK)
check(#built.pool == 9 and #built.guests == 0 and #built.waiting == 1 and #built.gone == 0, "waiting, not gone")
check(Org.SetGuest(K("Gil Guest"), true), "accepted")
built = Plan.PoolFor(WEEK)
check(#built.guests == 1 and #built.all == 10 and #built.waiting == 0, "accepted counts")
guest(); deliver(take(wire), "Cid Officer")
check(Org.StatusLine():find("Accepted", 1, true), "the guest is told")
boss()
local draft
Plan.Propose(WEEK, "fresh", function(d) draft = d end)
for _ = 1, 10000 do if draft then break end; run() end
check(#draft.raids == 1, "one raid")
local seat = draft.raids[1].seats[#draft.raids[1].seats]
check(#draft.raids[1].seats == 10 and seat.k == K("Gil Guest"), "the guest has the tenth seat")
local _, total = Plan.Check(draft, built.all, cfg, Org.Leads())
check(total == 0, "no rule broken")
local thin = Plan.Copy(draft)
table.remove(thin.raids[1].seats, 9)
local _, bad = Plan.Check(thin, built.all, cfg, Org.Leads())
check(bad > 0, "guests do not count for the guild's minimum")
local full = Plan.Copy(draft)
full.raids[1].seats[10] = { k = K("Dps Six"), r = "D" }
check(Plan.FillGuests(full, built.guests, cfg) == 0, "no free seat, no guest")

-- 6. Published: the guest learns their own raid only, answers, and by whisper once the group is gone.
take(wire)
check(Plan.Publish(draft), "published")
local news = take(wire)
guest(); deliver(news, "Cid Officer")
local mine = Plan.Mine(WEEK)
check(#mine.seats == 1 and mine.seats[1].raid.lead == K("Lead One"), "the guest's raid and its lead")
check(#Plan.Published(WEEK).raids[1].seats == 1, "nobody else's seat")
inGroup = false
clock = clock + 120
local soon, wasSoon = 0, Guest.Soon
Guest.Soon = function(...) soon = soon + 1; return wasSoon(...) end
check(Plan.Answer(WEEK, mine.seats[1].raid.id, true) == "yes", "I'll be there")
Guest.Soon = wasSoon
check(soon == 1, "a guest's answer goes out soon")
take(wire)
check(Guest.Tick() == "whisper" and wire[1].target == "Cid Officer", "straight to the officer")
local ans = take(wire)
boss(); deliver(ans, "Gil Guest")
local a = Plan.Answers(WEEK)[mine.seats[1].raid.id][K("Gil Guest")]
check(a and a.a == "yes", "the officer has the answer")
check(#wire > 0, "and confirms")
guest(); deliver(take(wire), "Cid Officer")
check(not Guest.Tick(), "quiet again")

-- 7. Withdrawing; an answer to an older sign-up is not believed.
clock = clock + 60
check(Org.Withdraw().gc == "MAGE", "withdrawn, still marked as a guest's")
check(not Guest.OnReply({ a = "o", at = NOW, acc = true }, "Bad One"), "an answer to another sign-up")
clock = clock + 60
check(Guest.Tick() == "whisper", "told")
local off = take(wire)
boss(); deliver(off, "Gil Guest")
check(Org.DB().signups[K("Gil Guest")].rec.off, "the officer knows")

-- 8. Member data only from the guild.
AmazingHub.CommSystem:HandleBroadcast("Gil Guest", {}, "WHISPER")
AmazingHub.CommSystem:HandleBroadcast("Dps One", {}, nil)
AmazingHub.CommSystem:HandleBroadcast("New Member", {}, "GUILD")
check(#stored == 2 and stored[1] == "Dps One", "a stranger's member data is dropped")

-- 8b. A guest in the group hears its own points when they change.
do
  boss(); Guest._Reset(); take(wire)
  local pts, lead = 30, true
  local get = AmazingHub.Points.Get
  AmazingHub.Points.Get = function() return pts end
  Compat.GroupRoster = function() return { [K("Gil Guest")] = true, ["~Gil"] = true, [K("Tank Two")] = true } end
  UnitIsGroupLeader = function() return lead end
  inGroup = true
  check(Guest.TellPoints() == 1 and #wire > 0, "told, only the guest's")
  local msgs = take(wire)
  guest(); deliver(msgs, "Cid Officer")
  check(Guest.DB().info[K("Gil Guest")].pts == 30, "the guest heard it")
  boss(); check(Guest.TellPoints() == 0 and #wire == 0, "unchanged: silent")
  pts = 0; check(Guest.TellPoints() == 1, "changed")
  msgs = take(wire); guest(); deliver(msgs, "Cid Officer")
  check(Guest.DB().info[K("Gil Guest")].pts == 0, "the new balance")
  boss(); pts = 10; lead = false; check(Guest.TellPoints() == 0, "one officer speaks"); lead = true
  guest(); check(Guest.TellPoints() == 0, "a guest never does")
  Guest.OnPoints({ p = { ["Gil Guest"] = "x" } }); check(Guest.DB().info[K("Gil Guest")].pts == 0, "nonsense is dropped")
  AmazingHub.Points.Get = get
  boss(); take(wire)
end

-- 9. The guest joins the guild: the sign-up comes along, as a member's.
guest(); clock = clock + 60
check(Org.Save({ r = "D", s = 1, n = 1, w = "WWNNNNN" }), "signed up again")
play("Gil Guest", "Amazing")
local m = Org.DB().mine[K("Gil Guest")]
check(m and not m.gc and not m.gl and not AmazingHubDB.packGuest.mine[K("Gil Guest")], "moved over")
print("ok")
