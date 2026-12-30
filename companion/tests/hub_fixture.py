"""A synthetic AmazingHub.lua (Amazing Hub's SavedVariables) for the tests of companion and bot."""

import os
import time
from pathlib import Path

FIX = Path(__file__).parent / "fixtures"
T0 = 1794420000


def hub_lua(shift=0, alia_points=60, wish=(19019, 18832)):
    """An AmazingHub.lua as the game writes it. shift: this collector's clock stamped awards a bit later."""
    t = T0 + shift
    items = "".join(f'{{ ["itemId"] = {i}, ["itemLink"] = "|cffa335ee|Hitem:{i}::::::::60:::::|h[Item {i}]|h|r",'
                    f' ["order"] = {k}, ["isOffspec"] = {"true" if k == 2 else "false"} }},'
                    for k, i in enumerate(wish, 1))
    return f'''
AmazingHubDB = {{
["_dbVersion"] = 2,
["font"] = "game",
["_noguild-Forever"] = {{ ["points"] = {{ ["log"] = {{ {{ ["ts"] = 1, ["name"] = "Nobody", ["delta"] = 5 }} }} }} }},
["Synthetic Guild-Forever"] = {{
  ["points"] = {{
    ["mode"] = "dkp",
    ["standings"] = {{
      ["Alia Testwood-Forever"] = {{ ["name"] = "Alia Testwood", ["class"] = "MAGE", ["current"] = {alia_points},
                                    ["earned"] = 90, ["spent"] = 30 }},
      ["Bram Exampleson-Forever"] = {{ ["name"] = "Bram Exampleson", ["class"] = "WARRIOR", ["current"] = 90,
                                      ["earned"] = 90, ["spent"] = 0 }},
    }},
    ["log"] = {{
      {{ ["ts"] = {T0 + 900}, ["key"] = "Alia Testwood-Forever", ["name"] = "Alia Testwood", ["delta"] = -30,
         ["reason"] = "Item: [Item 19019]", ["author"] = "Testa Officer", ["kind"] = "spend" }},
      {{ ["ts"] = {T0 + 600}, ["key"] = "Alia Testwood-Forever", ["name"] = "Alia Testwood", ["delta"] = 10,
         ["reason"] = "Boss kill: Ragnaros", ["author"] = "Testa Officer", ["kind"] = "boss" }},
      {{ ["ts"] = {T0 + 600}, ["key"] = "Bram Exampleson-Forever", ["name"] = "Bram Exampleson", ["delta"] = 10,
         ["reason"] = "Boss kill: Ragnaros", ["author"] = "Testa Officer", ["kind"] = "boss" }},
    }},
  }},
  ["cores"] = {{
    ["Core A"] = {{ ["points"] = {{ ["mode"] = "epgp", ["standings"] = {{
      ["Cora Sample-Forever"] = {{ ["name"] = "Cora Sample", ["current"] = 12, ["earned"] = 12, ["spent"] = 0 }} }},
      ["log"] = {{}} }} }},
  }},
  ["lootHistory"] = {{
    {{ ["itemLink"] = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r", ["itemName"] = "Thunderfury",
       ["quality"] = 5, ["player"] = "Alia Testwood", ["playerKey"] = "Alia Testwood-Forever", ["count"] = 1,
       ["timestamp"] = {t + 890}, ["raid"] = "Molten Core", ["fromML"] = true }},
  }},
  ["guildWishlists"] = {{
    ["bram exampleson"] = {{ ["name"] = "Bram Exampleson", ["class"] = "WARRIOR", ["wishlist"] = {{ {items} }} }},
  }},
  ["raidTracker"] = {{ ["sessions"] = {{
    [{t}] = {{ ["instanceID"] = 409, ["name"] = "Molten Core", ["size"] = 40, ["startTime"] = {t},
      ["endTime"] = {t + 3600}, ["isGuildRaid"] = true,
      ["encounters"] = {{ {{ ["id"] = 672, ["name"] = "Ragnaros", ["startTime"] = {T0 + 500},
                            ["endTime"] = {T0 + 600}, ["success"] = true }} }},
      ["players"] = {{ ["Alia Testwood-Forever"] = true, ["Bram Exampleson-Forever"] = true }} }},
  }} }},
}},
}}
'''


