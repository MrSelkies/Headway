exec(open("run20.py").read().split('if sc == "route":')[0])
# A town full of quests (Sam, 5 Dec): every giver in a town the route visits comes along, beyond
# the pick-up limit, in Chill too (pick it up even if its work isn't on the route). Only as many
# as the quest log can take; the route card says how many more there are.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local Q, N, avail = {}, {}, {}
  for k = 0, 11 do
    local id, npc = 900 + k, 9100 + k
    Q[id] = { name = "Town Task " .. k, requiredLevel = 15, questLevel = 18, startedBy = { { npc } } }
    N[npc] = { name = "Townsfolk " .. k, spawns = { [17] = { { 62.0 + (k % 4) * 0.15, 39.0 + math.floor(k / 4) * 0.15 } } } }
    avail[id] = true
  end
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
  local function count(label)
    if QR.ClearPickupCache then QR.ClearPickupCache() end
    if QR.ClearDbCache then QR.ClearDbCache() end
    if QR.ClearRouteCache then QR.ClearRouteCache() end
    local r = QR.Compute()
    local n = 0
    local where = {}
    for key, list in pairs({ stops = r.route.stops, outOfWay = r.route.outOfWay, otherZones = r.route.otherZones }) do
      for _, s in ipairs(list or {}) do
        for _, it in ipairs(s.items or {}) do
          if it.q and it.q.bucket == 'pickup' and it.q.id and it.q.id >= 900 and it.q.id <= 911 then
            if key == 'stops' then n = n + 1 end
            where[key] = (where[key] or 0) + 1
          end
        end
      end
    end
    local note = 'no note'
    for _, row in ipairs(r.rows or {}) do if row.text and row.text:find('Quest log full') then note = row.text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '') end end
    tl(label .. ': ' .. n .. ' of 12 town quests on the route | ' .. note)
  end
  local open = 0
  for _, q in ipairs(QR.Gather().quests) do if not q.complete then open = open + 1 end end
  C_QuestLog = C_QuestLog or {}
  local gm = C_QuestLog.GetMaxNumQuestsCanAccept
  C_QuestLog.GetMaxNumQuestsCanAccept = function() return 40 end
  count('standard, room in the log')
  QR.SetOpt('routeStyle', 'chill')
  count('chill, room in the log')
  QR.SetOpt('routeStyle', 'efficient')
  C_QuestLog.GetMaxNumQuestsCanAccept = function() return open + 5 end
  count('standard, 5 free slots')
  C_QuestLog.GetMaxNumQuestsCanAccept = gm
  QR.QuestForMe = qfm
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
