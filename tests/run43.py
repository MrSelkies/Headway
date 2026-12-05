exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local Q = { [805] = { name = "Hub Quest", requiredLevel = 1, questLevel = 18, startedBy = { { 302 } } } }
  local qg = LibQuestieDB.Quest.Get
  LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qg(id, key) end
  local imp = QuestieLoader.ImportModule
  QuestieLoader.ImportModule = function(self, name)
    local m = imp(self, name)
    if name == "AvailableQuests" then m.__availableQuests = { [805] = true } end
    return m
  end
  QR.QuestForMe = function() return true end
  if QR.ClearPickupCache then QR.ClearPickupCache() end
  if QR.ClearDbCache then QR.ClearDbCache() end
  QuestRouteCharDB.plan = nil -- (a hub test in town: no zone plan left over from the test world's route)
  local st = QR.Gather()
  local G = QR.PickupCandidates(st, {})[1].spot -- where the giver stands
  local c = G.cont
  local function P(dx) return { cont = c, x = G.x + dx, y = G.y, uiMap = G.uiMap, zx = 50, zy = 50 } end
  st.player = P(700); st.player.mapID = G.uiMap -- you: 700 yd past the giver
  local fieldPts = { P(1150), P(1200), P(1250), P(1300) } -- your field quest: 500 yd ahead
  st.quests = { { id = 9101, title = 'Field Quest', complete = false, level = st.level, objectives = { { text = '0/8', finished = false } } } }
  local oClass, oPts, oSvc = QR.Classify, QR.QuestPoints, QR.ServiceStops
  QR.Classify = function(q) return q.complete and 'turnin' or 'active' end
  local function run(label, hubWork)
    QR.QuestPoints = function(q)
      if q.id == 9101 then return fieldPts, 'NPC' end
      if q.id == 805 then return hubWork, 'NPC' end
      return {}, nil
    end
    QR.ServiceStops = nil
    if QR.ClearRouteCache then QR.ClearRouteCache() end
    local r = QR.BuildRoute(st)
    local t = {}
    for i, s in ipairs(r.stops) do
      local w = {}
      for _, it in ipairs(s.items) do if not it.q.projected then w[#w+1] = (it.q.bucket == 'pickup' and 'pick up ' or 'work on ') .. it.q.title end end
      if #w > 0 then t[#t+1] = string.format('%s (%.0f yd away)', table.concat(w, ', '), QR.Dist(st.player, s)) end
    end
    tl(label .. ': ' .. table.concat(t, '  >  '))
  end
  run("giver 700 yd behind, its work in the field 500 yd ahead", { P(1180), P(1260) })
  run("hub quest's work is somewhere else", { P(-3000), P(-3100) })
  -- the screenshot: giver (Razor Hill) 800 yd away, field work (Lazy Peons) 150 yd from you,
  -- and the hub quest's work next to that field work
  st.player = { cont = c, x = G.x + 560, y = G.y + 570, mapID = G.uiMap }
  fieldPts = { { cont = c, x = G.x + 560, y = G.y + 420, uiMap = G.uiMap, zx = 50, zy = 50 },
               { cont = c, x = G.x + 600, y = G.y + 430, uiMap = G.uiMap, zx = 50, zy = 50 } }
  run("screenshot case: giver 800 yd away, field work 150 yd from you", { { cont = c, x = G.x + 580, y = G.y + 400, uiMap = G.uiMap, zx = 50, zy = 50 } })
  QR.Classify, QR.QuestPoints, QR.ServiceStops = oClass, oPts, oSvc
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
