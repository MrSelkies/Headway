exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.last = QR.Compute()
  local r = QR.last.route
  -- real data: how many active items carry spawn areas
  local withArea, total = 0, 0
  for _, s in ipairs(r.stops) do for _, it in ipairs(s.items or {}) do
    total = total + 1
    if it.area then withArea = withArea + 1 end
  end end
  tl('route items with a spawn area: ' .. withArea .. ' of ' .. total)
  -- the screenshot case: stop centre 140 yd west (behind), mobs spread out to the east (ahead)
  for i, x in ipairs(r.stops) do if not x.kind then table.remove(r.stops, i); table.insert(r.stops, 1, x) break end end
  local s = r.stops[1]
  s.travel = { mode = 'walk' }
  local me = { cont = s.cont, x = s.x + 140, y = s.y, mapID = s.uiMap }
  QR.PlayerPosition = function() return me end
  local q = { id = 999, title = 'Vile Familiars', bucket = 'active', complete = false, objectives = {} }
  local area = {}
  for k = 1, 12 do area[#area+1] = { cont = s.cont, x = s.x + 200 + k * 25, y = s.y + (k % 3) * 20 } end
  table.insert(s.items, 1, { q = q, area = area, value = 1 })
  local t = QR.ArrowTarget()
  tl(string.format('arrow target: %+.0f yd east of me (stop centre is %+.0f)', t.x - me.x, s.x - me.x))
  -- walking into the mobs counts as being there
  me = { cont = s.cont, x = s.x + 300, y = s.y + 10, mapID = s.uiMap }
  local w, d = QR.NearestWorkPoint(s, me)
  tl(string.format('among the mobs: nearest one %.0f yd away', d))
  QR.CheckProgress(QR.last)
  q.objectives = { { text = 'Durotar Tiger Fur: 0/4', finished = false } }
  QR.last.st.quests = { q }
  QR.CheckProgress(QR.last)
  local stops = QR.last.route.stops
  local h = QR.ArrivalChecklist()
  tl('checklist: ' .. tostring(h and h.items[1] and h.items[1].text))
  tl('objectives left: ' .. tostring(QR.ObjectivesLeft(q)))
  -- once the quest is done, the arrow goes back to the stop itself (turn-in etc.)
  q.complete = true
  t = QR.ArrowTarget()
  tl(string.format('quest done: target %+.0f yd (the stop centre)', t.x - me.x))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
