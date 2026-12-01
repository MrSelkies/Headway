exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  SlashCmdList.QUESTROUTE("compact"); QR.Refresh()
  local T = 1000
  GetTime = function() return T end
  QR.lastRefreshTime = T; QR.lastRefreshPos = QR.PlayerPosition and QR.PlayerPosition()
  local n = 0
  local real = QR.Refresh
  -- count refreshes via lastRefreshTime moving
  local function tick(sec) T = T + sec; local before = QR.lastRefreshTime; QR.WatchTick(); if QR.lastRefreshTime ~= before then n = n + 1 end end
  for i = 1, 4 do tick(1) end
  tl('after 4 s standing still: refreshes ' .. n)
  tick(1)
  tl('after 5 s: refreshes ' .. n)
  QR.SetOpt('refresh', 10); n = 0
  for i = 1, 9 do tick(1) end
  tl('setting 10 s, after 9 s: ' .. n)
  tick(1)
  tl('after 10 s: ' .. n)
  QR.SetOpt('refresh', 5)
  end)
  if not ok then tl('ERROR ' .. tostring(e)) end
""")
for l in rt.globals().TL.values(): print(l)
