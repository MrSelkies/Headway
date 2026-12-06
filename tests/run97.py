exec(open("run20.py").read().split('if sc == "route":')[0])
# Choosing a zone none of your quests are in yet (Sam, 5 Dec: Thousand Needles from the Barrens):
# the plan stays that zone, and the route leads to its first givers. Before, the plan fell straight
# back to the Barrens and the route didn't change.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QuestRouteCharDB.plan = nil
  -- two quests in southern Durotar (area 14), from givers 100 yd apart, and one in the north, near
  -- Orgrimmar where you are: the north one is the first hub, the south pair waits
  local Q = {
    [806] = { name = "Durotar Errand", requiredLevel = 15, questLevel = 18, startedBy = { { 9001 } } },
    [807] = { name = "Durotar Chore", requiredLevel = 15, questLevel = 18, startedBy = { { 9002 } } },
    [808] = { name = "Far Durotar Task", requiredLevel = 15, questLevel = 18, startedBy = { { 9003 } } },
  }
  -- and nine quests from a giver right where you are, which used to fill the pick-up limit
  local avail = { [806] = true, [807] = true, [808] = true }
  for id = 820, 828 do
    Q[id] = { name = "Errand " .. id, requiredLevel = 15, questLevel = 18, startedBy = { { 9010 } } }
    avail[id] = true
  end
  local N = { [9001] = { name = "Durotar Giver", spawns = { [14] = { { 50, 80 } } } },
    [9002] = { name = "Durotar Helper", spawns = { [14] = { { 52, 81 } } } },
    [9003] = { name = "Far Giver", spawns = { [14] = { { 50, 20 } } } },
    [9010] = { name = "Right Here", spawns = { [1637] = { { 51.6, 58.6 } } } } }
  local qg, ng = LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get
  LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qg(id, key) end
  LibQuestieDB.Npc.Get = function(id, key) if N[id] then return N[id][key] end; return ng(id, key) end
  local imp = QuestieLoader.ImportModule
  QuestieLoader.ImportModule = function(self, name)
    local m = imp(self, name)
    if name == "AvailableQuests" then m.__availableQuests = avail end
    return m
  end
  local qfm = QR.QuestForMe
  QR.QuestForMe = function() return true end
  if QR.ClearPickupCache then QR.ClearPickupCache() end
  if QR.ClearDbCache then QR.ClearDbCache() end
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  local function show(label)
    QR.last = QR.Compute()
    local r = QR.last
    local names = {}
    for _, s in ipairs(r.route.stops or {}) do
      for _, it in ipairs(s.items or {}) do
        if it.q and it.q.bucket == 'pickup' and it.q.id and it.q.id >= 806 and it.q.id <= 808 then names[#names + 1] = it.q.title end
      end
    end
    table.sort(names)
    tl(label .. ': plan ' .. tostring(QuestRouteCharDB.plan and QuestRouteCharDB.plan.name) ..
      ' | Durotar pick-ups on the route: ' .. (#names > 0 and table.concat(names, ', ') or 'none'))
  end
  show('start')
  QR.SetPlanZone(1411)
  show('chose Durotar')
  show('next refresh')
  QR.QuestForMe = qfm
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
