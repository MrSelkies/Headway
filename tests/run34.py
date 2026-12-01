exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  if QR.SetupMinimap then pcall(QR.SetupMinimap) end
  local b = QuestRouteMinimapButton
  local click = rawget(b, 'scripts').OnClick
  local before = QR.Opt('showArrow')
  IsAltKeyDown = function() return true end
  click(b, 'LeftButton')
  local after1 = QR.Opt('showArrow')
  click(b, 'RightButton')
  local after2 = QR.Opt('showArrow')
  IsAltKeyDown = function() return false end
  local compactBefore = QuestRouteCompact and QuestRouteCompact.shown
  TL[#TL+1] = 'arrow before ' .. tostring(before) .. ', alt-click -> ' .. tostring(after1) .. ', alt-right-click -> ' .. tostring(after2)
  GameTooltip.lines = {}
  QR.FillMinimapTooltip(GameTooltip)
  end)
  if not ok then TL[#TL+1] = 'ERROR ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
