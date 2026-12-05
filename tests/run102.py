exec(open("run20.py").read().split('if sc == "route":')[0])
# No Later card (Sam, 5 Dec): a quest too high for you now goes on the route right after the stop
# where you reach the level it fits (its level - 4), or is named at the end of the route when the
# route doesn't get you there. Red quests are pick-ups too, labelled with when they fit, and group
# quests read "[29+] ... (group)".
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local function item(id, title, level, x)
    return { q = { id = id, title = title, level = level, color = 'red', bucket = 'active', objectives = {} },
      spot = { cont = 1, x = x, y = 0, uiMap = 1413, zx = 50, zy = 50 }, value = 1, gate = level - 4 }
  end
  local r = { stops = {
      { label = 'A', items = {}, cont = 1, x = 0, y = 0, uiMap = 1413, zx = 10, zy = 10 },
      { label = 'B', items = {}, cont = 1, x = 0, y = 0, uiMap = 1413, zx = 20, zy = 20, ding = 26 },
      { label = 'C', items = {}, cont = 1, x = 0, y = 0, uiMap = 1413, zx = 30, zy = 30 },
    },
    gated = { item(901, 'Stop the Screeching', 30, 1), item(902, 'Steelsnap', 30, 2), item(903, 'Far Too High', 33, 3) } }
  QR.PlaceGated(r, { level = 25 })
  local order = {}
  for _, s in ipairs(r.stops) do
    order[#order + 1] = s.label or ((s.items[1] and s.items[1].q.title or '?') .. ' (after ' .. tostring(s.gate) .. ')')
  end
  tl('route: ' .. table.concat(order, ' > '))
  local later = {}
  for _, it in ipairs(r.laterHere) do later[#later + 1] = it.q.title .. ' at ' .. it.gate end
  tl('named at the end: ' .. table.concat(later, ', '))
  -- pick-ups: a red quest is listed (it says when it fits), and a group quest says so
  local Q = {
    [810] = { name = "Stop the Screeching", requiredLevel = 15, questLevel = 30, startedBy = { { 9010 } } },
    [811] = { name = "WANTED: Arnak Grimtotem", requiredLevel = 15, questLevel = 20, startedBy = { { 9010 } } },
  }
  local N = { [9010] = { name = "Jandia", spawns = { [1637] = { { 51.6, 58.6 } } } } }
  local qg, ng = LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get
  LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qg(id, key) end
  LibQuestieDB.Npc.Get = function(id, key) if N[id] then return N[id][key] end; return ng(id, key) end
  local imp = QuestieLoader.ImportModule
  QuestieLoader.ImportModule = function(self, name)
    local m = imp(self, name)
    if name == 'AvailableQuests' and m then m.__availableQuests = { [810] = true, [811] = true } end
    return m
  end
  QR.QuestForMe = function() return true end
  QR.QuestIsElite = function(id) return id == 811 end
  if QR.ClearDbCache then QR.ClearDbCache() end
  local st = QR.Compute().st
  local names = {}
  for _, c in ipairs(QR.PickupCandidates(st, {})) do
    if c.q.id >= 810 then
      local q = c.q
      names[#names + 1] = '[' .. q.level .. (q.elite and '+' or '') .. '] ' .. q.title .. ' (' .. q.color .. (q.elite and ', group' or '') .. ')'
    end
  end
  table.sort(names)
  tl('to pick up at level ' .. st.level .. ': ' .. table.concat(names, '; '))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
