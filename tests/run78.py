exec(open("run20.py").read().split('if sc == "route":')[0])
# Sam, 3 Dec: "Headway should never be telling a player to run past a relevant turn-in." With the
# plan, another zone's stop close to the route goes on it, where it costs least; far ones wait under
# Other zones, and far pick-ups are dropped.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local function stop(label, ui, x, y, bucket)
    local c, wx, wy = QR.ToWorld(ui, x / 100, y / 100)
    return { label = label, uiMap = ui, zx = x, zy = y, cont = c, x = wx, y = wy, items = { { q = { id = #label, title = label, bucket = bucket or 'turnin' } } } }
  end
  local route = { stop('Crossroads', 1413, 52, 30), stop('Lushwater Oasis', 1413, 46, 38), stop('Ratchet', 1413, 62, 38) }
  local start = route[1]
  local cont = route[1].cont
  -- a turn-in just off the road between the Crossroads and the Oasis (filed under another zone)
  local near = stop('Turn-in beside the road', 1413, 49, 34) -- (its quest is another zone's: it's in the other list)
  local far = stop('Thunder Bluff turn-in', 1413, 10, 90)
  local farPick = stop('Far pick-up', 1413, 15, 85, 'pickup')
  local others = { near, far, farPick }
  local keep = QR.PlanPassBy(route, others, nil, cont)
  local t = {}
  for i, s in ipairs(route) do t[#t + 1] = i .. '. ' .. s.label .. (s.passBy and ' (on the way)' or '') end
  tl('route: ' .. table.concat(t, ' | '))
  local k = {}
  for _, s in ipairs(keep) do k[#k + 1] = s.label end
  tl('other zones: ' .. table.concat(k, ', '))
  -- the route goes into a city (a trainer): another quest in that city comes along, even across town
  local trainer = stop('Trainer in Orgrimmar', 1454, 48, 46)
  local cityRoute = { trainer, stop('Crossroads', 1413, 52, 30) }
  local acrossTown = stop('Turn-in across Orgrimmar', 1454, 75, 25)
  QR.PlanPassBy(cityRoute, { acrossTown }, nil, cont)
  t = {}
  for i, s in ipairs(cityRoute) do t[#t + 1] = i .. '. ' .. s.label end
  tl('city on the route (Orgrimmar a city: ' .. tostring(QR.cities and QR.cities[1454] and true) .. '): ' .. table.concat(t, ' | '))
  -- another continent: never pulled in
  local ocean = stop('Undercity turn-in', 1413, 50, 32)
  ocean.cont = cont + 5
  keep = QR.PlanPassBy(route, { ocean }, nil, cont)
  tl('another continent: stays under other zones ' .. tostring(#keep == 1))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
