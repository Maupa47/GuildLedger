# In-game checks: the raid lead window (RaidLead)

Run these and paste the results back to Claude Code. Other check files: [README.md](README.md).

## RaidLead RW: the raid lead window (2026-12-31)

Before: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. RW-1 to RW-5 work alone;
RW-6 to RW-14 need a raid group (two people are enough: make the group a raid), RW-15 to RW-17 a real raid night.

| # | Do | Expect |
|---|---|---|
| RW-1 | `/amazing`, **Raids > Raid night**, click **Raid lead window** | A small window "Raid lead" opens beside the hub |
| RW-2 | Drag it by its title to a corner, then `/amazing lead` twice | It closes and opens again in that corner |
| RW-3 | Click **-**, then **+** | Only the title is left; then the whole window again |
| RW-4 | Alone, without flask and food: look at the list; then eat until "Well Fed" and press **Check again** | Food says "1 missing" with your name, then "all" |
| RW-5 | Target any creature and click the skull, then **Off** | The skull appears over it and goes away. If not: does the game show an error or a "blocked" message? Which? |
| RW-6 | In a raid, as leader: click **Ready check** | The game's ready check |
| RW-7 | Click **Pull in 10** | The game's countdown on both screens |
| RW-8 | Look at the list with a priest, druid, mage or paladin in the raid | A line for that class's buff; no line for a class that is not there |
| RW-9 | One paladin in the raid gives you a blessing of use to your class | "Blessings: 1 each"; you are not named as missing |
| RW-10 | Click **Tell** in a red line | One line in raid chat, such as "Missing food: Ann, Ben" |
| RW-11 | Click **Tell the raid everything missing** | One line per red line, all of them arrive |
| RW-12 | The other player goes far away (another zone) | "Not readable: 1 too far away"; they are not in any red line |
| RW-13 | Attack something and use the marks, then try to close the window | The marks work in the fight. The window stays, says it closes later, and closes when the fight is over. No "blocked" message |
| RW-14 | Choose **Food only** at "Ask for", then `/reload` in the raid | The flask line is gone; after the reload the window is back in its place with the same choice |
| RW-15 | Raid night with a published raid, as raid leader: click **Invite the rest** | The same steps as on Raids > Raid night |
| RW-16 | Click **Make them assistants** | The planned lead and tanks become assistants; the line above says so. If only one does per click, tell me |
| RW-17 | Everybody buffed, with flask or two elixirs and food | Every line says "all". Whoever is named although they have it: which flask, elixir or food was it? |
| RW-18 | Click **Loot table** | The loot window opens |
| RW-19 | As a raid member who is neither leader nor assistant: `/amazing lead` | The window opens to look at; its raid buttons are grey |
| RW-20 | BugSack | No new Lua error |

Result: (pending)
