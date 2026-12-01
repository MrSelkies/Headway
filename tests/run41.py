exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local st = QR.Gather()
  QR.FreeBagSlots = function() return 1 end
  QR.LowestDurability = function() return 1 end
  QR.NeedsTraining = function() return false end
  local V
  QR.NearestTownsfolk = function(kind, s, from)
    from = from or s.player
    local d = QR.Dist(from, V)
    return { name = 'Vendor', cont = V.cont, x = V.x, y = V.y, distance = d }
  end
  local c, X, Y = st.player.cont, st.player.x, st.player.y
  local items = { { spot = { cont = c, x = X + 800, y = Y } } } -- a quest stop 800 yd east
  local function run(label, vx)
    V = { cont = c, x = X + vx, y = Y }
    local stops = QR.ServiceStops(st, items)
    tl(label .. ': ' .. (#stops > 0 and (stops[1].kind .. ' stop - ' .. stops[1].why) or 'no stop'))
  end
  run('vendor 120 yd from you', 120)
  run('vendor 500 yd away, nowhere near the route', -500)
  run('vendor 500 yd from you but 100 yd from a quest stop', 700)
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
