exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute(open('legacymock.lua').read())
# In game, Legacy progress is read in the background a few ms a frame (never inside a refresh),
# not before a few seconds after login, and your class's tier ids are saved after the first read.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.legacySync = false
  local clock = 0
  debugprofilestop = function() clock = clock + 1; return clock end
  local now = 100
  GetTime = function() return now end
  QR.loginTime = 98
  QR.LegacyDirty()
  tl('2 s after login: ' .. tostring(QR.LegacyData()))
  now = 120
  local before = #ALL_FRAMES
  tl('first call later: ' .. tostring(QR.LegacyData()) .. ' (reading started)')
  local runner
  for i = #ALL_FRAMES, 1, -1 do local f = ALL_FRAMES[i]; if f.scripts and f.scripts.OnUpdate and f.shown then runner = f break end end
  local frames = 0
  while runner and runner.shown and frames < 500 do runner.scripts.OnUpdate(runner); frames = frames + 1 end
  local d = QR.LegacyData()
  tl('after ' .. (frames > 1 and 'several' or tostring(frames)) .. ' frames: explore ' .. (d and (d.explore.done .. '/' .. d.explore.total) or 'nil'))
  local cls = UnitClass('player')
  tl('class tier ids saved: ' .. tostring(QuestRouteDB.legacyClassIds and QuestRouteDB.legacyClassIds[cls] ~= nil))
  QR.legacySync = true
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
