"""The raid lead window (addon/AmazingHub/Features/RaidLead)."""


def test_raid_lead_window():
    """Who lacks which buff, the lines for the raid's chat, the planned assistants, the window and what a fight stops."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_raidlead.lua") == "ok"
