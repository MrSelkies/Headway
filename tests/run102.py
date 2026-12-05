exec(open("run20.py").read().split('if sc == "route":')[0])
# No Later card, and no "too high" call (Sam, 5 Dec): how hard is too hard is the player's call. Red
# quests are pick-ups and route stops like any other, labelled "very hard"; group quests read
# "[29+] ... (group)".
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  -- pick-ups: a red quest is listed, and a group quest says so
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
