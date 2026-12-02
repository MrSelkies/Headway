exec(open("run20.py").read().split('if sc == "route":')[0])
# Sharing quests with the group: only quests someone is missing, one per click, the ones on the
# route first, and members without Headway get every shareable quest offered.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local selected = 0
  local pushed = {}
  SelectQuestLogEntry = function(i) selected = i end
  GetQuestLogSelection = function() return selected end
  GetQuestLogPushable = function() local _, _, _, _, _, _, _, id = GetQuestLogTitle(selected); return id ~= 21 end -- 21 can't be shared
  QuestLogPushQuest = function() local t = GetQuestLogTitle(selected); pushed[#pushed+1] = t end
  local members = {}
  IsInGroup = function() return #members > 0 end
  IsInRaid = function() return false end
  GetNumGroupMembers = function() return #members > 0 and #members + 1 or 0 end
  local realName = UnitName
  UnitName = function(u) local i = u:match('^party(%d)$'); if i then return members[tonumber(i)] end; return realName(u) end
  local function ids()
    local t = {}
    for _, q in ipairs(QR.ReadQuestLog()) do if q.id then t[#t+1] = q.id end end
    return t
  end
  tl('alone: ' .. tostring(QR.ShareRow(QR.last and QR.last.route)))
  -- Remedy runs Headway and has every quest but 23 and 24
  members = { 'Remedy' }
  local have = {}
  for _, id in ipairs(ids()) do if id ~= 23 and id ~= 24 then have[id] = '0/1' end end
  QR.party = { Remedy = { quests = have, time = 0 } }
  local row = QR.ShareRow(QR.last and QR.last.route)
  tl('row: ' .. row.text)
  for _, l in ipairs(row.tip) do tl('  tip: ' .. l) end
  selected = 3
  row.onClick()
  tl('click 1 shared: ' .. tostring(pushed[1]) .. '; selection back to ' .. selected)
  row = QR.ShareRow(QR.last and QR.last.route)
  tl('next: ' .. row.text)
  row.onClick()
  tl('click 2 shared: ' .. tostring(pushed[2]))
  tl('one share per click: ' .. tostring(#pushed == 2))
  -- someone without Headway joins: every shareable quest is offered (except 21, which can't be shared)
  members = { 'Remedy', 'Bob' }
  row = QR.ShareRow(QR.last and QR.last.route)
  tl('with Bob: ' .. row.text)
  local has21 = false
  for _, q in ipairs(QR.ShareCandidates(QR.last and QR.last.route)) do if q.id == 21 then has21 = true end end
  tl('unshareable quest offered: ' .. tostring(has21))
  tl('last tip: ' .. row.tip[#row.tip])
  QR.SetOpt('partySync', false)
  tl('sync off: ' .. tostring(QR.ShareRow(QR.last and QR.last.route)))
  QR.SetOpt('partySync', true)
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
