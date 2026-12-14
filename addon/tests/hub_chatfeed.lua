-- The guild chat feed's grouping (Guild > Chat and the Now tab's Guild chat card), run against the real
-- Features/Guild/CommunityPanel.lua.
--
-- The feed folds its lines into one card per run of lines from one speaker. The function that does it,
-- `groupLog` with its `GROUP_WINDOW`, came word for word from Modules/AllianceChat.lua when cleanup C3 step 3c
-- (2026-12-13) removed the alliance. These are the four cases of the self-test it had there
-- (alliancechat.group_log), so the feed groups exactly as before.
--
-- The panel needs the whole window to load, so this cuts the two pieces out of the file and runs only them.
-- Run by addon/tests/test_hub_guild.py (test_guild_chat_feed_groups_lines). Exits 1 on the first failed check.
ADDON = ADDON or "."

local checks = 0
local function check(cond, what)
  checks = checks + 1
  if not cond then
    io.stderr:write("FAIL: " .. what .. "\n")
    os.exit(1)
  end
end

local fh = assert(io.open(ADDON .. "/Features/Guild/CommunityPanel.lua", "rb"))
local src = fh:read("*a")
fh:close()
local piece = src:match("\n(local GROUP_WINDOW = 300\n.-\nlocal function groupLog%(log, window%)\n.-\nend)\n")
check(piece ~= nil, "Features/Guild/CommunityPanel.lua holds GROUP_WINDOW and groupLog")
check(select(2, src:gsub("groupLog%(log, GROUP_WINDOW%)", "")) == 1, "and the feed groups its log with them")
check(not src:find("AmazingHub.AllianceChat", 1, true), "nothing in the panel asks for the removed alliance chat")
local chunk = assert(loadstring(piece .. "\nreturn groupLog, GROUP_WINDOW", "groupLog"))
local G, WINDOW = chunk()
check(WINDOW == 300, "lines within 5 minutes fold together")

-- ── 1. One speaker without interruption folds; a new speaker or a system line breaks the run ──
local log = {
  { t = 100, n = "Ann", g = "GA", m = "oi" },
  { t = 120, n = "Ann", g = "GA", m = "alguem de kara" },   -- folds in
  { t = 130, n = "Bob", g = "GB", m = "eu vou" },           -- new speaker
  { t = 140, n = "Ann", g = "GA", m = "fechou" },           -- Ann again, new block
  { t = 150, sys = "info", m = "GC entrou" },
  { t = 160, n = "Ann", g = "GA", m = "bora" },
}
local out = G(log, 300)
check(#out == 5, "expected 5 blocks, got " .. #out)
check(#out[1].lines == 2, "same speaker in window must fold")
check(out[1].lines[2] == "alguem de kara", "folded text lost")
check(out[2].name == "Bob", "speaker change must break the run")
check(out[3].name == "Ann" and #out[3].lines == 1, "return after Bob")
check(out[4].sys == "info", "system line must stand alone")
check(out[5].name == "Ann" and #out[5].lines == 1, "system line must break the run")

-- ── 2. Outside the window the same speaker starts a fresh block ──
local far = G({
  { t = 100, n = "Ann", g = "GA", m = "a" },
  { t = 500, n = "Ann", g = "GA", m = "b" },
}, 300)
check(#far == 2, "window not enforced")

-- ── 3. The same name in a different guild is a different person ──
local twins = G({
  { t = 100, n = "Ann", g = "GA", m = "a" },
  { t = 110, n = "Ann", g = "GB", m = "b" },
}, 300)
check(#twins == 2, "guild change must break the run")

-- ── 4. No log ──
check(#G(nil, 300) == 0, "nil must not error")

print(("chat feed: %d checks passed"):format(checks))
