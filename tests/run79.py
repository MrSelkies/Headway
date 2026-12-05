exec(open("run20.py").read().split('if sc == "route":')[0])
# What a zone still holds for you (#37 follow-up): every quest Questie knows there, not just what's
# open this minute. Chains inside the zone count; quests needing something outside it don't; done,
# gray and red quests don't; green ones are counted apart.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  Questie = Questie or {}
  Questie.db = { char = { complete = { [900] = true, [905] = true } } } -- 900: done earlier; 905: done here
  QR.UiMapForArea = (function(f) return function(a) if a == 331 then return 1440 end return f(a) end end)(QR.UiMapForArea)
  local qfm = QR.QuestForMe
  QR.QuestForMe = function(id) return id ~= 908 end -- 908: the other faction's
  QR.SetZoneQuestIndex({ [331] = {
    { 901, 22, 20 },                               -- open now
    { 902, 23, 21, { g = { 901 } } },              -- after 901, same zone: counts
    { 903, 24, 22, { s = { 900, 950 } } },          -- after 900 (done): counts
    { 904, 24, 22, { g = { 990 } } },               -- after a quest elsewhere, not done: doesn't
    { 905, 22, 20 },                               -- done: doesn't
    { 906, 12, 10 },                               -- gray at 23: doesn't
    { 907, 19, 17 },                               -- green: counted apart
    { 908, 23, 20 },                               -- the other faction's: doesn't
    { 909, 30, 28 },                               -- red / too high: doesn't
    { 910, 25, 25 },                               -- required level 25, you're 23: not yet, but soon
    { 911, 24, 22, { g = { 902 } } },              -- a chain of two in the zone: counts
  } })
  local good, green = QR.ZoneQuestsForYou(1440, { level = 23, quests = {} })
  tl('Ashenvale at 23: ' .. tostring(good) .. ' at your level, ' .. tostring(green) .. ' green (expect 4 and 1)')
  local _, _, soon, worth = QR.ZoneQuestsForYou(1440, { level = 23, quests = {} })
  tl(string.format('opening as you level: %s (expect 1: 910, not 909); weighed %.2f', tostring(soon), worth))
  -- with 904's prerequisite in your log, it counts too
  good, green = QR.ZoneQuestsForYou(1440, { level = 23, quests = { { id = 990 } } })
  tl('with 990 in your log: ' .. tostring(good) .. ' at your level')
  QR.QuestForMe = qfm
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
