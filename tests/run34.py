exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  if QR.SetupMinimap then pcall(QR.SetupMinimap) end
  local b = QuestRouteMinimapButton
  local click = rawget(b, 'scripts').OnClick
  local compactBefore = QuestRouteCompact and QuestRouteCompact.shown
  GameTooltip.lines = {}
  QR.FillMinimapTooltip(GameTooltip)
  end)
  if not ok then TL[#TL+1] = 'ERROR ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
