exec(open("run20.py").read().split('if sc == "route":')[0])
# Auto-pin after a /reload: the game keeps the map pin, Headway's memory of it is gone. Its own pin
# from before the reload looked like one of yours, and auto-pin stopped for good (Sam, 5 Dec). A map
# pin you set yourself is still left alone.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  print = function() end
  QR.ShowToast = function() end
  C_Map.GetUserWaypoint = function() return LAST_PIN end
  local function pinText() return LAST_PIN and string.format('%d %.2f,%.2f', LAST_PIN.uiMapID, LAST_PIN.x, LAST_PIN.y) or 'none' end
  local r0 = QR.Compute()
  local function route(id, x) return { st = r0.st, route = { stops = { { label = 'Stop', uiMap = 1413, zx = x, zy = 30, items = { { q = { id = id } } } } } } } end
  QR.ClearWaypoint(true); LAST_PIN = nil; QR.autoPinKey = nil
  QR.CheckAutoAdvance(route(101, 52))
  tl('before the reload: ' .. pinText())
  local function reload() QR.activePin = nil; QR.autoPinKey = nil end
  reload()
  QR.CheckAutoAdvance(route(102, 60))
  tl('after a reload, next stop: ' .. pinText() .. ', ours ' .. tostring(QR.activePin and QR.activePin.auto))
  -- your own map pin, set in the game's map
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(1413, 0.10, 0.10))
  reload()
  QR.CheckAutoAdvance(route(103, 70))
  tl('your own map pin, after a reload: ' .. pinText())
  -- a pin you clicked in Headway, then a reload: still yours
  QR.ClearWaypoint(true)
  QR.SetWaypoint({ uiMap = 1413, zx = 20, zy = 20, label = 'mine' }, true)
  reload()
  QR.CheckAutoAdvance(route(104, 75))
  tl('your Headway pin, after a reload: ' .. pinText())
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
