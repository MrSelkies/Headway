exec(open("run20.py").read().split('if sc == "route":')[0])
# What else counts "ready to turn in" only for quests whose work is done (Sam, 5 Dec): a quest that
# only sends you to talk to someone (Letter to Jin'Zil) shows one objective, already ticked, and
# is just a quest.
print(rt.eval("""function()
  local QR = QuestRouteCore
  local Q = { [950] = { name = 'Hunt Done', objectives = { { { 3100, 'Boar' } } } },
              [951] = { name = 'Letter to Someone', objectives = nil } }
  local qg = LibQuestieDB.Quest.Get
  LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qg(id, key) end
  if QR.ClearDbCache then QR.ClearDbCache() end
  local res = QR.Compute()
  local c, x, y = QR.ToWorld(1456, 0.5, 0.5)
  local function item(id, title)
    return { q = { id = id, title = title, complete = true, bucket = 'turnin', objectives = { { text = title, finished = true } } } }
  end
  local r = { stops = res.route.stops, buckets = {}, otherZones = { { cont = c, x = x, y = y, uiMap = 1456, zx = 50, zy = 50,
    items = { item(950, 'Hunt Done'), item(951, 'Letter to Someone') } } } }
  local rows = {}
  QR.RenderWhatElse(rows, res.st, r, {})
  local out = { 'has work: Hunt Done ' .. tostring(QR.QuestHasWork(950)) .. ', Letter ' .. tostring(QR.QuestHasWork(951)) }
  for _, row in ipairs(rows) do
    local t = (row.text or ''):gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
    if t:find('quest') or t:find('ready') then out[#out + 1] = t end
  end
  LibQuestieDB.Quest.Get = qg
  return table.concat(out, '\\n')
end""")())
