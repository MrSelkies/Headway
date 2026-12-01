exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local st = QR.Gather()
  local c = st.player.cont
  local X, Y = st.player.x, st.player.y
  -- town hub 300 yd west of you; field quest's mobs spread 60-200 yd around you
  local function P(dx, dy) return { cont = c, x = X + dx, y = Y + dy, uiMap = st.player.mapID, zx = 50, zy = 50 } end
  local quests = {
    { id = 9001, title = 'Vile Familiars', complete = true, objectives = {}, level = st.level },
    { id = 9002, title = "Galgar's Cactus Apple Surprise", complete = true, objectives = {}, level = st.level },
    { id = 9003, title = 'Sting of the Scorpid', complete = false, objectives = { { text = '9/10 Scorpid Worker Tail', finished = false } }, level = st.level },
  }
  local pts = {
    [9001] = { P(-300, 0) }, [9002] = { P(-290, 15) },
    [9003] = { P(-150, 20), P(-120, -40), P(60, 30), P(90, -20), P(150, 10), P(200, 40) },
  }
  st.quests = quests
  local oClass, oPts, oPick, oSvc = QR.Classify, QR.QuestPoints, QR.PickupCandidates, QR.ServiceStops
  QR.Classify = function(q) return q.complete and 'turnin' or 'active' end
  QR.QuestPoints = function(q) return pts[q.id] or {}, 'NPC' end
  QR.PickupCandidates, QR.ServiceStops = nil, nil
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  local r = QR.BuildRoute(st)
  for i, s in ipairs(r.stops) do
    local w = {}
    for _, it in ipairs(s.items) do w[#w+1] = (it.q.bucket == 'turnin' and 'turn in ' or 'work on ') .. it.q.title end
    tl(string.format('%d. %+.0f yd from you: %s', i, s.x - X, table.concat(w, ', ')))
  end
  QR.Classify, QR.QuestPoints, QR.PickupCandidates, QR.ServiceStops = oClass, oPts, oPick, oSvc
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
