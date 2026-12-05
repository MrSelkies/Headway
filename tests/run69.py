exec(open("run20.py").read().split('if sc == "route":')[0])
# The startup indexes are saved between sessions (so a login doesn't re-decode all of Questie's
# data) and only trusted while Questie's version and the game build are the same.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.BuildDungeonIndex(function() end)
  QR.BuildRewardIndex(function() end)
  QR.BuildChainIndex(function() end)
  local c = QuestRouteDB.indexCache
  tl('saved: ' .. tostring(c ~= nil) .. ' dungeonQuests=' .. tostring(c and c.dungeonQuests2 ~= nil)
    .. ' rewardItems=' .. tostring(c and c.rewardItems ~= nil) .. ' questChains=' .. tostring(c and c.questChains ~= nil))
  tl('read back while unchanged: ' .. tostring(QR.SavedIndex('questChains') ~= nil))
  local realGet = C_AddOns and C_AddOns.GetAddOnMetadata
  local realGlobal = GetAddOnMetadata
  local function fake(addon, field) if addon == 'Questie' then return '99.0.0' end return realGet and realGet(addon, field) or nil end
  if C_AddOns then C_AddOns.GetAddOnMetadata = fake end
  GetAddOnMetadata = fake
  tl('after a Questie update: ' .. tostring(QR.SavedIndex('questChains')))
  if C_AddOns then C_AddOns.GetAddOnMetadata = realGet end
  GetAddOnMetadata = realGlobal
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
