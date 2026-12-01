exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local st = QR.Gather()
  local m = 1413
  local function W(zx, zy) local c, x, y = QR.ToWorld(m, zx / 100, zy / 100); return { cont = c, x = x, y = y, uiMap = m, zx = zx, zy = zy } end
  -- a valley: box 20-40 x 20-60, single exit on its east side at (42, 30)
  QR.enclosures = { testValley = { name = "Test Valley", m = m, box = { 20, 20, 40, 60 }, exits = { { 42, 30 } } } }
  local inside, outside = W(30, 55), W(60, 55)
  tl(string.format('inside to outside: straight %.0f yd, on foot %.0f yd', QR.StraightDist(inside, outside), QR.Dist(inside, outside)))
  local via = QR.ViaPoints(inside, outside)
  local ex = W(42, 30)
  tl(string.format('walks through %d point(s), %.0f yd from the exit seed', #via, via[1] and QR.StraightDist(via[1], ex) or -1))
  tl(string.format('both inside: on foot = straight: %s', tostring(math.abs(QR.Dist(inside, W(25, 40)) - QR.StraightDist(inside, W(25, 40))) < 1)))
  -- the arrow, standing inside, next stop outside
  QR.PlayerPosition = function() return { cont = inside.cont, x = inside.x, y = inside.y, mapID = m } end
  QR.last = QR.last or QR.Compute()
  QR.last.route.stops = { { cont = outside.cont, x = outside.x, y = outside.y, uiMap = m, zx = 60, zy = 55, label = 'Sen\\'jin', items = {}, travel = { mode = 'walk' } } }
  QR.activePin = nil
  local t = QR.ArrowTarget()
  tl(string.format('arrow: %.0f yd from the exit, label "%s", note "%s"', QR.StraightDist(t, ex), t.label, tostring(t.note)))
  -- map lines bend through the exit
  QR.last.st.player = QR.PlayerPosition()
  local legs = QR.RouteLegs(5)
  tl('map legs: ' .. #legs .. ' (through the exit: ' .. tostring(#legs == 2 and QR.StraightDist(legs[1].b, ex) < 1) .. ')')
  -- a quest giver beside the road out (between the exit and the stop), 300+ yd from you and the stop
  local roadside = W(51, 43)
  tl(string.format('roadside giver: %.0f yd from you, %.0f yd from the stop', QR.StraightDist(inside, roadside), QR.StraightDist(outside, roadside)))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
