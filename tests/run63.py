exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
# Walking over real ground: routes on the terrain grid between known places, that the grid
# goes around cliffs, falls back where it has no route, and that the background queue works.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local N = QR.flightNodes
  local function node(id) local n = N[id]; return { cont = n[2], x = n[3], y = n[4] } end
  local function show(label, a, b)
    local A, B = node(a), node(b)
    local t = QR.TerrainRouteNow(A, B)
    local straight = math.sqrt((A.x - B.x) ^ 2 + (A.y - B.y) ^ 2)
    if t then
      tl(string.format('%-34s straight %5d  ground %5d  ratio %.2f  turns %d', label, straight, t.yards, t.yards / straight, #t.via))
    else
      tl(string.format('%-34s straight %5d  no ground route', label, straight))
    end
    return t
  end
  show('Orgrimmar -> Crossroads', 23, 25)
  show('Crossroads -> Camp Taurajo', 25, 77)
  show('Crossroads -> Ratchet', 25, 80)
  show('Camp Taurajo -> Marshal\\'s Refuge', 77, 79)
  show('Stormwind -> Lakeshire', 2, 5)
  show('Southshore -> Refuge Pointe', 14, 16)
  show('Ironforge -> Thelsamar', 6, 8)
  -- The Great Lift isn't terrain: the long way round is not believed, the estimate stays.
  local A, B = node(77), node(79)
  tl('Taurajo -> Marshal\\'s: ground route used for the leg: ' .. tostring(QR.GroundRoute(A, B, true) ~= nil))
  -- waypoints are on the same continent and in order
  local t = QR.TerrainRouteNow(node(25), node(77))
  local okPts = true
  for _, v in ipairs(t.via) do if v.cont ~= 1 then okPts = false end end
  tl('waypoints on Kalimdor: ' .. tostring(okPts))
  -- the queue: unknown at first, worked out in the background, then known
  local P, Q = { cont = 1, x = -500, y = -2700 }, { cont = 1, x = -900, y = -2400 }
  tl('before: ' .. tostring(QR.TerrainRoute(P, Q)) .. ', queued ' .. QR.TerrainQueueLength())
  for _ = 1, 50 do if QR.TerrainQueueLength() == 0 then break end; local f = QR.__terrainRunner; if f then f() end end
  local r = QR.TerrainRoute(P, Q)
  tl('after: ' .. (r and string.format('%d yards', r.yards) or tostring(r)) .. ', queued ' .. QR.TerrainQueueLength())
  tl('WalkDist uses it: ' .. tostring(math.floor(QR.WalkDist(P, Q)) == math.floor(r.yards)))
  tl('ViaPoints from the ground: ' .. tostring(#QR.ViaPoints(P, Q) == #r.via))
  -- different continents or no grid: nothing
  tl('other continent: ' .. tostring(QR.TerrainRoute(node(23), node(2))))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for line in rt.eval("TL").values(): print(line)
