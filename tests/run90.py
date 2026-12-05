# Dungeon Run from Questie alone: every kind of quest giver (an NPC, an object such as a wanted
# poster, an item that drops outside), a giver who only stands inside (not routed, counted),
# a giver Questie has no spot for, a log quest whose work is outside (done on the way), and the
# list of the dungeon's other quests with why each isn't on the run.
exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local Q = {
    [35] = { name = 'Wanted: Deviate Lord', zoneOrSort = 718, requiredLevel = 15, questLevel = 19, startedBy = { nil, { 600 } } },
    [36] = { name = 'A Strange Fang', zoneOrSort = 718, requiredLevel = 15, questLevel = 19, startedBy = { nil, nil, { 501 } } },
    [37] = { name = 'Inside Job', zoneOrSort = 718, requiredLevel = 15, questLevel = 19, startedBy = { { 216 } } },
    [38] = { name = 'Nobody Knows', zoneOrSort = 718, requiredLevel = 15, questLevel = 19, startedBy = { { 217 } } },
    [39] = { name = 'Friends of the Fang', zoneOrSort = 718, requiredLevel = 15, questLevel = 19, startedBy = { { 211 } }, requiredMinRep = { 530, 3000 } },
  }
  local N = {
    [215] = { name = 'Fangtooth Raptor', spawns = { [17] = { { 40, 60 }, { 41, 61 } } }, friendlyToFaction = nil },
    [216] = { name = 'Disciple of Naralex', spawns = { [718] = { { 50, 50 } } }, friendlyToFaction = 'AH' },
    [217] = { name = 'Lost Druid', spawns = {}, friendlyToFaction = 'AH' },
  }
  local O = { [600] = { name = 'Wanted Poster', spawns = { [17] = { { 47, 38 } } } } }
  local I = { [501] = { name = 'Strange Fang', npcDrops = { 215 } }, [22] = { name = 'Deviate Scale', npcDrops = { 215 } } }
  local function wrap(entity, extra)
    local get = entity.Get
    entity.Get = function(id, key) if extra[id] then return extra[id][key] end return get(id, key) end
  end
  wrap(LibQuestieDB.Quest, Q); wrap(LibQuestieDB.Npc, N); wrap(LibQuestieDB.Object, O); wrap(LibQuestieDB.Item, I)
  local all = LibQuestieDB.Quest.GetAllIds
  LibQuestieDB.Quest.GetAllIds = function() local t = all() for id in pairs(Q) do t[#t+1] = id end return t end
  local qdb = QuestieLoader:ImportModule('QuestieDB')
  qdb.IsDoable = function(id) if id == 39 then return false end return not COMPLETED[id] end
  QR.ResetDungeonIndex(); QR.BuildDungeonIndex(); QR.ClearDbCache(); QR.locCache = {}
  QR.Compute()
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  local d
  for _, x in ipairs(QR.last.dungeons or {}) do if x.name == 'Wailing Caverns' then d = x end end
  for _, a in ipairs(d.avail) do
    local s = a.starter or {}
    tl('giver of ' .. a.title .. ': ' .. tostring(s.name) .. (s.x and string.format(' at %s %.0f, %.0f', QR.MapName(s.uiMap) or '?', s.zx, s.zy) or '') ..
      (s.inside and ' (inside)' or '') .. (s.object and ' [object]' or '') .. (s.item and ' [item]' or ''))
  end
  local sw = QR.SetWaypoint; QR.SetWaypoint = function() end
  QR.SetRouteStyle('dungeon', d, true)
  QR.SetWaypoint = sw
  local function show(label)
    QR.last = QR.Compute()
    local r = QR.last.route
    tl(label .. ': ' .. table.concat((function() local t = {} for i, s in ipairs(r.stops) do
      local w = {} for _, it in ipairs(s.items or {}) do w[#w+1] = (it.q.pickup and 'pick up ' or 'do ') .. it.q.title end
      t[#t+1] = (s.kind or (s.label .. ': ' .. table.concat(w, '+'))) end return t end)(), ' > '))
    local on = false
    for _, row in ipairs(QR.last.rows) do
      local t = QR.StripColors(row.text or '')
      if t:find('^%s*DUNGEON RUN') or t:find('Dungeon Run') and row.kind == 'card' then on = true end
      if on and row.kind == 'note' then tl('   row: ' .. t .. (row.onClick and ' [click]' or '')) end
      if on and row.kind == 'cardend' then break end
    end
    return QR.last.rows
  end
  local rows = show('run')
  for _, row in ipairs(rows) do if row.onClick and QR.StripColors(row.text or ''):find('not on the run') then row.onClick() end end
  show('list open')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
