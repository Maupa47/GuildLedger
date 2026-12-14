"""Amazing Hub, Features/Leadership: the officers' tools.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from test_hub import HUB, _luajit


def test_rank_arrows_only_below_your_own_rank():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { db = {}, L = setmetatable({}, { __index = function(_, k) return k end }) }
        myRank = 2
        function GetGuildInfo() return "G", "Officer", myRank end
        function GuildControlGetNumRanks() return 6 end
    """)
    lua.execute((HUB / "Features/Leadership/GuildManager.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local GM, o = AmazingHub.GuildManager, {}
        for r = 0, 5 do o[#o + 1] = r .. (GM:MayPromote(r) and "P" or "") .. (GM:MayDemote(r) and "D" or "") end
        myRank = nil
        o[#o + 1] = tostring(GM:MayPromote(4)) .. tostring(GM:MayDemote(4))
        return table.concat(o, " ")
    end)()""")
    # rank 2 (you) may move 3 down, 4 and 5 up; 3 cannot go up to your rank; 5 is the lowest: no demote
    assert out == "0 1 2 3D 4PD 5P falsefalse"
