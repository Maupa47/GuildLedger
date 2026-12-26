-- The game's Propose on given sign-ups, for the comparison with the website's planner (web/tests/test_planner_game.py):
-- the real Org.lua, OrgPool.lua, OrgSolver.lua and OrgPlan.lua with the default settings, put together as OrgDraft.lua's
-- Plan.Propose does. Returns propose(signups, roster, leads, satout, week, now, strikes, links) -> the draft.
ADDON = ADDON or "."
function GetServerTime() return 0 end
function time() return 0 end
function IsInGuild() return true end
AmazingHub = {
  db = { profile = {}, members = {} },
  UI = { GetFeature = function() return nil end }, Colors = {}, Calendar = {},
  Compat = { PlayerName = function() return "Cid Officer" end, RealmOffset = function() return 3600 end, After = function() end },
  SyncService = { OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {}, On = function() end, Publish = function() end },
}
function AmazingHub:IsOfficer() return true end
function AmazingHub:IsOfficerByName() return true end
function AmazingHub:SafeCall(fn, ...) return pcall(fn, ...) end
for _, file in ipairs({ "Org", "OrgAlts", "OrgPool", "OrgSolver", "OrgSeats", "OrgPlan" }) do dofile(ADDON .. "/Features/Raids/" .. file .. ".lua") end
local Org, Pool, Solver, Plan = AmazingHub.Org, AmazingHub.OrgPool, AmazingHub.OrgSolver, AmazingHub.OrgPlan

return function(signups, roster, leads, satout, week, now, strikes, links)
  local cfg, checked = {}, {}
  for k, v in pairs(Org.DEFAULTS) do cfg[k] = v end
  for key, rec in pairs(signups) do
    checked[key] = { rec = assert(Org.Validate(rec), "the hub refuses the sign-up of " .. key) }
  end
  local built = Pool.Build(checked, roster, {}, leads, cfg, Org.WeekKeys(week), now, {}, links)
  local sat, bad = {}, {}
  for key in pairs(satout) do sat[links and links[key] or key] = true end
  for key, n in pairs(strikes or {}) do bad[links and links[key] or key] = n end
  for _, p in ipairs(built.pool) do p.satout, p.strikes = sat[p.player] or false, bad[p.player] or 0 end
  local input = Pool.SolverSettings(cfg)
  input.players, input.mode, input.seed = built.pool, "fresh", week
  local draft = Plan.FromResult(Solver.Solve(input), week, "fresh")
  local byId = {}
  for _, p in ipairs(built.all) do byId[p.id] = p end
  Plan.SetWindows(draft, byId, cfg)
  return draft
end
