-- Cleanup C4b step 3 (Pack): what Pack adds to other files' functions, through the real functions, with the whole hub
-- loaded in the order of its TOC (addon/tests/test_toc_load.py's loader, toc_stub.lua). Pack's steps used to wrap those
-- functions from outside; these checks hold before and after they moved inside them. Run by test_hub_pack.py, after
-- the load: replaces the stub's frames with ones that remember their scripts and hooks.

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- ── Frames that remember ─────────────────────────────────────────────────
local function noop() end
local function zero() return 0 end
local made = {}
local frame
local METHODS = {}
function METHODS:SetScript(k, fn) self.scripts[k] = fn; self.hooks[k] = {} end
function METHODS:GetScript(k) return self.scripts[k] end
function METHODS:HookScript(k, fn) local h = self.hooks[k] or {}; self.hooks[k] = h; h[#h + 1] = fn end
function METHODS:Show() self.shown = true; self:Fire("OnShow") end
function METHODS:Hide() self.shown = false end
function METHODS:SetShown(v) if v then self:Show() else self:Hide() end end
function METHODS:IsShown() return self.shown end
function METHODS:IsVisible() return self.shown end
function METHODS:SetToplevel(v) self.top = v end
function METHODS:Raise() self.raised = (self.raised or 0) + 1 end
function METHODS:SetText(t) self.text = t end
function METHODS:GetText() return self.text end
function METHODS:GetParent() return self.parent end
function METHODS:SetAllPoints(t) self.allPoints = t end
function METHODS:GetChildren() return unpack(self.kids) end
function METHODS:GetRegions() return unpack(self.regions) end
function METHODS:SetHeight(h) self.h = h end
function METHODS:GetHeight() return self.h or 0 end
function METHODS:GetStringHeight() return 14 end
function METHODS:Fire(k, ...)
  if self.scripts[k] then self.scripts[k](self, ...) end
  for _, fn in ipairs(self.hooks[k] or {}) do fn(self, ...) end
end
local function region(parent, kind)
  local o = frame(parent, kind)
  if parent then parent.regions[#parent.regions + 1] = o end
  return o
end
METHODS.CreateFontString = function(self) return region(self, "FontString") end
METHODS.CreateTexture = function(self) return region(self, "Texture") end
METHODS.CreateMaskTexture = function(self) return region(self, "Texture") end
METHODS.CreateAnimationGroup = function(self) return frame(nil, "AnimationGroup") end
METHODS.CreateAnimation = function(self) return frame(nil, "Animation") end
frame = function(parent, kind)
  local o = { parent = parent, kind = kind, shown = true, scripts = {}, hooks = {}, kids = {}, regions = {}, text = "" }
  setmetatable(o, { __index = function(_, k)
    if METHODS[k] then return METHODS[k] end
    if type(k) ~= "string" or not k:match("^%u") then return nil end
    if k:match("^Get.*Width$") or k:match("^Get.*Height$") then return zero end
    return noop
  end })
  made[#made + 1] = o
  return o
end
function CreateFrame(kind, name, parent)
  local f = frame(parent, kind)
  if parent and parent.kids then parent.kids[#parent.kids + 1] = f end
  if name then _G[name] = f end
  return f
end
UIParent = frame(nil, "Frame")
UIFrameFadeIn = noop
local chat = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
local clock = 1000
function GetTime() return clock end

local A, UI = AmazingHub, AmazingHub.UI
A.db = { settings = { officerMaxRank = 1 }, members = {}, altLinks = {} }

-- ── 1. Chat stays quiet unless the player just did something (Print, /amazing, buttons, checkboxes) ──
A:Print("unasked")
check(#chat == 0, "nothing in chat the player did not ask for")
A.UserActed()
A:Print("asked")
check(#chat == 1 and chat[1]:find("asked", 1, true), "the answer to something the player just did shows")
clock = clock + 10
A:Print("later")
check(#chat == 1, "a moment later it is quiet again")
pcall(SlashCmdList.AMAZINGHUB, "zzz-no-such-command")
local before = #chat
A:Print("after a command")
check(#chat == before + 1, "a typed /amazing command counts as the player acting")
clock = clock + 10
A.db.settings.chatMessages = true
A:Print("switched on")
check(chat[#chat]:find("switched on", 1, true), "with chat messages on, it speaks")
A.db.settings.chatMessages = nil

local function lastHook(f, k) local h = f.hooks[k]; return h and h[#h] end
local parent = CreateFrame("Frame")
local btn = UI:CreateButton(parent, "A button", 80, 20)
check(lastHook(btn, "OnMouseDown") == A.UserActed, "a click on a hub button counts, after the button's own steps")
local box = UI:CreateCheckbox(parent, "A switch", 18)
check(box.checkbox and lastHook(box.checkbox, "OnMouseDown") == A.UserActed, "a click on a hub checkbox counts")

-- ── 2. Popups and the main window come to the front; a window closed folded opens whole ──
local popup = CreateFrame("Frame")
check(UI:StylePopup(popup) == popup, "StylePopup still gives the frame back")
check(popup.top == true, "a styled popup is top-level")
local raised = popup.raised or 0
popup:Hide(); popup:Show()
check((popup.raised or 0) == raised + 1, "and comes to the front when shown")

local main = CreateFrame("Frame")
main:Hide()
main.band, main.folds = "bar", 0
function main:ToggleCollapsed() self.folds = self.folds + 1; self.band = "full" end
A.RosterFrame = main
local getMain = UI.GetMainWindow
UI.GetMainWindow = function() return main end
A.db.settings.window = { collapsed = true }
UI:ToggleMain()
check(main.shown and main.folds == 1 and main.top == true, "closed while folded: opens whole and in front")
UI:ToggleMain()
check(not main.shown, "the second toggle closes it")
A.db.settings.window = nil
UI:ToggleMain()
check(main.shown and main.folds == 1 and A.db.settings.window == nil, "not folded: left as it is, nothing saved")
local late = CreateFrame("Frame", "AmazingHubWishlistFrame")
UI:ToggleMain(); UI:ToggleMain()
check(late.top == true, "a hub window made later is brought forward on the next toggle")
UI.GetMainWindow = getMain
A.RosterFrame = nil

-- ── 3. Guild chat defaults once, before the chat annotation starts ──
A.db.chatTweaks = { classIcon = true }
local seenAtStart
local registerFilters = A.ChatTweaks._RegisterFilters
A.ChatTweaks._RegisterFilters = function() seenAtStart = A.db.chatTweaks.enabled end   -- where the start reads them
pcall(A.ChatTweaks.Initialize, A.ChatTweaks)
A.ChatTweaks._RegisterFilters = registerFilters
local c = A.db.chatTweaks
check(c.enabled == true and c.classIcon == false and c.level == true and c.altTag == true and c.altShort == true
  and A.db.settings.packChatDefaults == 3, "the guild's chat defaults, once")
check(seenAtStart == true, "set before the chat annotation starts")
c.enabled, c.level = false, false
pcall(A.ChatTweaks.Initialize, A.ChatTweaks)
check(c.enabled == false and c.level == false, "what the player changed afterwards stays")

-- ── 4. The short alt tag knows the officers' points alt list ──
A.db.members = { ["Ann Brook-Realm"] = { name = "Ann Brook" }, ["Ann Alt-Realm"] = { name = "Ann Alt" } }
A.db.points = { config = { packAlts = { ["Ann Alt"] = "Ann Brook" } } }
local AR = A.AltRoster
check(AR:ShortTag("Ann Brook-Realm") == "[M]", "the owner of shared points is a main")
check(AR:ShortTag("Ann Alt-Realm") == "[Ann Brook]", "an alt in the list shows its owner")
check(AR:ShortTag("Zed-Realm") == nil, "someone in neither list has no tag")
check(AR:ShortTag("Ann Alt-Realm", {}) == nil, "links given by the caller: only those count")
A.db.altLinks = { ["Ann Alt-Realm"] = "Ann Other-Realm" }
check(AR:ShortTag("Ann Alt-Realm") == "[Ann Other]", "a member's own link comes first")
A.db.altLinks = {}

-- ── 5. Officers are ranks 0 to 3, set when the modules start ──
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTicker = noop, NewTimer = noop }
function IsInGuild() return true end
function GetGuildInfo() return "Amazing", "Master", 0 end
local sent = {}
A.SetOfficerMaxRank = function(self, n) sent[#sent + 1] = n; self.db.settings.officerMaxRank = n end
A.db.settings.officerMaxRank, A.db.settings.officerMaxRankAt = 1, nil
pcall(A.InitModules, A)
check(A.db.settings.officerMaxRank == 3 and A.db.settings.packOfficers3 == true, "start-up moves the officers to 0-3")
for _, fn in ipairs(timers) do pcall(fn) end
check(A.db.settings.packOfficers3Sent == true, "the guild master's client sends it once")

-- ── 6. Settings: the pack's sections, fold-out headings, the search index (UI/SettingsPanel.lua + SettingsPlus) ──
local function visible(o, top)
  local p = o
  while p and p ~= top do if not p.shown then return false end p = p.parent end
  return p == top
end
local function find(top, text)
  for i = #made, 1, -1 do
    local o = made[i]
    if type(o.text) == "string" and o.text == text and visible(o, top) then return o end
  end
end
local function clickArea(fs)
  for i = #made, 1, -1 do local o = made[i]; if o.kind == "Button" and o.allPoints == fs then return o end end
end
local host = CreateFrame("ScrollFrame")
local content = CreateFrame("Frame", nil, host)
local F = A:RefreshSettingsPanel(content, "chat")
check(type(F) == "table" and type(F.rows) == "table", "a Settings page is a Form")
local ours = find(content, "+  Chat messages") or find(content, "-  Chat messages")
check(ours, "the pack's Chat messages section is on the Chat page, with a fold-out heading")
local first = F.__amzHeads and F.__amzHeads[1]
check(first and find(content, "-  " .. first.title), "the page's first section starts open")
check(find(content, "+  Chat messages"), "the others start closed")
local SWITCH = "Show chat messages from the Amazing Forever Guild Pack"
check(not find(content, SWITCH), "a closed section's switches are hidden")
local area = clickArea(ours)
check(area and area.shown, "a heading's click area is shown with it")
area:Fire("OnClick")
check(find(content, "-  Chat messages") and A.db.settings.openSections["Chat messages"] == true,
  "a click opens the section and it is remembered")
check(find(content, SWITCH), "and its switches show")
local again = A:RefreshSettingsPanel(content, "chat")
check(again == F, "a refresh of the same page builds nothing new")
local heads = 0
for _, h in ipairs(F.__amzHeads) do if h.title == "Chat messages" then heads = heads + 1 end end
check(heads == 1, "the pack's sections are added once per Form")
local headRow
for _, r in ipairs(F.rows) do if r.obj == ours then headRow = r end end
local headShown = headRow.shown
headRow.shown = function() return false end
F:Layout()
check(not ours.shown and not area.shown, "a heading hidden by the page hides its click area")
headRow.shown = headShown
F:Layout()
check(ours.shown and area.shown, "and shows it again with the heading")

local iface = CreateFrame("Frame", nil, host)
A:RefreshSettingsPanel(iface, "interface")
check(find(iface, "+  World map"), "the World map section is on the Interface page")
local found = false
for _, e in ipairs(A.SettingsPlus.Index()) do
  if e.page == "chat" and e.section == "Chat messages" and e.label ~= "Chat messages" then found = true end
end
check(found, "the title bar's search finds the switches of a built page")

-- ── 7. A hub whisper opens the hub's own box, never the game's chat box (Features/Pack/WhisperBox.lua) ──
local shownDialogs, typedLines = {}, {}
local showDialog, inGuild, chatOpen = A.ShowDialog, A.Compat.InOurGuild, ChatFrame_OpenChat
A.ShowDialog = function(_, which, a, _, data) shownDialogs[#shownDialogs + 1] = { which = which, a = a, data = data }; return {} end
A.Compat.InOurGuild = function(n) return n == "Ana Lima" or n == "Ana-Lima" end
ChatFrame_OpenChat = function(line) typedLines[#typedLines + 1] = line end
local surnames = A.Client.has.surnames
A.Client.has.surnames = true
check(A:OpenWhisper("Ana Lima-Realm", "Can you craft it?") == true, "a whisper to a member opens")
local d = shownDialogs[1]
check(d and d.which == "PACK_WHISPER" and d.a == "Ana Lima" and d.data.text == "Can you craft it?",
  "in the hub's own whisper box, the realm dropped, the text typed in")
A:OpenWhisper("Stranger", "hi")
check(shownDialogs[2] and shownDialogs[2].which == "PACK_WHISPER_TYPE", "someone outside the guild: the line to type")
check(A:OpenWhisper("") == false and #shownDialogs == 2, "no name: nothing opens")
check(#typedLines == 0, "nothing is written into the game's chat box")
A.ShowDialog = function() return nil end
check(A:OpenWhisper("Ana Lima") == false, "the answer is the whisper box's: no box shown, no whisper opened")
A.ShowDialog, A.Compat.InOurGuild, ChatFrame_OpenChat, A.Client.has.surnames = showDialog, inGuild, chatOpen, surnames

return "ok"
