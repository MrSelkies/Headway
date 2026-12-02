# The Reload UI icon's confirm panel opens on the first click (a new frame starts out shown, which
# used to make the toggle close it straight away), and a second click closes it.
exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  -- in the game a new frame starts out shown (the mock's start hidden)
  local cf = CreateFrame
  CreateFrame = function(...) local f = cf(...); f.shown = true; return f end
  local anchor = CreateFrame("Frame", nil, UIParent)
  QR.ShowReloadConfirm(anchor)
  TL[#TL+1] = 'first click: panel shown ' .. tostring(QuestRouteReloadConfirm:IsShown())
  QR.ShowReloadConfirm(anchor)
  TL[#TL+1] = 'second click: panel shown ' .. tostring(QuestRouteReloadConfirm:IsShown())
  QR.ShowReloadConfirm(anchor)
  TL[#TL+1] = 'third click: panel shown ' .. tostring(QuestRouteReloadConfirm:IsShown())
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
