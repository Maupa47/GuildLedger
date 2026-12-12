-- Settings in six sub-tabs (hub-checks/settings-panel.lua) again, under the WoW: Forever style: the same
-- pages and every check, with the client's art, palette and font.
--
--   luajit -e 'ADDON="."' ../tests/hub-checks/settings-panel-forever.lua
ADDON = ADDON or "."
STYLE = "forever"
dofile(ADDON .. "/../tests/hub-checks/settings-panel.lua")
