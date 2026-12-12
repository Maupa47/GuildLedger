-- The one-window harness (hub-checks/window-shell.lua) again, under the WoW: Forever style (#122): the same
-- layout and every check, with the client's art and palette. The Helpers' API did not change.
--
--   luajit -e 'ADDON="."' ../tests/hub-checks/window-shell-forever.lua
ADDON = ADDON or "."
STYLE = "forever"
dofile(ADDON .. "/../tests/hub-checks/window-shell.lua")
