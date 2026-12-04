exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QuestRouteCharDB.plan = nil -- (a hub test in town: no zone plan left over from the test world's route)
  local st = QR.Gather()
  local c, X, Y = st.player.cont, st.player.x, st.player.y
  local function P(dx, dy) return { cont = c, x = X + dx, y = Y + (dy or 0), uiMap = st.player.mapID, zx = 50, zy = 50 } end
  st.quests = {
    { id = 9201, title = 'Done Already', complete = true, objectives = {}, level = st.level },
    { id = 9202, title = 'A Solvent Spirit', complete = false, objectives = { { text = '0/4', finished = false } }, level = st.level },
  }
  local oClass, oPts, oPick, oSvc, oFin = QR.Classify, QR.QuestPoints, QR.PickupCandidates, QR.ServiceStops, QR.FinisherSpots
  QR.Classify = function(q) return q.complete and 'turnin' or 'active' end
  QR.QuestPoints = function(q)
    if q.id == 9201 then return { P(40) }, 'Hub NPC' end
    return { P(300, 150), P(330, 160), P(360, 140) }, nil
  end
  QR.FinisherSpots = function(q) return { P(30, 10) }, 'Hub NPC' end -- Solvent Spirit is handed in at the hub
  QR.PickupCandidates = function()
    return { { q = { id = 9301, title = 'Hub Quest A', level = st.level, complete = false, objectives = {}, pickup = true }, spot = P(20, 30), dist = 36 },
             { q = { id = 9302, title = 'Hub Quest B', level = st.level, complete = false, objectives = {}, pickup = true }, spot = P(-30, 20), dist = 36 } }
  end
  QR.ServiceStops = nil
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  local r = QR.BuildRoute(st)
  for i, s in ipairs(r.stops) do
    local w = {}
    for _, it in ipairs(s.items) do w[#w+1] = (it.q.projected and 'turn in (once done) ' or it.q.bucket == 'pickup' and 'pick up ' or it.q.bucket == 'turnin' and 'turn in ' or 'work on ') .. it.q.title end
    tl(string.format('%d. %.0f yd from you: %s', i, QR.Dist(st.player, s), table.concat(w, ', ')))
  end
  QR.Classify, QR.QuestPoints, QR.PickupCandidates, QR.ServiceStops, QR.FinisherSpots = oClass, oPts, oPick, oSvc, oFin
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
