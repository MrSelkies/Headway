exec(open("run20.py").read().split('if sc == "route":')[0])
# Auto-pin when the game refuses the map pin for a moment (a new character's first seconds): the
# next refresh tries again, instead of treating the step as pinned (Sam, 4 Dec: a fresh Human's
# first step wasn't pinned until he clicked the pin).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  print = function() end
  QR.ShowToast = function() end
  local function pinText() return LAST_PIN and string.format('%d %.2f,%.2f', LAST_PIN.uiMapID, LAST_PIN.x, LAST_PIN.y) or 'none' end
  local r0 = QR.Compute()
  local stops = { { label = 'Crossroads', uiMap = 1413, zx = 52, zy = 30, items = { { q = { id = 101 } } } } }
  local r = { st = r0.st, route = { stops = stops } }
  QR.ClearWaypoint(true); LAST_PIN = nil; QR.autoPinKey = nil
  local can = C_Map.CanSetUserWaypointOnMap
  local refuse = true
  C_Map.CanSetUserWaypointOnMap = function(m) if refuse then return false end return can(m) end
  QR.CheckAutoAdvance(r)
  tl('game refuses the pin: ' .. pinText() .. ', remembered as pinned ' .. tostring(QR.autoPinKey ~= nil))
  refuse = false
  QR.CheckAutoAdvance(r)
  tl('next refresh: ' .. pinText() .. ', ours ' .. tostring(QR.activePin and QR.activePin.auto))
  -- unpinning by hand still sticks
  QR.ClearWaypoint(true)
  QR.CheckAutoAdvance(r)
  tl('after you unpin: ' .. pinText())
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
