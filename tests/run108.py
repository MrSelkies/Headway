exec(open("run20.py").read().split('if sc == "route":')[0])
# "Your Path" (Sam, 5 Dec): hovering "next on your path" shows the zone before the one you're
# questing in, that zone, and the next, each with its level range, along the usual lines.
print(rt.eval("""function()
  local QR = QuestRouteCore
  local out = {}
  local function show(label, cur, nxt, level, race, faction)
    local parts = {}
    for _, p in ipairs(QR.PathAround(cur, nxt, level, race, faction)) do parts[#parts + 1] = p.role .. ' ' .. p.zone .. ' ' .. p.min .. '-' .. p.max end
    out[#out + 1] = label .. ': ' .. table.concat(parts, ' > ')
  end
  show('Tauren 17 in the Barrens', 'The Barrens', 'Stonetalon Mountains', 17, 'Tauren', 'Horde')
  show('Troll 9 in Durotar', 'Durotar', 'The Barrens', 9, 'Troll', 'Horde')
  show('Tauren 28 in Thousand Needles', 'Thousand Needles', 'Desolace', 28, 'Tauren', 'Horde')
  show('Human 19 in Westfall', 'Westfall', 'Redridge Mountains', 19, 'Human', 'Alliance')
  show('zone not on the path', 'Tanaris', 'Desolace', 40, 'Tauren', 'Horde')
  return table.concat(out, '\\n')
end""")())
