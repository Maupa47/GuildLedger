"""Amazing Hub, Features/Guild: the Guild tab (its chat feed).
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_guild_chat_feed_groups_lines():
    """The guild chat feed's grouping, copied from the removed AllianceChat into Features/Guild/CommunityPanel.lua (C3 step 3c),
    holds the four cases of its old self-test (hub_chatfeed.lua)."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_chatfeed.lua"), HUB) == "ok"
