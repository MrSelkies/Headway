exec(open("run20.py").read().split('if sc == "route":')[0])
# 4.0 path map (#36): the leveling path from each starting zone, with alternatives. "next": you get
# there by the usual way; "alt": an alternative is on the way.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local function show(label, level, race, faction)
    local p = QR.PathStations(level, race, faction)
    local t = {}
    for name, s in pairs(p) do t[#t + 1] = name .. ' ' .. s.kind .. (s.hubs and (' (' .. s.hubs .. ')') or '') end
    table.sort(t)
    tl(label .. ': ' .. table.concat(t, ' | '))
  end
  show('Tauren 23 (Sam\\'s Druid)', 23, 'Tauren', 'Horde')
  show('Tauren 12', 12, 'Tauren', 'Horde')
  show('Undead 12', 12, 'Scourge', 'Horde')
  show('Undead 22', 22, 'Scourge', 'Horde')
  show('Orc 27', 27, 'Orc', 'Horde')
  show('Orc 40', 40, 'Orc', 'Horde')
  show('unknown race 12 (Skyborne?)', 12, 'Skyborne', 'Horde')
  show('Alliance 12 (not written yet)', 12, 'Human', 'Alliance')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
