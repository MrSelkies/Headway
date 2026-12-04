exec(open("run20.py").read().split('if sc == "route":')[0])
# Patrolling NPCs (#32): an NPC that walks a path (Questie's waypoints, three spawns or fewer). Its
# path's points count as places to find it, so the stop is the nearest point of the path, and the
# quest says "Patrols". A mob with many spawns and a path isn't marked (it's everywhere anyway).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local Q = {
    [9101] = { name = 'Walking Courier', questLevel = 18, requiredLevel = 12, finishedBy = { { 9201 } } },
    [9102] = { name = 'Kill the Wanderer', questLevel = 18, requiredLevel = 12, objectives = { { { 9202 } } } },
    [9103] = { name = 'Plenty of Boars', questLevel = 18, requiredLevel = 12, objectives = { { { 9203 } } } },
  }
  local N = {
    -- spawns far east (80, 50); walks west along y = 50 to x = 30
    [9201] = { name = 'Gruff the Courier', spawns = { [17] = { { 80, 50 } } },
      waypoints = { [17] = { { { 80, 50 }, { 65, 50 }, { 50, 50 }, { 30, 50 } } } } },
    [9202] = { name = 'Mazzik the Wanderer', spawns = { [17] = { { 70, 20 } } },
      waypoints = { [17] = { { { 70, 20 }, { 45, 22 } } } } },
    [9203] = { name = 'Barrens Boar', spawns = { [17] = { { 40, 40 }, { 42, 44 }, { 44, 40 }, { 46, 46 }, { 48, 41 } } },
      waypoints = { [17] = { { { 40, 40 }, { 80, 80 } } } } },
  }
  local qg, ng = LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get
  LibQuestieDB.Quest.Get = function(id, k) if Q[id] then return Q[id][k] end return qg(id, k) end
  LibQuestieDB.Npc.Get = function(id, k) if N[id] then return N[id][k] end return ng(id, k) end
  local function show(q, label)
    local pts = QR.QuestPoints(q)
    local xs = {}
    for _, p in ipairs(pts) do xs[#xs + 1] = p.zx .. ',' .. p.zy end
    tl(label .. ': ' .. #pts .. ' place(s) [' .. table.concat(xs, ' ') .. ']; patrols: ' .. tostring(QR.QuestPatrol(q)))
  end
  show({ id = 9101, title = 'Walking Courier', complete = true, objectives = {} }, 'turn in to a courier who walks')
  show({ id = 9102, title = 'Kill the Wanderer', objectives = { { text = 'Mazzik the Wanderer slain: 0/1', finished = false } } }, 'kill an NPC who walks')
  show({ id = 9103, title = 'Plenty of Boars', objectives = { { text = 'Barrens Boar slain: 0/8', finished = false } } }, 'boars (many spawns)')
  -- on the route card
  local st = QR.Gather()
  local c, wx, wy = QR.ToWorld(1413, 0.5, 0.5)
  local r = { stops = { { uiMap = 1413, zx = 50, zy = 50, cont = c, x = wx, y = wy, value = 1,
      items = { { q = { id = 9101, title = 'Walking Courier', bucket = 'turnin', complete = true, level = 18, color = 'yellow', npc = 'Gruff the Courier' } } } } },
    buckets = setmetatable({}, { __index = function() return {} end }), outOfWay = {}, elsewhere = {}, otherZones = {} }
  local rows = QR.Render(st, r, { hearthStatus = {} }, { level = 'low', advice = 'Keep questing', reasons = {} }, {}, true, { entries = {} })
  for _, row in ipairs(rows) do
    if row.icon == 'turnin' then tl('row: ' .. QR.StripColors(row.text):gsub('^%s+', '') .. ' | ' .. tostring(row.detail)) end
  end
  LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get = qg, ng
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
