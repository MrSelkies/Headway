exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.last = QR.Compute()
  -- returning user from 2.x
  QuestRouteDB.seenVersion = nil; QuestRouteDB.tourDone = true
  local picked = false
  local sp = QR.ShowSessionPicker
  QR.ShowSessionPicker = function() picked = true end
  QR.sessionStats.goalShown = false
  QR.MaybeShowGoal(QR.last)
  local w = QuestRouteWhatsNew
  tl('returning user: whats new shown ' .. tostring(w and w.shown) .. ', picker yet ' .. tostring(picked))
  w.go.scripts.OnClick(w.go)
  tl('after Continue: whats new shown ' .. tostring(w.shown) .. ', picker ' .. tostring(picked) .. ', seen ' .. tostring(QuestRouteDB.seenVersion))
  picked = false; QR.sessionStats.goalShown = false
  QR.MaybeShowGoal(QR.last)
  tl('next login: whats new ' .. tostring(w.shown) .. ', picker ' .. tostring(picked))
  -- brand-new install
  QuestRouteDB = {}
  tl('new install shows whats new: ' .. tostring(QR.ShouldShowWhatsNew()))
  QR.ShowSessionPicker = sp
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
