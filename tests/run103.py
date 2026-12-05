exec(open("run20.py").read().split('if sc == "route":')[0])
# Dungeons by fit, not by "is it worth the wait" (Sam, 5 Dec: a druid at 25 in Thousand Needles with
# only hard quests left wanted Blackfathom Deeps to level into them). Each dungeon says what its
# quests are worth to you in levels, and when your quests where you're leveling are mostly hard,
# that a dungeon levels you into them. Also: a quest whose only giver stands in the other faction's
# town isn't for you, even when Questie gives it no race requirement (In Search of Thaelrid).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local r0 = QR.Compute()
  local st = r0.st
  local function show(label, dungeons)
    for _, d in ipairs(dungeons) do
      if d.level ~= 'wait' and d.level ~= 'outgrown' then tl(label .. d.name .. ' [' .. d.level .. ']: ' .. tostring(d.advice)) end
    end
  end
  show('as it is: ', QR.DungeonAnalysis(st, r0.verdict))
  -- the same character, with the quests where you're leveling all hard
  local saved = {}
  for i, q in ipairs(st.quests) do
    saved[i] = q.level
    if not q.dungeon and not q.complete and q.level then q.level = st.level + 4 end
  end
  show('quests here all hard: ', QR.DungeonAnalysis(st, r0.verdict))
  for i, q in ipairs(st.quests) do q.level = saved[i] end
  -- a giver friendly to both factions, but only in the other faction's town
  local Q = { [1198] = { name = 'In Search of Thaelrid', startedBy = { { 4786 } } }, [1199] = { name = 'Here', startedBy = { { 4787 } } } }
  local N = { [4786] = { name = 'Dawnwatcher Shaedlass', friendlyToFaction = 'AH', spawns = { [1657] = { { 55, 25 } } } },
    [4787] = { name = 'Argent Guard', friendlyToFaction = 'AH', spawns = { [719] = { { 10, 10 } } } } }
  local qg, ng = LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get
  LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qg(id, key) end
  LibQuestieDB.Npc.Get = function(id, key) if N[id] then return N[id][key] end; return ng(id, key) end
  if QR.ClearDbCache then QR.ClearDbCache() end
  local iez = QR.IsEnemyZone
  QR.IsEnemyZone = function(area) return area == 1657 end -- Darnassus
  tl('In Search of Thaelrid (giver in Darnassus) for you: ' .. tostring(QR.QuestForMe(1198)))
  tl('a quest from a giver at the dungeon for you: ' .. tostring(QR.QuestForMe(1199)))
  QR.IsEnemyZone = iez
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
