exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local Q = { [805] = { name = "Normal Neighbor", requiredLevel = 1, questLevel = 18, startedBy = { { 302 } } } }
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
  local st = QR.Gather()
  -- where's the giver?
  local all = QR.PickupCandidates(st, {})
  local g = all[1] and all[1].spot
  if not g then tl('giver not found') return end
  local dPlayer = QR.Dist(st.player, g)
  tl(string.format('giver is %.0f yd from you', dPlayer))
  local function has(list) for _, c in ipairs(list) do if c.q.id == 805 then return 'on the route' end end return 'left off' end
  tl('nothing else to do: ' .. has(all))
  local far = { cont = g.cont, x = g.x + 2000, y = g.y }
  tl('busy with work 2000 yd from the giver: ' .. has(QR.PickupCandidates(st, { { spot = far } })))
  local near = { cont = g.cont, x = g.x + 120, y = g.y }
  tl('busy, with a stop 120 yd from the giver: ' .. has(QR.PickupCandidates(st, { { spot = far }, { spot = near } })))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
