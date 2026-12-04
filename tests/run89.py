exec(open("run20.py").read().split('if sc == "route":')[0])
# Pins go to TomTom only when the real TomTom addon is loaded. Shortest Path Forever defines a global
# TomTom of its own when TomTom isn't installed; Headway's pins went there, started its journeys and
# said "TomTom arrow set" to players who never had TomTom (Sam, 4 Dec).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local calls = 0
  local saved = { TomTom, C_AddOns, IsAddOnLoaded }
  TomTom = { AddWaypoint = function() calls = calls + 1; return { 'uid' } end, RemoveWaypoint = function() end }
  C_AddOns = { IsAddOnLoaded = function(name) return false end }
  tl('a stand-in TomTom (Shortest Path Forever), no TomTom addon: real TomTom? ' .. tostring(QR.HasRealTomTom()))
  QR.SetWaypoint({ uiMap = 1413, zx = 50, zy = 50, label = 'x' }, true, true)
  tl('   the stand-in was called ' .. calls .. ' times; pin via: ' .. tostring(QR.activePin and QR.activePin.via))
  QR.ClearWaypoint(true)
  C_AddOns = { IsAddOnLoaded = function(name) return name == 'TomTom' end }
  tl('the TomTom addon loaded: real TomTom? ' .. tostring(QR.HasRealTomTom()))
  QR.SetWaypoint({ uiMap = 1413, zx = 50, zy = 50, label = 'x' }, true, true)
  tl('   TomTom was called ' .. calls .. ' time(s); pin via: ' .. tostring(QR.activePin and QR.activePin.via))
  QR.ClearWaypoint(true)
  TomTom, C_AddOns, IsAddOnLoaded = saved[1], saved[2], saved[3]
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
