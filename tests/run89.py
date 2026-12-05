exec(open("run20.py").read().split('if sc == "route":')[0])
# Pins are the game's own map pin only. Headway never calls TomTom, even when a global TomTom exists
# (Shortest Path Forever defines one when TomTom isn't installed; Headway's pins went there and said
# "TomTom arrow set" to players who never had TomTom. TomTom was never part of Headway: Sam, 4 Dec).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local calls = 0
  local saved = TomTom
  TomTom = { AddWaypoint = function() calls = calls + 1; return { 'uid' } end, RemoveWaypoint = function() calls = calls + 1 end }
  QR.SetWaypoint({ uiMap = 1413, zx = 50, zy = 50, label = 'x' }, true, true)
  tl('with a global TomTom around: TomTom called ' .. calls .. ' times; pin via: ' .. tostring(QR.activePin and QR.activePin.via))
  QR.ClearWaypoint(true)
  tl('after clearing: TomTom called ' .. calls .. ' times')
  TomTom = saved
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
