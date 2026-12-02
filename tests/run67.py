exec(open("run20.py").read().split('if sc == "route":')[0])
# The guide window has a "Take the tour" button: it closes the guide and starts the first-run
# tour, even after the tour was done once.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QuestRouteDB.tourDone = true
  QR.ShowHelp()
  local b = QuestRouteHelp.tourBtn
  tl('button: ' .. tostring(b and b.text.text))
  b.scripts.OnClick(b)
  tl('guide closed: ' .. tostring(not QuestRouteHelp.shown))
  tl('tour showing: ' .. tostring(QuestRouteTour and QuestRouteTour.shown) .. ', first step: ' .. tostring(QuestRouteTour and QuestRouteTour.title.text))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
