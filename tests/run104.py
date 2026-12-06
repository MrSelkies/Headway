exec(open("run20.py").read().split('if sc == "route":')[0])
# Dungeon facts (Sam, 5 Dec): Forever's dungeon quest XP (about twice Classic: Smart Drinks 1350 in
# Classic, 2650 in game), kill XP measured on a visit, and the facts as tags.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.dungeonQuestXP = QR.realDungeonQuestXP
  QR.ClearQuestFixed()
  for _, id in ipairs({ 1491, 959, 1486, 6561 }) do
    tl('quest ' .. id .. ' at its own level: ' .. tostring(QR.QuestXP(id, QR.dungeonQuestXP[id][1])) .. ' xp')
  end
  -- the game's own figure wins for a quest in your log
  GetQuestLogRewardXP = function(id) if id == 1491 then return 2700 end return 0 end
  QR.QuestXP(1, 99) -- (clears the cache)
  tl('quest 1491 in your log, at your level: ' .. tostring(QR.QuestXP(1491, UnitLevel('player'))) .. ' xp')
  GetQuestLogRewardXP = nil
  -- kill XP inside a dungeon: XP gained less quest turn-ins, kept per dungeon
  local inside = 'Wailing Caverns'
  GetInstanceInfo = function() if inside then return inside, 'party' end return 'Kalimdor', 'none' end
  QuestRouteDB.dungeonKillXP = nil
  QR.NoteDungeonXP(400, 15700)
  QR.OnQuestTurnedInXP(2650); QR.NoteDungeonXP(2650 + 300, 15700) -- a turn-in inside, plus a kill
  QR.NoteDungeonXP(5000, 15700)
  local m = QuestRouteDB.dungeonKillXP[inside]
  tl(string.format('measured in Wailing Caverns: %.3f levels of kill XP (5700 xp of 15700)', m.levels))
  tl('used near level ' .. m.level .. ': ' .. tostring(QR.DungeonKillLevels(inside, m.level) ~= nil) .. '; 5 levels away: ' .. tostring(QR.DungeonKillLevels(inside, m.level + 5) ~= nil))
  inside = nil
  tl('/hw killxp: ' .. QR.KillXPLine())
  -- shipped measurements (DungeonKillXP.lua): used when you haven't measured it yourself
  QR.dungeonKillXPShipped = { ['Ragefire Chasm'] = { { 13, 0.30 }, { 16, 0.25 } }, ['Wailing Caverns'] = { { 18, 0.9 } } }
  tl('Ragefire Chasm at 15, from players: ' .. tostring(QR.DungeonKillLevels('Ragefire Chasm', 15)) ..
    '; Wailing Caverns at 18, yours first: ' .. string.format('%.3f', QR.DungeonKillLevels('Wailing Caverns', 18)))
  QR.dungeonKillXPShipped = {}
  -- tags
  local function tags(d) local t = {} for _, x in ipairs(QR.DungeonTags(d)) do t[#t + 1] = x.text end return table.concat(t, ' | ') end
  tl('tags: ' .. tags({ level = 'high', nQuests = 6, worth = 1.24, gear = { slots = 5 }, spelunker = 'Novice Spelunker', minL = 17 }))
  tl('tags, kills measured: ' .. tags({ level = 'high', nQuests = 6, worth = 1.6, killsMeasured = true, minL = 17 }))
  tl('tags, gear only: ' .. tags({ level = 'medium', nQuests = 0, worth = 0, gear = { slots = 1 }, minL = 13 }))
  tl('tags, nothing: ' .. tags({ level = 'low', nQuests = 0, worth = 0, minL = 13 }))
  tl('tags, too low: ' .. tags({ level = 'wait', minL = 23 }))
  -- Legacy read when drawn: the analysis can run before Legacy data has loaded (Sam, 5 Dec)
  local sn = QR.SpelunkerNeed
  QR.SpelunkerNeed = function(n) if n == 'The Deadmines' then return 'Novice Spelunker' end end
  tl('tags, Legacy found when drawn: ' .. tags({ name = 'The Deadmines', level = 'medium', nQuests = 0, worth = 0, gear = { slots = 5 }, minL = 17 }))
  QR.SpelunkerNeed = sn
  -- the tooltip: a few facts, label and value
  local function tip(d)
    local t = {}
    for _, l in ipairs(QR.DungeonTipLines(d)) do
      t[#t + 1] = type(l) == 'table' and (l.left .. ': ' .. (l.right or '')) or (l == '' and '-' or l)
    end
    return table.concat(t, ' / ')
  end
  tl('tooltip: ' .. tip({ name = 'Shadowfang Keep', minL = 18, maxL = 25, level = 'high', nQuests = 3, worth = 0.9, reach = 19.7,
    gear = { slots = 5 }, spelunker = 'Novice Spelunker' }))
  tl('tooltip, too low: ' .. tip({ name = 'Razorfen Kraul', minL = 24, maxL = 32, level = 'wait' }))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
