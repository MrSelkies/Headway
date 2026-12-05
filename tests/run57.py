# Dungeon Run chains, from Questie alone (no other addon): Serpentbloom (31) opens after
# "Fetch the Herb" (80, from Mebok) then "Report to Ebru" (81). 81 names 80 only through 80's
# nextQuestInChain (the reverse link); 31 names 81 in preQuestSingle. A third, longer chain
# (Leaders' 3-step test quest 34) is offered, not added. A short chain near you is on by
# default; clicking takes it off and puts it back.
exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local EXTRA = {
    [80] = { name = 'Fetch the Herb', zoneOrSort = 17, requiredLevel = 12, questLevel = 16, startedBy = { { 212 } }, nextQuestInChain = 81 },
    [81] = { name = 'Report to Ebru', zoneOrSort = 17, requiredLevel = 12, questLevel = 16, startedBy = { { 211 } } },
    [34] = { name = 'Fang Lore', zoneOrSort = 718, requiredLevel = 15, questLevel = 19, startedBy = { { 211 } }, preQuestGroup = { 92 } },
    [90] = { name = 'Far Away One', zoneOrSort = 17, requiredLevel = 12, questLevel = 16, startedBy = { { 213 } } },
    [91] = { name = 'Far Away Two', zoneOrSort = 17, requiredLevel = 12, questLevel = 16, startedBy = { { 213 } }, preQuestSingle = { 90 } },
    [92] = { name = 'Far Away Three', zoneOrSort = 17, requiredLevel = 12, questLevel = 16, startedBy = { { 213 } }, preQuestSingle = { 91 } },
  }
  local qGet = LibQuestieDB.Quest.Get
  LibQuestieDB.Quest.Get = function(id, key)
    if EXTRA[id] then return EXTRA[id][key] end
    if id == 31 and key == 'preQuestSingle' then return { 81 } end
    return qGet(id, key)
  end
  local all = LibQuestieDB.Quest.GetAllIds
  LibQuestieDB.Quest.GetAllIds = function() local t = all() for id in pairs(EXTRA) do t[#t+1] = id end return t end
  local qdb = QuestieLoader:ImportModule('QuestieDB')
  local DONE = {}
  local NEEDS = { [31] = 81, [81] = 80, [34] = 92, [92] = 91, [91] = 90 }
  qdb.IsDoable = function(id)
    if DONE[id] or COMPLETED[id] then return false end
    if NEEDS[id] then return DONE[NEEDS[id]] or false end
    return true
  end
  C_QuestLog = C_QuestLog or {}
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or COMPLETED[id] or false end
  QR.ResetDungeonIndex(); QR.BuildDungeonIndex(); QR.ClearDbCache()
  QR.Compute()
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  local sw = QR.SetWaypoint; QR.SetWaypoint = function() end
  local d
  for _, x in ipairs(QR.last.dungeons or {}) do if x.name == 'Wailing Caverns' then d = x end end
  tl('chain for Serpentbloom: ' .. table.concat(QR.DungeonChain(31), ' > '))
  tl('chain for Fang Lore: ' .. table.concat(QR.DungeonChain(34), ' > '))
  QR.SetRouteStyle('dungeon', d, true)
  QR.SetWaypoint = sw
  local function show(label)
    QR.last = QR.Compute()
    local r = QR.last.route
    tl(label .. ': ' .. table.concat((function() local t = {} for i, s in ipairs(r.stops) do
      local w = {} for _, it in ipairs(s.items or {}) do w[#w+1] = (it.q.bucket == 'pickup' and 'pick up ' or '') .. it.q.title end
      t[#t+1] = (s.kind or table.concat(w, '+')) end return t end)(), ' > '))
    for _, row in ipairs(QR.last.rows) do
      local t = QR.StripColors(row.text or '')
      if t:find('chain') or t:find('steps?,') then tl('   row: ' .. t .. (row.onClick and ' [click]' or '')) end
    end
    return QR.last.rows
  end
  local function click(rows, what)
    for _, row in ipairs(rows) do if row.onClick and QR.StripColors(row.text or ''):find(what) then row.onClick() return end end
  end
  local rows = show('run starts')
  click(rows, 'Serpentbloom')
  rows = show('Serpentbloom taken off')
  click(rows, 'Serpentbloom')
  rows = show('put back')
  click(rows, 'Fang Lore')
  show('Fang Lore added')
  DONE[80] = true
  show('step 1 done')
  DONE[81] = true
  show('chain done')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
