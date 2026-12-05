exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local AREA = { [154] = 1420, [14] = 1411, [17] = 1413, [85] = 1420, [215] = 1412, [130] = 1421, [406] = 1442, [331] = 1440, [400] = 1441 }
  local NAME = { [1411] = 'Durotar', [1413] = 'The Barrens', [1420] = 'Tirisfal Glades', [1412] = 'Mulgore', [1421] = 'Silverpine Forest',
    [1442] = 'Stonetalon Mountains', [1440] = 'Ashenvale', [1441] = 'Thousand Needles' }
  local CONT = { [1411] = 1, [1413] = 1, [1412] = 1, [1442] = 1, [1440] = 1, [1441] = 1, [1420] = 0, [1421] = 0 }
  QR.UiMapForArea = function(a) return AREA[a] end
  QR.MapName = function(m) return NAME[m] end
  QR.ToWorld = function(m) return CONT[m], 0, 0 end
  QR.cities = {}
  if QR.ClearUiMapByName then QR.ClearUiMapByName() end -- (built earlier from the test world's maps)
  QR.IsEnemyZone = function() return false end
  C_Map = C_Map or {}
  C_Map.GetMapInfo = function(id) return NAME[id] and { name = NAME[id], mapType = 3 } or nil end
  -- quests: zone, level
  local Q = {}
  local function add(area, n, lvl) for i = 1, n do Q[#Q + 1] = { area = area, lvl = lvl } end end
  local og = QR.dbGet
  local avail = {}
  QR.dbGet = function(kind, id, field)
    local q = Q[id]
    if kind == 'Quest' and q then
      if field == 'zoneOrSort' then return q.area end
      if field == 'questLevel' then return q.lvl end
      if field == 'requiredLevel' then return q.lvl - 2 end
    end
    return og(kind, id, field)
  end
  QuestieLoader = { ImportModule = function() return { __availableQuests = avail } end }
  QR.QuestForMe = function() return true end
  local function run(level, mapID, setup)
    for k in pairs(Q) do Q[k] = nil end
    for k in pairs(avail) do avail[k] = nil end
    setup()
    for id in pairs(Q) do avail[id] = true end
    QR.ClearZoneCache()
    local st = { level = level, quests = {}, faction = 'Horde', player = { mapID = mapID, cont = CONT[mapID] } }
    local z = QR.ZoneAdvice(st)
    local nx = {}
    for _, e in ipairs(z.next) do nx[#nx + 1] = e.name end
    tl(string.format('L%d in %s: moveOn=%s | next: %s | upcoming: %s | %s', level, NAME[mapID], tostring(z.moveOn),
      table.concat(nx, ', '), z.upcoming and (z.upcomingAt .. ' ' .. z.upcoming.name) or '-', z.advice or ''))
  end
  -- Sam's case: level 7 troll in Durotar, lots left; quests also open in other starting zones
  run(7, 1411, function() add(14, 17, 7); add(85, 20, 6); add(215, 20, 6); add(17, 4, 9) end)
  -- level 10, Durotar nearly done
  run(10, 1411, function() add(14, 2, 9); add(85, 10, 9); add(215, 10, 9); add(17, 25, 12); add(130, 20, 12) end)
  -- undead at 10 in Tirisfal, outleveled
  run(10, 1420, function() add(85, 8, 9); add(17, 25, 12); add(130, 20, 12); add(14, 6, 9) end)
  -- level 22 in the Barrens, plenty left; near top? (10-25) no
  run(22, 1413, function() add(17, 15, 22); add(406, 12, 22); add(331, 14, 23) end)
  -- level 24 in the Barrens nearly dry
  run(24, 1413, function() add(17, 2, 22); add(406, 12, 24); add(331, 14, 25); add(400, 6, 26) end)
  -- Sam's undead at 7 in Tirisfal: one quest filed under Tirisfal, twelve under Deathknell (a
  -- subzone, same map). Counted by area, Headway said Tirisfal was done and to move on to Tirisfal.
  run(7, 1420, function() add(85, 12, 6); add(154, 1, 7); add(17, 4, 12) end)
  QR.dbGet = og
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
