exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  LegacySystemFrame_LoadUI = function() end
  GetCategoryList = function() return { 15001 } end
  GetCategoryInfo = function(c) return 'Adventure', -1 end
  GetCategoryNumAchievements = function() return 1 end
  GetAchievementInfo = function(c, i) return 9001, 'Explore Durotar', 0, false, nil, nil, nil, 'Explore Durotar.', 0, nil, nil, false, false end
  GetAchievementNumCriteria = function() return 2 end
  GetAchievementCriteriaInfo = function(id, j) return j == 1 and 'Razor Hill' or 'Kolkar Crag', 0, j == 1, 0, 0, nil, nil, 0 end
  local text = QR.LegacyDump()
  TL[#TL+1] = text
  SlashCmdList.QUESTROUTE('legacy')
  TL[#TL+1] = 'copy window shows the dump: ' .. tostring(QuestRouteCopy and QuestRouteCopy.eb and QuestRouteCopy.eb.text and QuestRouteCopy.eb.text:find('Explore Durotar') ~= nil)
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
