exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  -- Serpentbloom (31) is locked behind a two-step chain: 80 (from Mebok, Barrens) then 81
  local EXTRA = { [80] = { name = 'Fetch the Herb', zoneOrSort = 17, requiredLevel = 12, questLevel = 16, startedBy = { { 212 } } },
                  [81] = { name = 'Report to Ebru', zoneOrSort = 17, requiredLevel = 12, questLevel = 16, startedBy = { { 211 } } } }
  local qGet = LibQuestieDB.Quest.Get
  LibQuestieDB.Quest.Get = function(id, key) if EXTRA[id] then return EXTRA[id][key] end return qGet(id, key) end
  local nGet = LibQuestieDB.Npc.Get
  LibQuestieDB.Npc.Get = function(id, key) if key == 'friendlyToFaction' and (id == 211 or id == 212) then return 'AH' end return nGet(id, key) end
  local qdb = QuestieLoader:ImportModule('QuestieDB')
  local DONE = {}
  qdb.IsDoable = function(id) if id == 31 then return DONE[81] or false end if id == 81 then return DONE[80] or false end return not COMPLETED[id] and not DONE[id] end
  C_QuestLog = C_QuestLog or {}
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or COMPLETED[id] or false end
  ForeverDungeonJournal_NS = { QUEST_PREREQ_CHAINS = { [31] = { { id = 80, name = 'Fetch the Herb' }, { id = 81, name = 'Report to Ebru' } } } }
  QR.Compute()
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  local sw = QR.SetWaypoint; QR.SetWaypoint = function() end
  local d
  for _, x in ipairs(QR.last.dungeons or {}) do if x.name == 'Wailing Caverns' then d = x end end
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
      if t:find('chain') then tl('   row: ' .. t .. (row.onClick and ' [click]' or '')) end
    end
    return QR.last.rows
  end
  for _, x in ipairs(QR.Compute().dungeons or {}) do if x.name == 'Wailing Caverns' then tl('dbg locked ' .. #(x.locked or {}) .. ' avail ' .. #x.avail .. ' dj ' .. tostring(QR.DJInstalled()) .. ' chain ' .. tostring(QR.DJChain(31) ~= nil) .. ' forme ' .. tostring(QR.QuestForMe(31))) end end
  local rows = show('run, chain not added')
  for _, row in ipairs(rows) do if row.onClick and QR.StripColors(row.text or ''):find('Serpentbloom') then row.onClick() end end
  show('chain added')
  DONE[80] = true
  show('step 1 done')
  DONE[81] = true
  show('chain done')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
