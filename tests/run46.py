exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local m = 1413
  local function W(zx, zy) local c, x, y = QR.ToWorld(m, zx / 100, zy / 100); return { cont = c, x = x, y = y, uiMap = m, zx = zx, zy = zy } end
  QR.enclosures = { learnMe = { name = "Learn Me", m = m, box = { 20, 20, 40, 60 }, exits = {} } }
  QuestRouteDB.cityExits = {}
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  local inside, outside = W(30, 55), W(60, 55)
  tl(string.format('before walking out: straight %.0f, on foot %.0f, via %d point(s)', QR.StraightDist(inside, outside), QR.Dist(inside, outside), #QR.ViaPoints(inside, outside)))
  -- walk out across the east edge at (40, 30), sampling like the game does
  local path = { W(38, 30), W(39.5, 30), W(40.5, 30), W(42, 30) }
  for _, p in ipairs(path) do
    QR.PlayerPosition = function() return { cont = p.cont, x = p.x, y = p.y, mapID = m } end
    QR.TrackCityExits()
  end
  local learned = QuestRouteDB.cityExits.learnMe
  tl('exits learned: ' .. (learned and #learned or 0) .. (learned and learned[1] and string.format(' (%.0f yd from where you crossed)', QR.StraightDist(learned[1], W(40, 30))) or ''))
  local a, b = W(30, 55), W(60, 55) -- fresh points (no cached area)
  tl(string.format('after: on foot %.0f, via %d point(s)', QR.Dist(a, b), #QR.ViaPoints(a, b)))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
