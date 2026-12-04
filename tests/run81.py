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
  show('Orc 33 (Needles, then Desolace)', 33, 'Orc', 'Horde')
  show('Orc 52', 52, 'Orc', 'Horde')
  show('Skyborne 12, Horde', 12, 'Skyborne', 'Horde')
  show('Skyborne 12, Alliance', 12, 'Skyborne', 'Alliance')
  show('Human 12', 12, 'Human', 'Alliance')
  show('Human 23', 23, 'Human', 'Alliance')
  show('Dwarf 22', 22, 'Dwarf', 'Alliance')
  show('Night Elf 22', 22, 'NightElf', 'Alliance')
  show('Night Elf 33', 33, 'NightElf', 'Alliance')
  show('Gnome 41', 41, 'Gnome', 'Alliance')
  show('Human 60', 60, 'Human', 'Alliance')
  show('unknown race 12, Alliance', 12, 'Mystery', 'Alliance')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
