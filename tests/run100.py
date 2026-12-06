exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute(open('zoneindex_real.lua').read())
# Where to level, by runway: how many levels each zone's quests carry you from where you are
# (QR.ZoneRunway). Sam's druid at 24, questing in Thousand Needles (5 Dec): the chooser said the
# Barrens was a little better, on its quest count, though the Barrens' quests are nearly done for
# him and Thousand Needles' are just opening. Real data: Questie's quests in both zones from his
# saved index, and the quests he had done. (Every quest counts as one for him here: the faction
# and class filter needs Questie's full data.)
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  Questie = Questie or {}; Questie.db = { char = { complete = REAL_DONE } }
  local AREA = { [17] = 1413, [400] = 1441 }
  local uma, zmo, dfa, qfm, uxp = QR.UiMapForArea, QR.ZoneMapOf, QR.DungeonForArea, QR.QuestForMe, UnitXP
  QR.UiMapForArea = function(a) return AREA[a] end
  QR.ZoneMapOf = function(u) return u end
  QR.DungeonForArea = function() return nil end
  QR.QuestForMe = function() return true end
  QR.SetZoneQuestIndex(REAL_ZONE_INDEX)
  for _, lv in ipairs({ 22, 24, 26 }) do
    UnitXP = function() return math.floor(0.5 * QR.xpToLevel[lv]) end
    local st = { level = lv, quests = {} }
    local b, bReach, bN = QR.ZoneRunway(1413, st)
    local t, tReach, tN = QR.ZoneRunway(1441, st)
    tl(string.format('level %d.5: the Barrens %.1f levels (to %.1f, %d quests), Thousand Needles %.1f levels (to %.1f, %d quests)',
      lv, b, bReach, bN, t, tReach, tN))
  end
  QR.UiMapForArea, QR.ZoneMapOf, QR.DungeonForArea, QR.QuestForMe, UnitXP = uma, zmo, dfa, qfm, uxp
  QR.SetZoneQuestIndex(nil)
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
