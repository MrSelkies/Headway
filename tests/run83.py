exec(open("run20.py").read().split('if sc == "route":')[0])
# Sam, 3 Dec: questing in Ashenvale, the route sent him to kill Grimtotems (Stonetalon) and Serena
# Bloodfeather (the Barrens) on the way, never turned either in, then hearthed to Ashenvale. Another
# zone's quest is on the route only if the route also turns it in; each planned turn-in is placed on
# its own (one quest giver takes several).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local function stop(label, ui, x, y, items)
    local c, wx, wy = QR.ToWorld(ui, x / 100, y / 100)
    return { label = label, uiMap = ui, zx = x, zy = y, cont = c, x = wx, y = wy, items = items }
  end
  local function work(title) return { q = { title = title, bucket = 'active', turninPlanned = true } } end
  local function turnin(of) return { q = { title = of.q.title, bucket = 'turnin', projected = true }, parent = of } end
  local avenge, serena, chen, other = work('Avenge My Village'), work('Serena Bloodfeather'), work("Chen's Empty Keg"), work('Goblin Invaders')
  local unknown = { q = { title = 'No known turn-in', bucket = 'active' } }
  -- the route as pass-by left it: work on the way, Chen's turn-in placed, Serena's dropped as out of the way
  local route = {
    stop('Grimtotems', 1413, 30, 20, { avenge }), stop('Serena', 1413, 39, 12, { serena }),
    stop('Wait, turn-in nearby', 1413, 40, 14, { unknown }),
    stop('Lightning glands', 1413, 45, 70, { chen }), stop("Chen's turn-in", 1413, 45, 75, { turnin(chen) }),
    stop('Satyr Horns', 1440, 67, 55, { { q = { title = 'Satyr Horns', bucket = 'active', turninPlanned = true } } }),
  }
  for i = 1, 5 do route[i].passBy = true end
  local outOfWay = { stop('Crossroads', 1413, 52, 31, { turnin(serena) }) }
  local others = { stop('Sun Rock', 1442, 50, 60, { other }) }
  others = QR.PlanKeepWhole(route, outOfWay, others)
  local t = {}
  for i, s in ipairs(route) do t[#t + 1] = i .. '. ' .. s.label end
  tl('route: ' .. table.concat(t, ' | '))
  local o = {}
  for _, s in ipairs(others) do for _, it in ipairs(s.items) do o[#o + 1] = it.q.title end end
  tl('other zones: ' .. table.concat(o, ', '))
  tl('out of the way: ' .. #outOfWay .. ' (Serena\\'s turn-in went with her)')
  -- standing beside another zone's quest (Avenge My Village, 3 Dec, later): its work stays off the
  -- plan's route, under Other zones, turn-in and all
  -- (the mock knows the Barrens and Durotar: they stand in for Stonetalon and Ashenvale)
  local sunRock = stop('Sun Rock (other zone)', 1413, 40, 30, { turnin(avenge), turnin(other) })
  local plan = { stop('Ashenvale', 1411, 50, 50, { { q = { title = 'Satyr Horns', bucket = 'active' } } }) }
  local near = stop('Grimtotems', 1413, 41, 31, { avenge })
  QR.PlanPassBy(plan, { near, sunRock }, near, near.cont, nil)
  local t2 = {}
  for i, s in ipairs(plan) do
    local n = {}
    for _, it in ipairs(s.items) do n[#n + 1] = (it.q.projected and 'turn in ' or '') .. it.q.title end
    t2[#t2 + 1] = i .. '. ' .. table.concat(n, ', ')
  end
  tl('standing beside Avenge My Village: ' .. table.concat(t2, ' | '))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
