exec(open("run20.py").read().split('if sc == "route":')[0])
# Quests Questie wrongly holds back (Sam's Tauren druid at Freewind Post, 5 Dec): Questie keeps an
# early "no" from its race check (QuestieDB.autoBlacklist = "race") though the race is right, so
# Wind Rider was on offer in the game but on neither Questie's map nor Headway's route. Headway
# checks those quests again. Quests for other races, or whose earlier quest isn't done, stay out.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local Q = {
    [806] = { name = "Wind Rider", requiredLevel = 15, questLevel = 18, startedBy = { { 9010 } }, requiredRaces = 178 },
    [807] = { name = "Alliance Errand", requiredLevel = 15, questLevel = 18, startedBy = { { 9010 } }, requiredRaces = 77 },
    [808] = { name = "Second Step", requiredLevel = 15, questLevel = 18, startedBy = { { 9010 } }, requiredRaces = 178, preQuestSingle = { 805 } },
    [809] = { name = "Leatherworkers Only", requiredLevel = 15, questLevel = 18, startedBy = { { 9010 } }, requiredRaces = 178, requiredSkill = { 165, 100 } },
  }
  local N = { [9010] = { name = "Elu", spawns = { [1637] = { { 51.6, 58.6 } } } } }
  local qg, ng = LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get
  LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qg(id, key) end
  LibQuestieDB.Npc.Get = function(id, key) if N[id] then return N[id][key] end; return ng(id, key) end
  local D = { autoBlacklist = { [806] = 'race', [807] = 'race', [808] = 'race', [809] = 'race' },
    QueryQuestSingle = function(id, f) return Q[id] and Q[id][f] end }
  local P = { HasRequiredRace = function(m) return (m % 64) >= 32 end, HasRequiredClass = function() return true end } -- a Tauren
  local imp = QuestieLoader.ImportModule
  QuestieLoader.ImportModule = function(self, name)
    if name == 'QuestieDB' then return D elseif name == 'QuestiePlayer' then return P end
    local m = imp(self, name)
    if name == 'AvailableQuests' and m then m.__availableQuests = {} end -- Questie's own list: none of them
    return m
  end
  QR.QuestForMe = function() return true end
  if QR.ClearPickupCache then QR.ClearPickupCache() end
  if QR.ClearDbCache then QR.ClearDbCache() end
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  -- (the giver is in Orgrimmar, outside the plan's zone, so this checks the pick-ups found, not the route)
  local st = QR.Compute().st
  local names = {}
  for _, c in ipairs(QR.PickupCandidates(st, {})) do
    if c.q.id >= 806 and c.q.id <= 809 then names[#names + 1] = c.q.title end
  end
  table.sort(names)
  tl('to pick up: ' .. (#names > 0 and table.concat(names, ', ') or 'none'))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