def hubdata_lua(bank_t=T0 + 100, skill=150, unlink=False, ledger_extra=False):
    alt = ('{ ["removed"] = true, ["author"] = "Offi Cer-Forever", ["ts"] = %d }' % (T0 + 50) if unlink
           else '{ ["main"] = "Alia Testwood-Forever", ["author"] = "Offi Cer-Forever", ["ts"] = %d }' % (T0 + 10))
    extra_line = ('{ ["k"] = 0, ["t"] = %d, ["ty"] = "d", ["n"] = "Bram Exampleson", ["g"] = 50000 },' % (T0 + 300)
                  if ledger_extra else "")
    return f'''
AmazingHubDB = {{
["Synthetic Guild-Forever"] = {{
  ["professions"] = {{
    ["Alia Testwood-Forever"] = {{ ["src"] = "addon", ["ts"] = {T0 + skill}, ["profs"] = {{
        [197] = {{ ["rank"] = {skill}, ["max"] = 225, ["h"] = 1, ["n"] = 3, ["recipes"] = {{ 2387, 2389, 3915 }}, ["extra"] = {{}} }},
        [186] = {{ ["rank"] = 40, ["max"] = 75, ["h"] = 2, ["n"] = 0, ["recipes"] = {{}}, ["extra"] = {{}} }},
    }} }},
    ["Bram Exampleson-Forever"] = {{ ["src"] = "native", ["ts"] = {T0}, ["profs"] = {{ [164] = {{}} }} }},
  }},
  ["guildBank"] = {{
    ["tabs"] = {{
      {{ ["name"] = "Mats", ["ts"] = {bank_t}, ["by"] = "Offi Cer", ["slots"] = {{
          [1] = {{ ["id"] = 2589, ["c"] = 20 }}, [7] = {{ ["id"] = 2592, ["c"] = 5 }} }} }},
    }},
    ["moneyNow"] = 1234567, ["moneyTs"] = {bank_t}, ["moneyBy"] = "Offi Cer",
    ["ledger"] = {{
      {{ ["k"] = 1, ["t"] = {T0 + 200}, ["ty"] = "d", ["n"] = "Alia Testwood", ["id"] = 2589, ["c"] = 20 }},
      {{ ["k"] = 1, ["t"] = {T0 + 200}, ["ty"] = "d", ["n"] = "Alia Testwood", ["id"] = 2589, ["c"] = 20 }},
      {extra_line}
    }},
  }},
  ["altSync"] = {{ ["v"] = 1, ["rev"] = {{}}, ["links"] = {{ ["Cora Sample-Forever"] = {alt} }} }},
}},
}}
'''


def org_lua(at=T0 + 10, rev=1, answers=True, extra_field=False):
    """The raid organisation part of an AmazingHub.lua (docs/dev/archive/organisation-instructions.md 8)."""
    future = ', ["zz"] = "a later field"' if extra_field else ""
    ans = ('["answers"] = { [1094] = { ["1094-10-0"] = { ["Alia Testwood-Forever"] = { ["a"] = "yes", ["t"] = %d } } } },'
           % (T0 + 20)) if answers else ""
    return f'''
AmazingHubDB = {{
["Synthetic Guild-Forever"] = {{
  ["org"] = {{
    ["signups"] = {{
      ["Alia Testwood-Forever"] = {{ ["rec"] = {{ ["v"] = 1, ["at"] = {at}, ["ok"] = {at}, ["r"] = "HD", ["s"] = 1, ["n"] = 2,
          ["w"] = "WCNNNNN", ["d"] = {{ ["20261224"] = "N" }}{future} }}, ["src"] = "own", ["got"] = {at} }},
      ["Bram Exampleson-Forever"] = {{ ["rec"] = {{ ["v"] = 1, ["at"] = {T0}, ["off"] = true }}, ["src"] = "relay" }},
    }},
    ["plans"] = {{ [1094] = {{ ["rev"] = {rev}, ["at"] = {T0 + rev}, ["by"] = "Offi Cer", ["v"] = {{ ["week"] = 1094,
        ["raids"] = {{ {{ ["id"] = "1094-10-0", ["size"] = 10, ["gid"] = 0, ["night"] = 1,
            ["seats"] = {{ {{ ["k"] = "Alia Testwood-Forever", ["r"] = "H" }} }} }} }} }} }} }},
    {ans}
    ["statsDoc"] = {{ ["rev"] = 1, ["at"] = {T0 + 30}, ["by"] = "Offi Cer", ["v"] = {{ ["by"] = {{
        ["Alia Testwood-Forever"] = {{ ["seated"] = 1, ["came"] = 1 }} }} }} }},
  }},
}},
}}
'''


def write_old(path, content, age=60):
    """Write a file as if the game had saved it a minute ago: the companion waits until a file is a second old."""
    path.write_text(content, encoding="utf-8")
    os.utime(path, (time.time() - age, time.time() - age))
