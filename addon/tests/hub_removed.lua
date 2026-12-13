-- Messages of features the cleanup removed (docs/dev/cleanup-instructions.md, C3 step 3, item 4), run against the
-- real Core/Core.lua, Core/Compat.lua, Core/Utils.lua, Modules/SyncService.lua and Libs/LibAmzHubMesh.lua on a
-- WoW: Forever stub client.
--
-- A client of the last release can still send them. What this holds: each one is dropped without an error,
-- nothing is saved and nothing is sent back, while a domain that still has a handler is delivered on the same path.
--
-- C3 step 3b (2026-12-12): Modules/Founding.lua published `founding` (acts set and suggest; officers, over GUILD)
-- and `foundingSelf` (act join; any member, over GUILD). Neither asked for an acknowledgement.
-- C3 step 3c (2026-12-13): the alliance published `alliance` (act snap: a bridge's copy of an allied guild's data,
-- over GUILD), `allyboard` (post, remove), `allyhide` (add) and `allylink` (set; ask and have by any member), and
-- spoke to allied guilds by whisper on the mesh's prefix `AmzHubAlly` (Libs/LibAmzHubMesh.lua).
-- C3 step 3d (2026-12-13): the recruiting network sent the CommSystem codes WI and WC (the officers' welcome race),
-- RI (the recruitment ad) and RE (each member's engagement stats), all over GUILD, and spoke on the mesh's prefixes
-- `AmzHubRecruit` (beacon, gossip, join requests) and `AmzHubCraft` (the realm-wide crafter search). It used no
-- SyncService domain.
-- C3 step 3e (2026-12-13): the hub's own guild map (Modules/GuildMap.lua) had the CommSystem code MP for a member's
-- position, over GUILD. Every release of the pack had its sending and reading switched off (GuildLedger shares
-- positions), so none should arrive; should one, it is ignored too.
--
-- Run by addon/tests/test_hub.py (test_messages_of_removed_features_are_dropped). Exits 1 on the first failed check.
ADDON = ADDON or "."

local checks = 0
local function check(cond, what)
  checks = checks + 1
  if not cond then
    io.stderr:write("FAIL: " .. what .. "\n")
    os.exit(1)
  end
end

local NOW = 1794139200
local sent, store, errors = {}, {}, {}

DEFAULT_CHAT_FRAME = { AddMessage = function() end }
function CreateFrame()
  local f = {}
  function f:RegisterEvent() end
  function f:SetScript() end
  return f
end
function hooksecurefunc() end
function GetBuildInfo() return "1.60.1", "70205", "", 16001 end
WOW_PROJECT_BURNING_CRUSADE_CLASSIC, WOW_PROJECT_ID = 5, 99
function UnitFullName() return "Chaupa", "Costa" end
C_PlayerInfo = { ShouldDisplaySurname = function() return true end }
function UnitClass() return "Shaman", "SHAMAN" end
function GetRealmName() return "Normal" end
function GetNormalizedRealmName() return "Normal" end
function GetServerTime() return NOW end
function GetTime() return 1 end
time = os.time
function IsInGuild() return true end
C_Timer = { After = function() end, NewTicker = function() end }
Enum = { SendAddonMessageResult = {} }
local registry = {}
LibStub = setmetatable({ NewLibrary = function(_, n) registry[n] = registry[n] or {}; return registry[n] end,
  GetLibrary = function(_, n) return registry[n] end },
  { __call = function(_, n) registry[n] = registry[n] or {}; return registry[n] end })
-- The wire's serializer, as journal.lua stands it in: a message is its table, kept by number.
LibStub("AmazingHub-LibSerialize").Serialize = function(_, t) store[#store + 1] = t; return tostring(#store) end
LibStub("AmazingHub-LibSerialize").Deserialize = function(_, s) return store[tonumber(s)] ~= nil, store[tonumber(s)] end

AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }), VERSION = "test" }
dofile(ADDON .. "/Core/Core.lua")
dofile(ADDON .. "/Core/Compat.lua")
dofile(ADDON .. "/Core/Utils.lua")
dofile(ADDON .. "/Modules/SyncService.lua")
local G = AmazingHub
G.CommSystem = { SendMessage = function(_, _, payload) sent[#sent + 1] = store[tonumber(payload)] end }
G.db = { members = {}, settings = {}, profile = {} }
G.RecordError = function(_, msg) errors[#errors + 1] = tostring(msg) end
local officer = true
G.IsOfficerByName = function() return officer end
G.SyncService:Initialize()
local S = G.SyncService

local function keys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = tostring(k) end
  table.sort(out)
  return table.concat(out, ",")
end

local seq = 0
local function receive(sender, dom, act, data, rev)
  seq = seq + 1
  local raw = LibStub("AmazingHub-LibSerialize"):Serialize({ v = 2, id = "OLD" .. seq, dom = dom, act = act, data = data,
    rev = rev, pv = 1, src = "local" })
  return pcall(S.OnEnvelope, S, sender, raw, "GUILD")
end

-- ── The path is live: a domain with a handler gets its message ─────────────
local got
S:On("cleanupcontrol", function(env) got = env.act end)
check(receive("Mira Thornwood", "cleanupcontrol", "ping", {}) and got == "ping", "a domain with a handler is delivered")
S.handlers.cleanupcontrol = nil

-- ── The founding (C3 step 3b) ───────────────────────────────────────────────
check(S.handlers.founding == nil and S.handlers.foundingSelf == nil, "nothing listens for the founding any more")
local before, sentBefore = keys(G.db), #sent
local founding = { foundedAt = NOW - 30 * 86400, source = "declared", recordedAt = NOW - 29 * 86400, windowDays = 14,
  manual = {}, revision = 3 }
check(receive("Old Officer", "founding", "set", { founding = founding }, 3), "an officer's founding (set) raises no error")
check(receive("Old Officer", "founding", "suggest", { foundedAt = NOW - 31 * 86400 }), "an officer's suggestion raises no error")
check(receive("Old Member", "foundingSelf", "join", { joinedAt = NOW - 28 * 86400, src = "roster" }),
  "a member's join date raises no error")
officer = false
check(receive("Old Member", "founding", "set", { founding = founding }, 4), "a member's founding (refused) raises no error")
officer = true
check(#errors == 0, "no error was recorded: " .. table.concat(errors, " | "))
check(keys(G.db) == before, "nothing was saved: " .. keys(G.db))
check(G.db.founding == nil and G.db.foundingJoins == nil and G.db.foundingSuggested == nil, "no founding in the saved data")
check(#sent == sentBefore, "and nothing was sent back")

-- ── The alliance (C3 step 3c) ───────────────────────────────────────────────
for _, dom in ipairs({ "alliance", "allyboard", "allyhide", "allylink" }) do
  check(S.handlers[dom] == nil, "nothing listens for " .. dom .. " any more")
end
before, sentBefore = keys(G.db), #sent
local snap = { guild = "Outra Guilda", domain = "roster", rev = NOW - 60,
  data = { { n = "Ann Lee", c = "MAGE", l = 60 }, { n = "Bob Ray", c = "PRIEST", l = 58 } } }
local post = { id = "6AF0A3C00001", text = "Raid on Friday", by = "Old Officer", ts = NOW - 30 }
check(receive("Old Officer", "alliance", "snap", snap), "a bridge's copy of an allied guild (alliance snap) raises no error")
check(receive("Old Officer", "allyboard", "post", { post = post }), "an ambassador's board post raises no error")
check(receive("Old Officer", "allyboard", "remove", { id = post.id }), "taking it down raises no error")
check(receive("Old Officer", "allyhide", "add", { n = "Spam Bot", m = "cheap gold" }), "a hidden chat line raises no error")
check(receive("Old Officer", "allylink", "set", { line = "AMZ-BR-7Q2K", rev = NOW, by = "Old Officer" }, NOW),
  "an officer's alliance code (allylink set) raises no error")
officer = false
check(receive("Old Member", "allylink", "ask", { rev = 0 }), "a member asking for the code raises no error")
check(receive("Old Member", "allylink", "have", { line = "AMZ-BR-7Q2K", rev = NOW, by = "Old Officer" }),
  "a member relaying it raises no error")
check(receive("Old Member", "alliance", "snap", snap), "a member's snapshot raises no error")
check(receive("Old Member", "allyboard", "post", { post = post }), "a member's board post (refused) raises no error")
officer = true
check(#errors == 0, "no error was recorded: " .. table.concat(errors, " | "))
check(keys(G.db) == before, "nothing was saved: " .. keys(G.db))
for _, k in ipairs({ "alliance", "allianceData", "allianceBoard", "alliancePrefs", "allianceChatLog", "allianceHidden",
                     "allianceLink", "allianceLinkLearned", "allianceLinkBlocked" }) do
  check(G.db[k] == nil, "no " .. k .. " in the saved data")
end
check(#sent == sentBefore, "and nothing was sent back")

-- The allied guilds' own whispers, on the mesh's prefix: nothing registers it any more, so the game does not hand it
-- to this client; and should a message arrive anyway, the mesh drops a prefix that has no handler.
dofile(ADDON .. "/Libs/LibAmzHubMesh.lua")
local M = AmzHubMesh
check(M and M.handlers and M.handlers.AmzHubAlly == nil, "nothing registers the alliance's prefix AmzHubAlly")
for _, dist in ipairs({ "WHISPER", "GUILD" }) do
  check(pcall(M._onReceive, "AmzHubAlly", "EVT|signup|1", dist, "Old Ally"), "an allied whisper (" .. dist .. ") raises no error")
end
check(#errors == 0 and keys(G.db) == before and #sent == sentBefore, "and changes nothing")

-- ── The recruiting network (C3 step 3d) ────────────────────────────────────
-- Its four CommSystem codes, through the real Modules/CommSystem.lua: the message is read as far as its type, which
-- nothing handles any more, and goes no further.
LibStub("LibDeflate").DecodeForWoWAddonChannel = function(_, s) return s end
LibStub("LibDeflate").DecompressDeflate = function(_, s) return s end
G.CommSystem = nil
dofile(ADDON .. "/Modules/CommSystem.lua")
local CS = G.CommSystem
CS.pendingMessages = CS.pendingMessages or {}
local commSent = 0
CS.SendMessage = function() commSent = commSent + 1 end
CS.Broadcast = function() commSent = commSent + 1 end
before = keys(G.db)
for code, name in pairs({ WI = "WELCOME_INTENT", WC = "WELCOME_CLAIM", RI = "RECRUIT_INFO", RE = "RECRUIT_STATS" }) do
  check(CS.MSG_TYPES[name] == code, code .. " stays reserved under its name")
  for _, who in ipairs({ "Old Officer", "Old Member" }) do
    G.State.comm.recvKind = nil
    check(pcall(CS.OnMessageReceived, CS, "S:" .. code .. ":Xayide Kholin", "GUILD", who), code .. " from " .. who .. " raises no error")
    check(G.State.comm.recvKind == code, code .. " was read as far as its type")
  end
end
check(G.Recruitment == nil and G.RecruitEngagement == nil, "nothing of the recruiting network was started")
check(#errors == 0 and keys(G.db) == before and commSent == 0, "and nothing was recorded, saved or sent back")

-- Its two mesh prefixes: nothing registers them, so the game does not hand them to this client; should one arrive
-- anyway, the mesh drops a prefix that has no handler.
for prefix, payload in pairs({ AmzHubRecruit = "CRB|ad1|3|Outra Guilda|1", AmzHubCraft = "CC1|Q|1234|q1" }) do
  check(M.handlers[prefix] == nil, "nothing registers " .. prefix)
  for _, dist in ipairs({ "WHISPER", "GUILD", "PARTY", "YELL" }) do
    check(pcall(M._onReceive, prefix, payload, dist, "Old Recruiter"), prefix .. " (" .. dist .. ") raises no error")
  end
end
check(#errors == 0 and keys(G.db) == before and #sent == sentBefore and commSent == 0, "and changes nothing")


-- ── The hub's own guild map (C3 step 3e) ────────────────────────────────────
-- Its CommSystem code, through the same real Modules/CommSystem.lua: read as far as its type, and no further.
before = keys(G.db)
check(CS.MSG_TYPES.MAP_POS == "MP", "MP stays reserved under its name")
for _, dist in ipairs({ "GUILD", "WHISPER", "PARTY" }) do
  G.State.comm.recvKind = nil
  check(pcall(CS.OnMessageReceived, CS, "S:MP:1453", dist, "Old Member"), "MP (" .. dist .. ") raises no error")
  check(G.State.comm.recvKind == "MP", "MP (" .. dist .. ") was read as far as its type")
end
check(G.GuildMap == nil and G.db.mapPeers == nil and G.db.guildMapPrefs == nil, "no guild map was started or saved")
check(#errors == 0 and keys(G.db) == before and #sent == sentBefore and commSent == 0, "and changes nothing")

print(("removed messages: %d checks passed"):format(checks))
