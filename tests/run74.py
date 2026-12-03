exec(open("run20.py").read().split('if sc == "route":')[0])
# Auto-pin: the route's first stop is pinned quietly and follows the route; your own pins and map
# waypoints are left alone; unpinning a stop keeps it unpinned until the route moves on.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local said = 0
  local p = print
  print = function(...) said = said + 1 end
  local function pinText() return LAST_PIN and string.format('%d %.2f,%.2f', LAST_PIN.uiMapID, LAST_PIN.x, LAST_PIN.y) or 'none' end
  QuestRouteDB.autoPinNoted = nil
  local toasts = 0
  local st = QR.ShowToast
  QR.ShowToast = function(...) toasts = toasts + 1 end
  local r0 = QR.Compute()
  -- stops out in the Barrens (the test world's stops are in Orgrimmar, which refuses pins)
  local function stop(label, x, y, id) return { label = label, uiMap = 1413, zx = x, zy = y, items = { { q = { id = id } } } } end
  local stops = { stop('Crossroads', 52, 30, 101), stop('Far Watch', 62, 20, 102), stop('Ratchet', 63, 37, 103) }
  local r = { st = r0.st, route = { stops = stops } }
  tl('first stop: ' .. tostring(stops[1].label))
  QR.CheckAutoAdvance(r)
  tl('auto-pinned: ' .. pinText() .. ', ours ' .. tostring(QR.activePin and QR.activePin.auto) .. ', chat lines ' .. said .. ', note shown ' .. tostring(QuestRouteDB.autoPinNoted))
  QR.CheckAutoAdvance(r)
  tl('same stop again: still ' .. pinText())
  -- you unpin it: it stays unpinned while it's still the first stop
  QR.ClearWaypoint(true)
  QR.CheckAutoAdvance(r)
  tl('after unpin: ' .. pinText())
  -- the stop's centre shifts a little as objectives get done: same stop, no re-pin
  QR.ClearWaypoint(true); QR.CheckAutoAdvance(r)
  stops[1].zx = 52.6
  QR.CheckAutoAdvance(r)
  tl('centre shifted: ' .. pinText() .. ' (still unpinned)')
  -- the route moves on: the new first stop gets pinned
  local r2 = { st = r.st, route = { stops = { stops[2], stops[3] } } }
  QR.CheckAutoAdvance(r2)
  tl('route moved on: ' .. pinText() .. ' (' .. tostring(stops[2].label) .. ')')
  -- your own pin on a later stop stays put
  local s3 = stops[3]
  QR.SetWaypoint({ uiMap = s3.uiMap, zx = s3.zx, zy = s3.zy, label = s3.label }, true)
  QR.CheckAutoAdvance({ st = r.st, route = { stops = { stops[1] } } })
  tl('your pin on stop 3: ' .. pinText() .. ', ours ' .. tostring(QR.activePin and QR.activePin.auto))
  -- a map waypoint you placed yourself stays put too
  QR.activePin = nil
  C_Map.SetUserWaypoint({ uiMapID = 1413, x = 0.5, y = 0.5 })
  QR.autoPinKey = nil
  QR.CheckAutoAdvance(r)
  tl('your own map waypoint: ' .. pinText())
  -- option off: nothing is pinned by itself
  C_Map.ClearUserWaypoint()
  QR.SetOpt('autoPin', false)
  QR.autoPinKey = nil
  QR.CheckAutoAdvance(r)
  tl('option off: ' .. pinText())
  QR.SetOpt('autoPin', true)
  tl('notes shown in all: ' .. toasts)
  QR.ShowToast = st
  print = p
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
