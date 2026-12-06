-- Headway: core logic.
-- Read-only by design: it reads your quest log, level, position, gear and Questie's
-- quest database, and turns them into a suggested order. It never moves your character,
-- clicks, casts, accepts or turns in quests, or talks to anything outside the game.

local _, ns = ...
ns = ns or {}
local QR = {}
ns.QR = QR
QuestRouteCore = QR -- global so `/dump QuestRouteCore` works for troubleshooting

local floor, sqrt, max = math.floor, math.sqrt, math.max
local tinsert, tremove, tsort = table.insert, table.remove, table.sort

QR.config = {
  clusterRadius = 350,     -- yards: quests whose spots are this close share one stop
  mixRadius = 80,          -- yards: ...but a quest giver and field work (kill, collect) only this close
  hubRadius = 200,         -- yards: quest givers this close to you come first (take a hub's quests before leaving)
  spotRadius = 300,        -- yards: spawns this close to the nearest one form "the spot"
  baseDistance = 300,      -- yards added to every leg, so value matters as well as distance
  continentPenalty = 8000, -- yard-equivalent cost of changing continent
  farLeg = 2000,           -- yards: legs longer than this get a "hearth or fly" hint
  maxPoints = 80,          -- spawn points sampled per quest
  maxDropSources = 10,     -- NPCs/objects sampled per dropped item
  urgency = 1.0,           -- how strongly nearby stops are pulled to the front of the route
  detourLimit = 2500,      -- yards: a stop adding more than this to the trip...
  detourMinValue = 2.0,    -- ...and worth less than this is listed as out of the way
}

------------------------------------------------------------------------------------------
-- Small helpers
------------------------------------------------------------------------------------------

local function lower(s) return type(s) == "string" and s:lower() or "" end

local function LQ() return rawget(_G, "LibQuestieDB") end

-- Questie's database doesn't change during a session, so each answer is looked up once and kept.
-- (Lookups decode Questie's packed data and were the biggest cost of a refresh.) The cache is
-- emptied when Questie reports it's ready, in case anything was asked before it finished loading.
local dbCache, NIL = {}, {}
local function dbGet(kind, id, key)
  if not id then return nil end
  local ck = kind .. ":" .. tostring(id) .. ":" .. tostring(key)
  local hit = dbCache[ck]
  if hit ~= nil then
    if hit == NIL then return nil end
    return hit
  end
  local L = LQ()
  local entity = L and L[kind]
  if not (entity and entity.Get) then return nil end
  local ok, v = pcall(entity.Get, id, key)
  if not ok then return nil end
  -- "Nothing" is only kept once Questie has said it's ready: before that it may just be loading.
  if v ~= nil then dbCache[ck] = v elseif QR.questieReady then dbCache[ck] = NIL end
  return v
end
-- The same lookup without the cache, for one-off sweeps over all of Questie's quests or items
-- (the startup indexes): caching ~100,000 entries there only made memory and garbage.
function QR.dbGetRaw(kind, id, key)
  if not id then return nil end
  local L = LQ()
  local entity = L and L[kind]
  if not (entity and entity.Get) then return nil end
  local ok, v = pcall(entity.Get, id, key)
  if ok then return v end
  return nil
end
-- How long each startup index may work per frame (ms): they run side by side, a few at a time.
QR.indexBudgetMs = 2

-- The startup indexes (dungeon quests, reward items, quest chains) are saved between sessions and
-- only rebuilt when Questie's data may have changed (its version, or the game build). Rebuilding
-- them decodes ~60,000 Questie entries at every login, which made a lot of garbage (login stutter).
QR.indexFormat = 1
local function IndexKey()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
  local function meta(addon) local ok, v = pcall(get, addon, "Version"); return ok and v or "" end
  local build = GetBuildInfo and select(2, GetBuildInfo()) or ""
  return table.concat({ QR.indexFormat, get and meta("Questie") or "", get and meta("QuestieDB") or "", tostring(build) }, "|")
end
function QR.SavedIndex(name)
  local c = QuestRouteDB and QuestRouteDB.indexCache
  if c and c.key == IndexKey() then return c[name] end
  return nil
end
function QR.SaveIndex(name, data)
  if not QuestRouteDB then return end
  local key = IndexKey()
  local c = QuestRouteDB.indexCache
  if not c or c.key ~= key then c = { key = key }; QuestRouteDB.indexCache = c end
  c[name] = data
end
function QR.ClearDbCache(ready) dbCache = {}; if ready then QR.questieReady = true end; if QR.ClearQuestFixed then QR.ClearQuestFixed() end end

local function ZoneDB()
  local loader = rawget(_G, "QuestieLoader")
  if not (loader and loader.ImportModule) then return nil end
  local ok, mod = pcall(loader.ImportModule, loader, "ZoneDB")
  if ok then return mod end
  return nil
end

local uiMapCache = {}
local function UiMapForArea(areaId)
  if not areaId then return nil end
  local cached = uiMapCache[areaId]
  if cached then return cached end
  local z = ZoneDB()
  if z and z.GetUiMapIdByAreaId then
    local ok, id = pcall(z.GetUiMapIdByAreaId, z, areaId)
    if ok and type(id) == "number" and id > 0 then
      uiMapCache[areaId] = id -- failures are not cached: ZoneDB may simply not be ready yet
      return id
    end
  end
  return nil
end

local function IsDungeonArea(areaId)
  local z = ZoneDB()
  if z and z.IsDungeonZone then
    local ok, r = pcall(z.IsDungeonZone, areaId)
    return ok and r and true or false
  end
  return false
end

local function ToWorld(uiMap, x, y) -- x, y in 0..1
  if not (uiMap and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, uiMap, CreateVector2D(x, y))
  if ok and cont and pos and pos.x then return cont, pos.x, pos.y end
  return nil
end

local mapNames = {}
function QR.MapName(uiMap)
  if not uiMap then return nil end
  if mapNames[uiMap] then return mapNames[uiMap] end
  if C_Map and C_Map.GetMapInfo then
    local ok, info = pcall(C_Map.GetMapInfo, uiMap)
    if ok and info and info.name then
      mapNames[uiMap] = info.name
      return info.name
    end
  end
  return nil
end

local function Straight(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return sqrt(dx * dx + dy * dy)
end

------------------------------------------------------------------------------------------
-- Capital cities: you can only walk in and out through their gates and elevators, so a
-- trip that leaves or enters one is measured through the nearest exit.
-- Exits are learned by watching you cross the city edge (see QR.TrackCityExits); the
-- seeds below are rough starting points that learned exits replace.
------------------------------------------------------------------------------------------

QR.cities = {
  [1454] = "Orgrimmar", [1456] = "Thunder Bluff", [1458] = "Undercity",
  [1453] = "Stormwind City", [1455] = "Ironforge", [1457] = "Darnassus",
}
QR.cityExitSeeds = {
  [1454] = { { uiMap = 1454, zx = 49, zy = 93 } }, -- Orgrimmar main gate (approximate)
}
QR.cityUnknownExitPenalty = 250 -- yards, for a city whose exits haven't been seen yet

-- Enclosed areas inside a zone (a starting valley ringed by mountains): like a city, you can only
-- walk in and out through their exits. `box` is a rough outline in percent on zone map m; the
-- exit seeds are approximate and the exits you actually walk through replace them.
-- An area without exit seeds learns its exit the first time you walk out (until then, trips in or
-- out get a flat allowance instead of a guessed path).
QR.enclosures = {
  -- Durotar: one canyon road east out of the valley
  valleyOfTrials = { name = "Valley of Trials", m = 1411, box = { 37.0, 50.0, 47.5, 75.0 },
    exits = { { 48.0, 64.5 } } },
  -- Dun Morogh: Coldridge Pass, the tunnel to Kharanos
  coldridgeValley = { name = "Coldridge Valley", m = 1426, box = { 20.0, 58.0, 42.5, 86.0 },
    exits = { { 42.6, 63.9 } } },
  -- Mulgore: Red Cloud Mesa, the path down past Antur Fallow toward Bloodhoof Village
  redCloudMesa = { name = "Red Cloud Mesa", m = 1412, box = { 38.5, 70.0, 66.0, 95.0 },
    exits = { { 37.5, 80.5 } } },
  -- Tirisfal Glades: the road east out of Deathknell, past Calvin Montague
  deathknell = { name = "Deathknell", m = 1420, box = { 26.0, 56.0, 37.5, 72.0 },
    exits = { { 38.0, 57.5 } } },
  -- Elwynn Forest: the walled pass south of the abbey (exit learned)
  northshire = { name = "Northshire Valley", m = 1429, box = { 44.0, 32.0, 56.0, 47.0 }, exits = {} },
  -- Teldrassil: the gap south toward Dolanaar (exit learned)
  shadowglen = { name = "Shadowglen", m = 1438, box = { 53.0, 27.0, 65.0, 43.0 }, exits = {} },
}

local cityBounds, seedExits, encBounds = {}, {}, {}

local function EncBounds(key)
  local b = encBounds[key]
  if b == nil then
    b = false
    local e = QR.enclosures[key]
    if e then
      local c1, x1, y1 = ToWorld(e.m, e.box[1] / 100, e.box[2] / 100)
      local c2, x2, y2 = ToWorld(e.m, e.box[3] / 100, e.box[4] / 100)
      if c1 and c2 and c1 == c2 then
        b = { cont = c1, x1 = math.min(x1, x2), x2 = math.max(x1, x2), y1 = math.min(y1, y2), y2 = math.max(y1, y2) }
      end
    end
    encBounds[key] = b
  end
  return b or nil
end

-- Which enclosed area a point is in (its key), or false.
local function EnclosureOf(p)
  if p.qrEnc ~= nil then return p.qrEnc end
  local found = false
  if p.x then
    for key in pairs(QR.enclosures) do
      local b = EncBounds(key)
      if b and b.cont == p.cont and p.x >= b.x1 and p.x <= b.x2 and p.y >= b.y1 and p.y <= b.y2 then found = key break end
    end
  end
  p.qrEnc = found
  return found
end
QR.EnclosureOf = EnclosureOf
local function Bounds(city)
  local b = cityBounds[city]
  if b == nil then
    b = false
    local c1, x1, y1 = ToWorld(city, 0, 0)
    local c2, x2, y2 = ToWorld(city, 1, 1)
    if c1 and c2 and c1 == c2 then
      b = { cont = c1, x1 = math.min(x1, x2), x2 = math.max(x1, x2), y1 = math.min(y1, y2), y2 = math.max(y1, y2) }
    end
    cityBounds[city] = b
  end
  return b or nil
end

local function MapKind(uiMap)
  if not (C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, uiMap)
  return ok and info and info.mapType or nil
end

-- Which capital a point is in, or false.
local function CityOf(p)
  if p.qrCity ~= nil then return p.qrCity end
  local m = p.uiMap or p.mapID
  local city = false
  if m and QR.cities[m] then
    city = m
  elseif not m or (MapKind(m) or 3) <= 2 then
    -- No zone map (flight paths, for example): check the city's area on the world map.
    for id in pairs(QR.cities) do
      local b = Bounds(id)
      if b and b.cont == p.cont and p.x >= b.x1 and p.x <= b.x2 and p.y >= b.y1 and p.y <= b.y2 then
        city = id
        break
      end
    end
  end
  p.qrCity = city
  return city
end
QR.CityOf = CityOf

local function ExitsOf(city)
  -- 3.2.2: the Valley of Trials area used to reach into Kolkar Crag, so exits learned there may be wrong.
  if QuestRouteDB and QuestRouteDB.cityExits and (QuestRouteDB.exitsVersion or 0) < 2 then
    QuestRouteDB.cityExits.valleyOfTrials = nil
    QuestRouteDB.exitsVersion = 2
  end
  local learned = QuestRouteDB and QuestRouteDB.cityExits and QuestRouteDB.cityExits[city]
  if learned and #learned > 0 then return learned end
  if seedExits[city] == nil then
    local list = {}
    local enc = QR.enclosures[city]
    if enc then
      for _, s in ipairs(enc.exits) do
        local cont, x, y = ToWorld(enc.m, s[1] / 100, s[2] / 100)
        if cont then list[#list + 1] = { cont = cont, x = x, y = y } end
      end
    else
      for _, s in ipairs(QR.cityExitSeeds[city] or {}) do
        local cont, x, y = ToWorld(s.uiMap, s.zx / 100, s.zy / 100)
        if cont then list[#list + 1] = { cont = cont, x = x, y = y } end
      end
    end
    seedExits[city] = list
  end
  return seedExits[city]
end

-- A capital or an enclosed area: somewhere you walk in and out of through exits only.
local function AreaOf(p) return CityOf(p) or EnclosureOf(p) end

local function ViaExits(a, b, ca, cb)
  -- Leave a's area (if any) through one exit, enter b's area (if any) through another.
  -- Returns the distance and the exits used, in order.
  local ea = ca and ExitsOf(ca) or nil
  local eb = cb and ExitsOf(cb) or nil
  local extra = 0
  if ca and #ea == 0 then ea, extra = nil, extra + QR.cityUnknownExitPenalty end
  if cb and #eb == 0 then eb, extra = nil, extra + QR.cityUnknownExitPenalty end
  local best, bx, by
  for _, x in ipairs(ea or { a }) do
    local d1 = (x == a) and 0 or Straight(a, x)
    for _, y in ipairs(eb or { b }) do
      local d = d1 + Straight(x, y) + ((y == b) and 0 or Straight(y, b))
      if not best or d < best then best, bx, by = d, x, y end
    end
  end
  local via = {}
  if bx and bx ~= a then via[#via + 1] = bx end
  if by and by ~= b and by ~= bx then via[#via + 1] = by end
  return (best or Straight(a, b)) + extra, via
end

-- Distance on foot within one zone (cities and enclosed valleys through their exits).
local function LocalDist(a, b)
  local ca, cb = AreaOf(a), AreaOf(b)
  if ca == cb then return Straight(a, b) end
  return (ViaExits(a, b, ca, cb))
end

-- The points to walk through on the way from a to b in one zone: the exits of any city or
-- enclosed valley you leave or enter (empty when it's a straight walk).
function QR.ViaPoints(a, b)
  if not (a and b and a.x and b.x and a.cont == b.cont) then return {} end
  local ca, cb = AreaOf(a), AreaOf(b)
  if ca == cb then return {} end
  local _, via = ViaExits(a, b, ca, cb)
  return via or {}
end

------------------------------------------------------------------------------------------
-- Zone connections: walking from one zone to another goes through the passes, bridges,
-- lifts and tunnels between them, never straight over mountains (Thousand Needles to
-- Dustwallow goes through the Barrens; Thunder Bluff to Desolace through the Barrens and
-- Stonetalon). The seeds are approximate; crossings you walk through are learned and
-- replace them (see QR.TrackCityExits).
------------------------------------------------------------------------------------------

-- Each seed: two zones, then where the crossing is, in percent on map m.
QR.zoneLinkSeeds = {
  -- Kalimdor
  { 1411, 1413, m = 1411, 34.5, 42.5 }, -- Durotar - Barrens (Southfury bridge)
  { 1412, 1413, m = 1413, 38.5, 59.5 }, -- Mulgore - Barrens (road to Camp Taurajo)
  { 1413, 1442, m = 1413, 34.0, 27.5 }, -- Barrens - Stonetalon
  { 1413, 1440, m = 1413, 48.0, 5.5 },  -- Barrens - Ashenvale (Mor'shan)
  { 1413, 1441, m = 1441, 32.0, 21.5 }, -- Barrens - Thousand Needles (the Great Lift)
  { 1413, 1445, m = 1445, 28.5, 47.0 }, -- Barrens - Dustwallow
  { 1442, 1443, m = 1443, 54.0, 6.5 },  -- Stonetalon - Desolace
  { 1442, 1440, m = 1440, 9.5, 66.0 },  -- Stonetalon - Ashenvale
  { 1443, 1444, m = 1443, 44.5, 96.5 }, -- Desolace - Feralas
  { 1444, 1441, m = 1441, 9.0, 37.0 },  -- Feralas - Thousand Needles
  { 1441, 1446, m = 1441, 76.0, 97.0 }, -- Thousand Needles - Tanaris
  { 1446, 1449, m = 1446, 27.0, 56.5 }, -- Tanaris - Un'Goro
  { 1449, 1451, m = 1449, 29.0, 23.0 }, -- Un'Goro - Silithus
  { 1440, 1439, m = 1440, 28.0, 13.0 }, -- Ashenvale - Darkshore
  { 1440, 1448, m = 1448, 53.0, 89.0 }, -- Ashenvale - Felwood
  { 1440, 1447, m = 1440, 94.5, 48.0 }, -- Ashenvale - Azshara
  { 1448, 1452, m = 1448, 65.0, 6.0 },  -- Felwood - Winterspring (Timbermaw Hold)
  { 1448, 1450, m = 1448, 65.0, 3.0 },  -- Felwood - Moonglade
  -- Eastern Kingdoms
  { 1420, 1421, m = 1421, 67.0, 12.0 }, -- Tirisfal - Silverpine
  { 1420, 1422, m = 1420, 84.0, 69.0 }, -- Tirisfal - Western Plaguelands (the Bulwark)
  { 1421, 1424, m = 1421, 66.0, 79.0 }, -- Silverpine - Hillsbrad
  { 1424, 1416, m = 1424, 55.0, 26.0 }, -- Hillsbrad - Alterac
  { 1424, 1417, m = 1417, 19.5, 60.0 }, -- Hillsbrad - Arathi (Thoradin's Wall)
  { 1424, 1425, m = 1425, 9.0, 46.0 },  -- Hillsbrad - Hinterlands
  { 1416, 1422, m = 1422, 44.0, 88.0 }, -- Alterac - Western Plaguelands
  { 1422, 1423, m = 1422, 69.5, 49.0 }, -- Western - Eastern Plaguelands
  { 1417, 1437, m = 1417, 44.0, 91.0 }, -- Arathi - Wetlands (Thandol Span)
  { 1437, 1432, m = 1437, 51.0, 74.0 }, -- Wetlands - Loch Modan (Dun Algaz)
  { 1426, 1432, m = 1432, 21.5, 68.0 }, -- Dun Morogh - Loch Modan
  { 1432, 1418, m = 1432, 46.0, 93.0 }, -- Loch Modan - Badlands
  { 1427, 1428, m = 1427, 34.0, 84.0 }, -- Searing Gorge - Burning Steppes (Blackrock Mountain)
  { 1428, 1433, m = 1428, 83.0, 68.0 }, -- Burning Steppes - Redridge
  { 1429, 1436, m = 1429, 20.5, 80.0 }, -- Elwynn - Westfall
  { 1429, 1433, m = 1433, 15.5, 71.0 }, -- Elwynn - Redridge
  { 1429, 1431, m = 1429, 32.0, 87.0 }, -- Elwynn - Duskwood
  { 1436, 1431, m = 1436, 68.5, 75.0 }, -- Westfall - Duskwood
  { 1431, 1434, m = 1434, 38.5, 4.0 },  -- Duskwood - Stranglethorn
  { 1431, 1430, m = 1430, 31.0, 36.0 }, -- Duskwood - Deadwind Pass
  { 1430, 1435, m = 1435, 3.0, 60.0 },  -- Deadwind Pass - Swamp of Sorrows
  { 1435, 1419, m = 1419, 52.0, 5.0 },  -- Swamp of Sorrows - Blasted Lands
}
-- A capital counts as the zone around it (you walk out of Orgrimmar into Durotar).
QR.cityZone = { [1454] = 1411, [1456] = 1412, [1458] = 1420, [1453] = 1429, [1455] = 1426, [1457] = 1438 }

local zoneOfMap = {}
local function ZoneOfMap(m)
  if not m then return nil end
  local z = zoneOfMap[m]
  if z ~= nil then return z or nil end
  z = false
  local id, guard = m, 0
  while id and guard < 6 do
    guard = guard + 1
    if QR.cityZone[id] then z = QR.cityZone[id] break end
    local t = MapKind(id)
    if t == nil then z = id break end   -- no map info (tests, early load): take it as is
    if t == 3 then z = id break end     -- a zone
    if t < 3 then break end             -- continent or bigger: unknown
    local ok, info = pcall(C_Map.GetMapInfo, id)
    id = ok and info and info.parentMapID or nil
  end
  zoneOfMap[m] = z
  return z or nil
end

-- For a point with only world coordinates (an old saved flight master, for example).
local continentMap = { [1] = 1414, [0] = 1415 }
local function ZoneAtWorld(p)
  local cm = continentMap[p.cont]
  if not (cm and C_Map and C_Map.GetMapPosFromWorldPos and C_Map.GetMapInfoAtPosition and CreateVector2D) then return nil end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, p.cont, CreateVector2D(p.x, p.y), cm)
  if not (ok and pos and pos.x) then return nil end
  local ok2, info = pcall(C_Map.GetMapInfoAtPosition, cm, pos.x, pos.y)
  return ok2 and info and info.mapID and ZoneOfMap(info.mapID) or nil
end

local function ZoneOf(p)
  if p.qrZone ~= nil then return p.qrZone or nil end
  local z = ZoneOfMap(p.uiMap or p.mapID) or (p.x and ZoneAtWorld(p))
  p.qrZone = z or false
  return z
end
QR.ZoneOf = ZoneOf

-- The crossing graph: nodes are crossings, shortest walking distance between every pair.
local graph
function QR.ClearZoneGraph() graph = nil end

local function BuildGraph()
  local nodes = {}
  local learned = QuestRouteDB and QuestRouteDB.zoneLinks or {}
  for key, list in pairs(learned) do
    local z1, z2 = key:match("^(%d+)-(%d+)$")
    z1, z2 = tonumber(z1), tonumber(z2)
    if z1 then
      for _, c in ipairs(list) do
        nodes[#nodes + 1] = { cont = c.cont, x = c.x, y = c.y, z1 = z1, z2 = z2, learned = true }
      end
    end
  end
  for _, sd in ipairs(QR.zoneLinkSeeds) do
    local cont, x, y = ToWorld(sd.m, sd[3] / 100, sd[4] / 100)
    if cont then
      local n = { cont = cont, x = x, y = y, z1 = sd[1], z2 = sd[2] }
      -- a crossing you've walked through near this one replaces the guess
      local replaced = false
      for _, o in ipairs(nodes) do
        if o.learned and o.cont == cont and ((o.z1 == n.z1 and o.z2 == n.z2) or (o.z1 == n.z2 and o.z2 == n.z1))
          and Straight(o, n) < 500 then replaced = true break end
      end
      if not replaced then nodes[#nodes + 1] = n end
    end
  end
  local N, D, byZone = #nodes, {}, {}
  for i = 1, N do
    local a = nodes[i]
    for _, z in ipairs({ a.z1, a.z2 }) do
      byZone[z] = byZone[z] or {}
      byZone[z][#byZone[z] + 1] = i
    end
    D[i] = {}
    for j = 1, N do
      local b = nodes[j]
      if i == j then D[i][j] = 0
      elseif a.cont == b.cont and (a.z1 == b.z1 or a.z1 == b.z2 or a.z2 == b.z1 or a.z2 == b.z2) then
        D[i][j] = Straight(a, b)
      else D[i][j] = math.huge end
    end
  end
  for k = 1, N do
    local Dk = D[k]
    for i = 1, N do
      local Di, dik = D[i], D[i][k]
      if dik < math.huge then
        for j = 1, N do
          local v = dik + Dk[j]
          if v < Di[j] then Di[j] = v end
        end
      end
    end
  end
  graph = { nodes = nodes, D = D, byZone = byZone }
  return graph
end

local function Dist(a, b)
  if not (a and b and a.x and b.x) then return nil end
  if a.cont ~= b.cont then return QR.config.continentPenalty end
  local za, zb = ZoneOf(a), ZoneOf(b)
  if not (za and zb) or za == zb then return LocalDist(a, b) end
  local g = graph or BuildGraph()
  local ia, ib = g.byZone[za], g.byZone[zb]
  if not (ia and ib) then return LocalDist(a, b) end -- a zone we have no connections for
  local best
  for _, i in ipairs(ia) do
    local ni = g.nodes[i]
    if ni.cont == a.cont then
      local d1 = LocalDist(a, ni)
      for _, j in ipairs(ib) do
        local dij = g.D[i][j]
        if dij < math.huge then
          local d = d1 + dij + LocalDist(g.nodes[j], b)
          if not best or d < best then best = d end
        end
      end
    end
  end
  return best or LocalDist(a, b)
end
QR.Dist = Dist

QR.StraightDist = function(a, b)
  if not (a and b and a.x and b.x) then return nil end
  if a.cont ~= b.cont then return QR.config.continentPenalty end
  return Straight(a, b)
end

-- Learning exits: sample your position every couple of seconds; when you cross a city's
-- edge on foot (or by elevator), the spot between the two samples is an exit.
local lastSample
function QR.TrackCityExits()
  if UnitOnTaxi and UnitOnTaxi("player") then lastSample = nil return end
  local p = QR.PlayerPosition and QR.PlayerPosition()
  if not (p and p.x and p.mapID) then return end
  local city = QR.cities[p.mapID] and p.mapID or false
  local zone = ZoneOfMap(p.mapID)
  local enc = EnclosureOf({ cont = p.cont, x = p.x, y = p.y })
  local prev = lastSample
  lastSample = { cont = p.cont, x = p.x, y = p.y, city = city, zone = zone, enc = enc }
  if not prev or prev.cont ~= p.cont then return end
  if Straight(prev, p) > 120 then return end -- a teleport, hearth or portal: not an exit
  if prev.zone and zone and prev.zone ~= zone and not (city or prev.city) then
    QR.LearnZoneLink(prev.zone, zone, { cont = p.cont, x = (prev.x + p.x) / 2, y = (prev.y + p.y) / 2 })
  end
  local spot = { cont = p.cont, x = (prev.x + p.x) / 2, y = (prev.y + p.y) / 2 }
  local which
  if prev.city ~= city then
    which = city or prev.city
  elseif prev.enc ~= enc then
    -- leaving or entering an enclosed valley: only near where its exit should be (its outline is
    -- rough, so crossing it elsewhere isn't an exit)
    which = enc or prev.enc
    local e = QR.enclosures[which]
    local seeds = e and e.exits or {}
    if #seeds > 0 then
      local nearSeed = false
      for _, sd in ipairs(seeds) do
        local c, x, y = ToWorld(e.m, sd[1] / 100, sd[2] / 100)
        if c == spot.cont and Straight({ cont = c, x = x, y = y }, spot) <= 600 then nearSeed = true end
      end
      if not nearSeed then return end
    end
  else
    return
  end
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.cityExits = QuestRouteDB.cityExits or {}
  local list = QuestRouteDB.cityExits[which] or {}
  QuestRouteDB.cityExits[which] = list
  for _, e in ipairs(list) do
    if e.cont == spot.cont and Straight(e, spot) < 150 then
      local n = math.min((e.n or 1), 9)
      e.x, e.y, e.n = (e.x * n + spot.x) / (n + 1), (e.y * n + spot.y) / (n + 1), n + 1
      return
    end
  end
  if #list < 6 then
    spot.n = 1
    list[#list + 1] = spot
    if QR.ClearRouteCache then QR.ClearRouteCache() end
  end
end
function QR.LearnZoneLink(z1, z2, spot)
  if z1 > z2 then z1, z2 = z2, z1 end
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.zoneLinks = QuestRouteDB.zoneLinks or {}
  local key = z1 .. "-" .. z2
  local list = QuestRouteDB.zoneLinks[key] or {}
  QuestRouteDB.zoneLinks[key] = list
  for _, e in ipairs(list) do
    if e.cont == spot.cont and Straight(e, spot) < 200 then
      local n = math.min(e.n or 1, 9)
      e.x, e.y, e.n = (e.x * n + spot.x) / (n + 1), (e.y * n + spot.y) / (n + 1), n + 1
      return
    end
  end
  if #list < 4 then
    spot.n = 1
    list[#list + 1] = spot
    graph = nil
    if QR.ClearRouteCache then QR.ClearRouteCache() end
  end
end

QR.UiMapForArea = function(a) return UiMapForArea(a) end
QR.dbGet = dbGet
QR.ToWorld = ToWorld

function QR.ClearCache()
  QR.locCache = {}
  if QR.ClearFinisherCache then QR.ClearFinisherCache() end
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  uiMapCache = {}
end
QR.locCache = {}

------------------------------------------------------------------------------------------
-- Difficulty
------------------------------------------------------------------------------------------

local function GreenRange(L)
  if GetQuestGreenRange then
    local ok, r = pcall(GetQuestGreenRange, "player")
    if ok and type(r) == "number" then return r end
  end
  if L <= 5 then return 5
  elseif L <= 39 then return floor(L / 10) + 5
  elseif L <= 59 then return floor(L / 5) + 1
  else return 9 end
end

function QR.Difficulty(qLevel, pLevel)
  local d = qLevel - pLevel
  if d >= 5 then return "red"
  elseif d >= 3 then return "orange"
  elseif d >= -2 then return "yellow"
  elseif -d <= GreenRange(pLevel) then return "green"
  else return "gray" end
end

-- A quest's worth by colour, when Questie has no XP for it. Harder isn't worth more: a hard quest
-- takes longer and may need a group, so orange and red count the same as yellow (Sam, 5 Dec: what
-- makes sense to do, not what's fastest).
QR.colorFactor = { red = 1.0, orange = 1.0, yellow = 1.0, green = 0.6, gray = 0.15 }
QR.colorHex = { red = "ff4040", orange = "ff8040", yellow = "ffff00", green = "40c040", gray = "9d9d9d" }
-- Words as well as colours, so difficulty never depends on telling colours apart.
QR.colorWord = { red = "very hard", orange = "hard", yellow = "", green = "easy", gray = "trivial" }

------------------------------------------------------------------------------------------
-- Quest log
------------------------------------------------------------------------------------------

local function LogEntry(i)
  if C_QuestLog and C_QuestLog.GetInfo then
    local info = C_QuestLog.GetInfo(i)
    if not info then return nil end
    local complete = info.questID and C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)
    return info.title, info.level, info.isHeader, info.questID, complete, info.suggestedGroup, info.isCollapsed
  elseif GetQuestLogTitle then
    local title, level, group, isHeader, isCollapsed, isComplete, _, questID = GetQuestLogTitle(i)
    return title, level, isHeader, questID, (isComplete == 1 or isComplete == true), group, isCollapsed
  end
  return nil
end

local function NumEntries()
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
    return C_QuestLog.GetNumQuestLogEntries() or 0
  end
  return GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
end

local function LogObjectives(questID, logIndex)
  local out = {}
  if questID and C_QuestLog and C_QuestLog.GetQuestObjectives then
    local ok, objs = pcall(C_QuestLog.GetQuestObjectives, questID)
    if ok and objs then
      for _, o in ipairs(objs) do
        out[#out + 1] = { text = o.text or "", finished = o.finished and true or false,
          have = o.numFulfilled, need = o.numRequired }
      end
    end
  end
  if #out == 0 and GetNumQuestLeaderBoards and logIndex then
    for j = 1, (GetNumQuestLeaderBoards(logIndex) or 0) do
      local text, _, done = GetQuestLogLeaderBoard(j, logIndex)
      out[#out + 1] = { text = text or "", finished = done and true or false }
    end
  end
  return out
end

local function QuestTag(id)
  if C_QuestLog and C_QuestLog.GetQuestTagInfo then
    local ok, info = pcall(C_QuestLog.GetQuestTagInfo, id)
    if ok and type(info) == "table" then return info.tagID, info.tagName end
  end
  if GetQuestTagInfo then
    local ok, tid, tname = pcall(GetQuestTagInfo, id)
    if ok then return tid, tname end
  end
  return nil, nil
end

-- Is a quest elite or for a group (by its tag), for quests not in your log too (pick-ups). Cached.
local eliteCache = {}
function QR.QuestIsElite(id)
  if not id then return false end
  local c = eliteCache[id]
  if c ~= nil then return c end
  local tid, tname = QuestTag(id)
  local tn = tname and tname:lower() or ""
  c = (tn:find("elite", 1, true) or tn:find("group", 1, true) or tid == 1) and true or false
  eliteCache[id] = c
  return c
end

-- Is the player looking at their quest log right now (the classic one, or the one in the map)?
local function LogOpen()
  for _, name in ipairs({ "QuestLogFrame", "QuestLogExFrame", "ClassicQuestLog", "WorldMapFrame" }) do
    local f = rawget(_G, name)
    if f and f.IsShown and f:IsShown() then return true end
  end
  return false
end

-- What doesn't change about a quest (its level, elite, dungeon), worked out once per quest.
local questFixed = {}
local lastQuests
function QR.ClearQuestFixed() questFixed = {} end

local function CopyQuests(list)
  local out = {}
  for i, q in ipairs(list) do
    local c = {}
    for k, v in pairs(q) do c[k] = v end
    out[i] = c
  end
  return out
end

function QR.ReadQuestLog()
  local n = NumEntries()
  -- Collapsed headers hide their quests. Expand them, but never while the log is open: that
  -- would undo the player's click and set off another round of quest log updates. Until it's
  -- closed, the last full read stands in.
  if ExpandQuestHeader then
    for i = 1, n do
      local title, _, isHeader, _, _, _, isCollapsed = LogEntry(i)
      if title and isHeader and isCollapsed then
        if LogOpen() and lastQuests then return CopyQuests(lastQuests) end
        pcall(ExpandQuestHeader, 0)
        n = NumEntries()
        break
      end
    end
  end

  local quests, header = {}, nil
  for i = 1, n do
    local title, level, isHeader, questID, complete, group = LogEntry(i)
    if title then
      if isHeader then
        header = title
      else
        local q = {
          id = questID, title = title, level = level, complete = complete and true or false,
          header = header, objectives = LogObjectives(questID, i),
        }
        local fx = questID and questFixed[questID]
        if not fx then
          fx = {}
          if questID then fx.dbLevel = dbGet("Quest", questID, "questLevel") end
          local tid, tname = QuestTag(questID)
          local tn = lower(tname)
          fx.elite = (group and group > 0) or tn:find("elite", 1, true) or tn:find("group", 1, true) or tid == 1
          fx.dungeon = tn:find("dungeon", 1, true) or tn:find("raid", 1, true) or tid == 81 or tid == 62
          local zos = questID and dbGet("Quest", questID, "zoneOrSort")
          if type(zos) == "number" and zos > 0 and IsDungeonArea(zos) then fx.dungeon = true end
          fx.elite = fx.elite and true or false
          fx.dungeon = fx.dungeon and true or false
          if questID then questFixed[questID] = fx end
        end
        if (not q.level or q.level <= 0) then q.level = fx.dbLevel end
        q.elite, q.dungeon = fx.elite, fx.dungeon
        quests[#quests + 1] = q
      end
    end
  end
  lastQuests = CopyQuests(quests)
  return quests
end

------------------------------------------------------------------------------------------
-- Locations (Questie database)
------------------------------------------------------------------------------------------

local function AddSpawnPoints(list, spawns, label)
  if type(spawns) ~= "table" then return end
  for areaId, coords in pairs(spawns) do
    if type(coords) == "table" then
      for _, c in pairs(coords) do
        if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and c[1] >= 0 and c[2] >= 0 then
          list[#list + 1] = { area = areaId, zx = c[1], zy = c[2], label = label }
        end
      end
    end
  end
end

QR.AddSpawnPoints = AddSpawnPoints

-- An NPC that walks a path (Questie's `waypoints`): a named NPC (three spawns or fewer) whose path is
-- known. Its path's points count as places to find it, so the route aims at the nearest point of the
-- path, and the quest is marked "Patrols" (4.0, #32). Questie draws the path on the map; Headway
-- doesn't. `ctx.patrol` gets the NPC's name.
local function AddNpcPoints(list, npc, label, ctx)
  -- where you found them yourself, when Questie had them 30+ yards off or nowhere (Learn.lua)
  local learned = QR.LearnedNpcSpot and QR.LearnedNpcSpot(npc)
  if learned then
    list[#list + 1] = { uiMap = learned.uiMap, zx = learned.zx, zy = learned.zy, label = label, learnedNpc = true }
    return
  end
  local spawns = dbGet("Npc", npc, "spawns")
  AddSpawnPoints(list, spawns, label)
  local wp = dbGet("Npc", npc, "waypoints")
  if type(wp) ~= "table" or next(wp) == nil then return end
  local n = 0
  if type(spawns) == "table" then
    for _, coords in pairs(spawns) do if type(coords) == "table" then for _ in pairs(coords) do n = n + 1 end end end
  end
  if n > 3 then return end
  local before = #list
  for areaId, paths in pairs(wp) do
    if type(paths) == "table" then
      for _, path in pairs(paths) do
        if type(path) == "table" and type(path[1]) == "number" then path = { path } end -- (one point, not a path)
        if type(path) == "table" then
          for _, c in pairs(path) do
            if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and c[1] >= 0 and c[2] >= 0 then
              list[#list + 1] = { area = areaId, zx = c[1], zy = c[2], label = label }
            end
          end
        end
      end
    end
  end
  if #list > before and ctx then ctx.patrol = ctx.patrol or label or dbGet("Npc", npc, "name") end
end
QR.AddNpcPoints = AddNpcPoints

local function NameOf(kind, id) return dbGet(kind, id, "name") end
local finCache -- (QR.FinisherSpots' cache, below)

local function ObjectiveSources(qid)
  local srcs = {}
  local obj = dbGet("Quest", qid, "objectives")
  if type(obj) == "table" then
    for _, o in pairs(obj[1] or {}) do
      if type(o) == "table" and o[1] then srcs[#srcs + 1] = { kind = "Npc", id = o[1], name = o[2] or NameOf("Npc", o[1]) } end
    end
    for _, o in pairs(obj[2] or {}) do
      if type(o) == "table" and o[1] then srcs[#srcs + 1] = { kind = "Object", id = o[1], name = o[2] or NameOf("Object", o[1]) } end
    end
    for _, o in pairs(obj[3] or {}) do
      if type(o) == "table" and o[1] then srcs[#srcs + 1] = { kind = "Item", id = o[1], name = NameOf("Item", o[1]) or o[2] } end
    end
    if type(obj[5]) == "table" then
      for _, o in pairs(obj[5]) do
        if type(o) == "table" then
          srcs[#srcs + 1] = { kind = "Credit", ids = o[1], root = o[2], name = o[3] or (o[2] and NameOf("Npc", o[2])) }
        end
      end
    end
  end
  local te = dbGet("Quest", qid, "triggerEnd")
  if type(te) == "table" then srcs[#srcs + 1] = { kind = "Event", spawns = te[2], name = te[1] } end
  return srcs
end

-- Does the quest have work out in the world (kill, collect, use, explore)? Questie lists it; a
-- quest that only sends you to talk to someone has none, though the game shows it with one
-- objective, already done (Sam, 5 Dec: Letter to Jin'Zil counted as "ready to turn in").
function QR.QuestHasWork(qid)
  if not qid then return false end
  if #ObjectiveSources(qid) > 0 then return true end
  local obj = dbGet("Quest", qid, "objectives")
  if type(obj) == "table" and (type(obj[4]) == "table" or type(obj[6]) == "table") then return true end
  return false
end

local function SourcePoints(src, list, ctx)
  local cap = QR.config.maxDropSources
  if src.kind == "Npc" then
    AddNpcPoints(list, src.id, src.name, ctx)
  elseif src.kind == "Object" then
    AddSpawnPoints(list, dbGet("Object", src.id, "spawns"), src.name)
  elseif src.kind == "Item" then
    local n = 0
    for _, npc in pairs(dbGet("Item", src.id, "npcDrops") or {}) do
      n = n + 1
      if n > cap then break end
      AddSpawnPoints(list, dbGet("Npc", npc, "spawns"), src.name)
    end
    n = 0
    for _, ob in pairs(dbGet("Item", src.id, "objectDrops") or {}) do
      n = n + 1
      if n > cap then break end
      AddSpawnPoints(list, dbGet("Object", ob, "spawns"), src.name)
    end
  elseif src.kind == "Credit" then
    if src.root then AddNpcPoints(list, src.root, src.name, ctx) end
    local n = 0
    for _, id in pairs(src.ids or {}) do
      n = n + 1
      if n > cap then break end
      AddSpawnPoints(list, dbGet("Npc", id, "spawns"), src.name)
    end
  elseif src.kind == "Event" then
    AddSpawnPoints(list, src.spawns, src.name)
  end
end

-- A database objective is finished if a finished quest-log objective mentions its name.
local function ObjectiveDone(src, logObjs)
  local name = lower(src.name)
  if name == "" then return false end
  for _, o in ipairs(logObjs) do
    if lower(o.text):find(name, 1, true) then return o.finished end
  end
  return false
end

local function FinisherPoints(qid, list, ctx)
  local fb = dbGet("Quest", qid, "finishedBy")
  if type(fb) ~= "table" then return nil end
  local first
  for _, npc in pairs(fb[1] or {}) do
    local nm = NameOf("Npc", npc)
    first = first or nm
    AddNpcPoints(list, npc, nm, ctx)
  end
  for _, ob in pairs(fb[2] or {}) do
    local nm = NameOf("Object", ob)
    first = first or nm
    AddSpawnPoints(list, dbGet("Object", ob, "spawns"), nm)
  end
  return first
end

local function Finalize(raw)
  local out = {}
  local count = #raw
  if count == 0 then return out end
  local step = count > QR.config.maxPoints and (count / QR.config.maxPoints) or 1
  local i = 1
  while i <= count do
    local r = raw[floor(i)]
    local ui = r.uiMap or UiMapForArea(r.area) -- (a learned spot comes by map, not area)
    local cont, wx, wy = ToWorld(ui, r.zx / 100, r.zy / 100)
    out[#out + 1] = { area = r.area, uiMap = ui, zx = r.zx, zy = r.zy, cont = cont, x = wx, y = wy, label = r.label }
    i = i + step
  end
  return out
end

QR.Finalize = Finalize

function QR.QuestPoints(q)
  if not q.id then return {}, nil end
  local sig = q.complete and "C" or "I"
  for _, o in ipairs(q.objectives) do sig = sig .. (o.finished and "1" or "0") end
  if QR.LearnedCount then sig = sig .. "L" .. QR.LearnedCount(q.id) end
  local c = QR.locCache[q.id]
  if c and c.sig == sig and c.ready then return c.points, c.npc, c.learnedOnly end

  local raw, npc = {}, nil
  local ctx = {}
  if q.complete then
    npc = FinisherPoints(q.id, raw, ctx)
  else
    for _, s in ipairs(ObjectiveSources(q.id)) do
      if not ObjectiveDone(s, q.objectives) then SourcePoints(s, raw, ctx) end
    end
  end
  local pts = Finalize(raw)
  -- No Questie data for it: use spots learned while playing, if any.
  local learnedOnly = false
  if #pts == 0 and QR.LearnedPoints then
    local lp = QR.LearnedPoints(q.id, q.complete)
    if lp then
      pts, learnedOnly = lp, true
      if q.complete and not npc then npc = "turn-in spot (learned)" end
    end
  end
  local ready = LQ() ~= nil and (#pts == 0 or pts[1].x ~= nil)
  QR.locCache[q.id] = { sig = sig, points = pts, npc = npc, ready = ready, learnedOnly = learnedOnly, patrol = ctx.patrol }
  return pts, npc, learnedOnly
end

-- The NPC this quest needs right now walks a path: its name, or nil.
function QR.QuestPatrol(q)
  if not (q and q.id) then return nil end
  if q.projected then
    local f = finCache and finCache[q.id]
    return f and f.patrol or nil
  end
  if q.pickup and QR.StarterPatrol then return QR.StarterPatrol(q.id) end
  local c = QR.locCache[q.id]
  return c and c.patrol or nil
end

-- Where an unfinished quest will be turned in (for planning the turn-in ahead).
finCache = {}
function QR.FinisherSpots(q)
  if not q.id then return nil end
  local c = finCache[q.id]
  if c and c.ready then return c.points, c.npc end
  local raw = {}
  local ctx = {}
  local npc = FinisherPoints(q.id, raw, ctx)
  local pts = Finalize(raw)
  if #pts == 0 and QR.LearnedPoints then
    local lp = QR.LearnedPoints(q.id, true)
    if lp then pts = lp; npc = npc or "turn-in spot (learned)" end
  end
  finCache[q.id] = { points = pts, npc = npc, ready = LQ() ~= nil and (#pts == 0 or pts[1].x ~= nil), patrol = ctx.patrol }
  return pts, npc
end
function QR.ClearFinisherCache() finCache = {} end

-- The spot for a quest: the spawn nearest to `from`, averaged with its close neighbours.
-- Without a position, the densest group of spawns is used instead.
-- The nearest place to `p` where the stop's unfinished quest work happens (its mobs, its objects).
-- nil when the stop has no such spread-out objectives. Returns the point, its distance and the quest.
function QR.NearestWorkPoint(s, p)
  if not (s and p and p.x) then return nil end
  local best, bd, bq
  for _, it in ipairs(s.items or {}) do
    if it.area and it.q and not it.q.complete then
      for _, a in ipairs(it.area) do
        if a.cont == p.cont then
          local dx, dy = a.x - p.x, a.y - p.y
          local d = dx * dx + dy * dy
          if not bd or d < bd then best, bd, bq = a, d, it.q end
        end
      end
    end
  end
  if best then return best, math.sqrt(bd), bq end
  return nil
end

function QR.PickSpot(pts, from)
  local world = {}
  for _, p in ipairs(pts) do if p.x then world[#world + 1] = p end end
  if #world == 0 then
    local p = pts[1]
    if p then return { area = p.area, uiMap = p.uiMap, zx = p.zx, zy = p.zy, label = p.label } end
    return nil
  end
  local R = QR.config.spotRadius
  local best = world[1]
  if from and from.x then
    local bd
    for _, p in ipairs(world) do
      local d = Dist(from, p)
      if d and (not bd or d < bd) then best, bd = p, d end
    end
  else
    local bn = -1
    for _, p in ipairs(world) do
      local n = 0
      for _, o in ipairs(world) do
        local d = Dist(p, o)
        if d and d <= R then n = n + 1 end
      end
      if n > bn then best, bn = p, n end
    end
  end
  local sx, sy, n, zx, zy, zn = 0, 0, 0, 0, 0, 0
  for _, p in ipairs(world) do
    local d = Dist(best, p)
    if d and d <= R then
      sx, sy, n = sx + p.x, sy + p.y, n + 1
      if p.uiMap == best.uiMap then zx, zy, zn = zx + p.zx, zy + p.zy, zn + 1 end
    end
  end
  return {
    cont = best.cont, x = sx / n, y = sy / n, uiMap = best.uiMap, area = best.area,
    zx = zx / zn, zy = zy / zn, label = best.label,
  }
end

------------------------------------------------------------------------------------------
-- Player state and gear
------------------------------------------------------------------------------------------

function QR.PlayerPosition()
  if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
  local mapID = C_Map.GetBestMapForUnit("player")
  if not mapID then return nil end
  local p = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
  if not p then return { mapID = mapID } end
  local cont, wx, wy = ToWorld(mapID, p.x, p.y)
  return { mapID = mapID, zx = p.x * 100, zy = p.y * 100, cont = cont, x = wx, y = wy }
end

function QR.Gather()
  local xp, xpMax = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
  local st = {
    level = UnitLevel and UnitLevel("player") or 1,
    xp = xp, xpMax = xpMax,
    rested = (GetXPExhaustion and GetXPExhaustion()) or 0,
    player = QR.PlayerPosition(),
    quests = QR.ReadQuestLog(),
    bind = GetBindLocation and GetBindLocation() or nil,
    hasDB = LQ() ~= nil,
    money = GetMoney and GetMoney() or 0,
    faction = UnitFactionGroup and UnitFactionGroup("player") or nil,
    zone = GetZoneText and GetZoneText() or "",
    subzone = GetSubZoneText and GetSubZoneText() or "",
    name = UnitName and UnitName("player") or "?",
    class = UnitClass and UnitClass("player") or "?",
    classFile = UnitClass and select(2, UnitClass("player")) or nil,
  }
  st.gear = QR.GearCheck and QR.GearCheck(st.level) or { slots = {}, weak = 0 }
  return st
end

------------------------------------------------------------------------------------------
-- Classification, value and route
------------------------------------------------------------------------------------------

function QR.Classify(q, pLevel, gear)
  q.color = (q.level and q.level > 0) and QR.Difficulty(q.level, pLevel) or "yellow"
  if q.complete then return "turnin" end
  if q.dungeon then return "dungeon" end
  if q.elite then return "group" end
  -- (Red quests are routed like any other: how hard is too hard is the player's call, not
  -- Headway's. Its label says so, and a right-click skips it. Sam, 5 Dec.)
  if q.color == "gray" then return "skip" end
  return "active"
end

local function Progress(q)
  local done, total = 0, 0
  for _, o in ipairs(q.objectives) do
    total = total + 1
    if o.finished then done = done + 1 end
  end
  return total > 0 and (done / total) or 0
end

-- Value of a quest on the route. Uses its real XP (relative to a typical quest at your level,
-- about 5% of a level) when Questie has it, otherwise its difficulty color.
function QR.Value(q, bucket, st)
  local base = QR.colorFactor[q.color] or 1
  local xp = st and QR.QuestXP and q.id and QR.QuestXP(q.id, st.level)
  q.xp = xp
  if xp and xp > 0 and st.xpMax and st.xpMax > 0 then
    base = xp / (st.xpMax * 0.05)
    -- A hard quest's extra XP comes from its higher level, not from being a better use of your
    -- time: count it like a quest at your own level (quest XP grows about in step with quest level).
    if (q.color == "orange" or q.color == "red") and q.level and st.level and q.level > st.level then
      base = base * st.level / q.level
    end
  end
  local v
  if bucket == "turnin" then
    v = 1.2 * base + 0.5
  elseif bucket == "pickup" then
    v = (QR.pickupRules and QR.pickupRules.valueFactor or 0.5) * base
  else
    v = base * (1 + Progress(q))
  end
  local shared = (QR.SharedWith and q.id) and QR.SharedWith(q.id) or {}
  if #shared > 0 then
    q.shared = shared
    v = v * 1.25
  end
  if q.reward then v = v + (QR.RewardValue and QR.RewardValue(q.reward) or 0.5) end
  if QR.ChainBonus and q.id and st then
    local ok, b = pcall(QR.ChainBonus, q, st)
    if ok and b then v = v + b end
  end
  return v
end

-- The style questing follows. On a Dungeon Run, that's the style you came from: it shapes the
-- questing route waiting behind the run.
function QR.QuestingStyle()
  local style = (QR.Opt and QR.Opt("routeStyle")) or "efficient"
  if style == "dungeon" then
    local run = QuestRouteCharDB and QuestRouteCharDB.dungeonRun
    style = (run and run.prev ~= "dungeon" and run.prev) or "efficient"
  elseif style == "explore" then
    local run = QuestRouteCharDB and QuestRouteCharDB.exploreRun
    style = (run and run.prev and run.prev ~= "explore" and run.prev ~= "dungeon" and run.prev) or "efficient"
  end
  return style
end

function QR.BuildRoute(st)
  local buckets = { later = {}, group = {}, dungeon = {}, skip = {}, nodata = {} }
  local items = {}
  -- held: left out by the Chill style, named at the end of the route (never in a card of its own)
  local held = {}
  local style = QR.QuestingStyle()
  for _, q in ipairs(st.quests) do
    QR.MaybeYield()
    local b = QR.Classify(q, st.level, st.gear)
    q.styleHeld = nil
    if b == "group" and ((QR.Opt and QR.Opt("groupQuests")) or (QR.FirstQuestId and QR.FirstQuestId() == q.id)) then
      b = "active" -- group quests on the route: you turned them on (What else > Group quests)
    end
    q.bucket = b
    if b == "turnin" or b == "active" then
      local pts, npc, learned = QR.QuestPoints(q)
      q.npc = npc
      q.learned = learned or nil
      -- (a turn-in is a person in one spot: the nearest of their spawns, never an average, so
      -- the pin lands on them; work keeps the densest spot near you)
      local spot
      if (b == "turnin" or q.complete) and QR.PickNearest then spot = QR.PickNearest(pts, st.player) or QR.PickSpot(pts, st.player)
      else spot = QR.PickSpot(pts, st.player) end
      if QR.RewardUpgrade then q.reward = QR.RewardUpgrade(q.id, st) end
      if spot and spot.x then
        -- For quest work (kill, collect), keep where its mobs and objects actually are, so the route
        -- can lead to the nearest of them instead of the stop's averaged middle.
        local area
        if b == "active" and not q.complete then
          area = {}
          for _, p in ipairs(pts) do if p.x and p.cont == spot.cont then area[#area + 1] = p end end
          if #area < 2 then area = nil end
        end
        items[#items + 1] = { q = q, spot = spot, value = QR.Value(q, b, st), area = area }
      else
        q.spot = spot
        tinsert(buckets.nodata, q)
      end
    elseif q.styleHeld then
      held[#held + 1] = q
    else
      tinsert(buckets[b], q)
    end
  end

  -- Legacy leveling: quests in undiscovered subzones are worth more.
  if QR.ApplyLegacyBonus then pcall(QR.ApplyLegacyBonus, items, st) end

  -- Class quests in your log: core ones first, optional ones held unless you added them.
  if QR.ApplyClassQuests then
    local ok, err = pcall(QR.ApplyClassQuests, items, st)
    if not ok and QR.LogError then QR.LogError("class quests", err) end
  end

  -- Quests to pick up near you or near where you're already going.
  if QR.PickupCandidates then
    local ok, cands = QR.YPcall(QR.PickupCandidates, st, items)
    if ok and cands then
      local cq = st.classQuests or { core = {}, optional = {} }
      st.classQuests = cq
      -- hub: the first givers of the zone you chose, with none of your quests there yet (Pickup.lua).
      -- They have their own share of the limit: nearer givers in the zone you're leaving outranked
      -- them all, and the route had nothing in the new zone (Sam, 5 Dec).
      local core, rest, hub = {}, {}, {}
      for i = #cands, 1, -1 do -- skipped and hidden quests aren't suggested (before the limit)
        if QR.IsSkippedQuest and QR.IsSkippedQuest(cands[i].q) then tremove(cands, i) end
      end
      for _, cnd in ipairs(cands) do
        cnd.q.bucket = "pickup"
        if QR.RewardUpgrade then cnd.q.reward = QR.RewardUpgrade(cnd.q.id, st) end
        cnd.value = QR.Value(cnd.q, "pickup", st)
        if QR.ApplyLegacyBonus then pcall(QR.ApplyLegacyBonus, { cnd }, st) end
        local tier, what
        if QR.ClassQuestTier then tier, what = QR.ClassQuestTier(cnd.q.id, cnd.q.title) end
        cnd.q.classTier, cnd.q.classWhat = tier, what
        if QR.FirstQuestId and QR.FirstQuestId() == cnd.q.id then
          core[#core + 1] = cnd -- the quest you're doing first always comes along
        elseif tier == "core" then
          cnd.value = cnd.value + QR.classQuestRules.coreBonus
          core[#core + 1] = cnd
          cq.core[#cq.core + 1] = { q = cnd.q, what = what }
        elseif tier == "optional" and not QR.ClassOptedIn(cnd.q.id) then
          cq.optional[#cq.optional + 1] = { q = cnd.q, what = what, id = cnd.q.id }
        else
          if tier == "optional" then cq.optional[#cq.optional + 1] = { q = cnd.q, what = what, id = cnd.q.id, added = true } end
          -- a pick-up whose work is where you're going anyway costs only the trip to its giver
          cnd.rank = cnd.value / ((cnd.before and 0 or (cnd.dist or 0)) + QR.config.baseDistance)
          if cnd.planHub then hub[#hub + 1] = cnd else rest[#rest + 1] = cnd end
        end
      end
      tsort(rest, function(a, b) return a.rank > b.rank end)
      tsort(hub, function(a, b) return a.rank > b.rank end)
      -- The limit keeps the route from sprawling across the zone to far-off givers. It applies in
      -- every style: picking a quest up is worth it even when Chill leaves its work off the route,
      -- so you don't come back for it later (Sam, 5 Dec).
      local limit = (QR.Opt and QR.Opt("maxPickups")) or 8
      -- Every other giver in a town you're visiting anyway comes along too: same stop, no extra
      -- walking (Sam, 5 Dec: show everything at the hub).
      local town = QR.pickupRules and QR.pickupRules.sameTown or 150
      local function Take(list, n0)
        local out = {}
        for i = 1, math.min(limit, #list) do out[#out + 1] = list[i] end
        local function Near(c)
          for _, o in ipairs(out) do
            if o.spot.cont == c.spot.cont and (QR.StraightDist(o.spot, c.spot) or 1e9) <= town then return true end
          end
          for k = 1, n0 do
            local it = items[k]
            if it.spot and it.spot.cont == c.spot.cont and it.q and it.q.bucket == "turnin"
              and (QR.StraightDist(it.spot, c.spot) or 1e9) <= town then return true end
          end
          return false
        end
        for i = limit + 1, #list do if list[i].spot and Near(list[i]) then out[#out + 1] = list[i] end end
        return out
      end
      local n0 = #items
      local near, hubPicked = Take(rest, n0), Take(hub, n0)
      -- Only as many as your quest log can take (counting the quests you've finished, which you'll
      -- hand in on the way): the least worthwhile wait, and the route card says how many. The zone
      -- you chose keeps its givers longest, so the plan there still has a route.
      local open = 0
      for _, q in ipairs(st.quests) do if not q.complete then open = open + 1 end end
      local room = math.max((QR.LogCapacity and QR.LogCapacity() or 20) - open - #core, 0)
      st.pickupsLeftOut = nil
      if #near + #hubPicked > room then
        st.pickupsLeftOut = #near + #hubPicked - room
        tsort(near, function(a, b) return a.rank > b.rank end)
        local keepHub = math.min(#hubPicked, room)
        for i = #hubPicked, keepHub + 1, -1 do hubPicked[i] = nil end
        for i = #near, room - keepHub + 1, -1 do near[i] = nil end
      end
      local picked = near
      for _, c in ipairs(hubPicked) do picked[#picked + 1] = c end
      -- core class quests always come along; they don't use up the pick-up limit
      for _, c in ipairs(core) do items[#items + 1] = c end
      for _, c in ipairs(picked) do items[#items + 1] = c end
      st.pickupCount = #core + #picked
    end
  end

  -- Plan each unfinished quest's turn-in too, so the route covers the whole trip. The ordering
  -- keeps every planned turn-in after the stop where you finish the quest.
  if not (QR.Opt and QR.Opt("planTurnins") == false) then
    local planned = {}
    for _, it in ipairs(items) do
      local q = it.q
      if q.bucket == "active" and q.id and it.spot and it.spot.x and not (QR.IsSkippedQuest and QR.IsSkippedQuest(q)) then
        local fpts, fnpc = QR.FinisherSpots(q)
        local fs = fpts and #fpts > 0 and ((QR.PickNearest and QR.PickNearest(fpts, it.spot)) or QR.PickSpot(fpts, it.spot)) or nil
        if fs and fs.x and fs.cont == it.spot.cont then
          q.turninPlanned = true
          planned[#planned + 1] = {
            q = { id = q.id, title = q.title, level = q.level, color = q.color, xp = q.xp, header = q.header,
              bucket = "turnin", projected = true, npc = fnpc, objectives = {}, parentQ = q },
            spot = fs, value = it.value * 0.5, parent = it,
          }
        end
      end
    end
    for _, p in ipairs(planned) do items[#items + 1] = p end
  end

  -- Stops you skipped this session stay off the plan.
  if QR.IsSkippedQuest then
    for i = #items, 1, -1 do
      if QR.IsSkippedQuest(items[i].q) then tremove(items, i) end
    end
  end

  -- The plan: the route is about the zone you're leveling in; other zones'
  -- quests get their own list. ZonePlan.lua.
  local otherItems = {}
  if QR.PlanSplit then
    local ok, mine, other = pcall(QR.PlanSplit, items, st)
    if ok and mine then items, otherItems = mine, other or {}
    elseif not ok and QR.LogError then QR.LogError("plan", mine) end
  end

  tsort(items, function(a, b) return a.value > b.value end)
  tsort(otherItems, function(a, b) return a.value > b.value end)

  -- Quests whose spots are close share a stop. Quest-giver visits (turn-ins, pick-ups) and quest
  -- work out in the field (kill, collect) only share one when they're right next to each other:
  -- otherwise a town's turn-ins get averaged in with field work, the stop lands in between, and
  -- turn-ins that belong at the end of the trip get pulled to the front.
  local R = QR.config.clusterRadius
  local mixR = QR.config.mixRadius or 80
  -- A turn-in that's only possible once you've done the quest ("later") never shares a stop with
  -- what you can do right now: you'd pick up and turn in now, then come back for those.
  local function Kind(it)
    local q = it.q or {}
    if q.projected then return "later" end
    return (q.bucket == "turnin" or q.bucket == "pickup") and "npc" or "field"
  end
  local function Radius(s, kind)
    local only = true
    for k in pairs(s.kinds) do if k ~= kind then only = false break end end
    if only then return R end
    if kind == "later" or s.kinds.later then return nil end
    return mixR
  end
  local function Cluster(list)
  local stops = {}
  for _, it in ipairs(list) do
    local placed = false
    local kind = Kind(it)
    for _, s in ipairs(stops) do
      local d = Dist(s, it.spot)
      local r = Radius(s, kind)
      if s.cont == it.spot.cont and d and r and d <= r then
        s.kinds[kind] = true
        tinsert(s.items, it)
        s.value = s.value + it.value
        s.x = (s.x * s.n + it.spot.x) / (s.n + 1)
        s.y = (s.y * s.n + it.spot.y) / (s.n + 1)
        s.n = s.n + 1
        placed = true
        break
      end
    end
    if not placed then
      stops[#stops + 1] = {
        cont = it.spot.cont, x = it.spot.x, y = it.spot.y, n = 1, items = { it }, value = it.value,
        uiMap = it.spot.uiMap, zx = it.spot.zx, zy = it.spot.zy, kinds = { [kind] = true },
      }
    end
  end
  return stops
  end
  local stops = Cluster(items)
  local otherZones = Cluster(otherItems)

  -- Trainer, repair and vendor stops are routed like any other stop.
  if QR.ServiceStops then
    local ok, extra = pcall(QR.ServiceStops, st, items)
    if ok and extra then
      for _, s in ipairs(extra) do
        if not (QR.IsSkippedKind and QR.IsSkippedKind(s.kind)) then stops[#stops + 1] = s end
      end
    end
  end

  -- Stops on another continent go to their own list instead of dragging the route across an ocean.
  local start = (st.player and st.player.x) and st.player or nil
  local homeCont = start and start.cont
  -- With a plan, the route is on the plan's continent, ordered from where you are when you're on
  -- it (or from where you left off when you're not).
  if st.plan and QR.PlanStart then
    local cont, from = QR.PlanStart(st)
    if cont then homeCont, start = cont, from end
  end
  if not homeCont then
    local count = {}
    for _, s in ipairs(stops) do count[s.cont] = (count[s.cont] or 0) + 1 end
    local best = -1
    for c, n in pairs(count) do if n > best then homeCont, best = c, n end end
  end
  local local_, elsewhere = {}, {}
  for _, s in ipairs(stops) do
    if s.cont == homeCont then local_[#local_ + 1] = s else elsewhere[#elsewhere + 1] = s end
  end

  -- Quest givers where you're standing (a hub's pick-ups, quests ready to hand in) come first:
  -- take the hub's quests before heading out.
  if start then
    for _, s in ipairs(local_) do
      local now = not s.kind and s.kinds and not s.kinds.later and not s.kinds.field
      local d = now and Dist(start, s)
      s.hereFirst = (d and d <= (QR.config.hubRadius or 200)) or nil
    end
  end
  local ordered = QR.CachedOrder(local_, start)

  -- "Now" and "once it's done" visits to the same quest givers were kept apart so the route could
  -- put work in between; when nothing ended up in between, they're one visit again.
  do
    local i = 1
    while i < #ordered do
      local a, b = ordered[i], ordered[i + 1]
      local d = not a.kind and not b.kind and a.kinds and b.kinds and not a.kinds.field and not b.kinds.field
        and (a.kinds.later or b.kinds.later) and a.cont == b.cont and Dist(a, b)
      if d and d <= 150 then
        for _, it in ipairs(b.items) do tinsert(a.items, it) end
        for k in pairs(b.kinds) do a.kinds[k] = true end
        a.value = (a.value or 0) + (b.value or 0)
        tremove(ordered, i + 1)
      else
        i = i + 1
      end
    end
  end

  -- The plan's route never runs past something worth doing in another zone (a city turn-in, a quest
  -- giver just over the border): those close to the route go on it, where they cost least. The rest
  -- wait under What else; pick-ups there are dropped (they were only suggestions).
  -- The quest you're doing first is on the route wherever it is: its stops in other zones come
  -- onto it now, so its hand-in there is kept (it's kept only after its work: Sam, 5 Dec, Call of
  -- Fire's hand-in in Durotar was dropped while questing in the Barrens).
  local firstId = QR.FirstQuestId and QR.FirstQuestId()
  if firstId then
    local function HasFirst(x)
      for _, it in ipairs(x.items or {}) do if it.q and it.q.id == firstId then return true end end
    end
    for _, x in ipairs(ordered) do if HasFirst(x) then x.isFirst = true end end
    for i = #otherZones, 1, -1 do
      if HasFirst(otherZones[i]) then
        local x = tremove(otherZones, i)
        x.isFirst = true
        ordered[#ordered + 1] = x
      end
    end
  end
  if #otherZones > 0 and QR.PlanPassBy then otherZones = QR.PlanPassBy(ordered, otherZones, start, homeCont, st.player) end

  -- Drop low-value stops that cost a long detour; list them separately.
  local outOfWay = {}
  local changed = true
  while changed and #ordered > 2 do
    changed = false
    local worstI, worstRatio
    for i, s in ipairs(ordered) do
      local prev = ordered[i - 1] or start
      local nxt = ordered[i + 1]
      local d1 = prev and Dist(prev, s) or 0
      local d2 = nxt and Dist(s, nxt) or 0
      local d3 = (prev and nxt) and Dist(prev, nxt) or 0
      local detour = d1 + d2 - d3
      if detour > QR.config.detourLimit and s.value < QR.config.detourMinValue and not s.isFirst then
        local ratio = detour / s.value
        if not worstRatio or ratio > worstRatio then worstI, worstRatio = i, ratio end
      end
    end
    if worstI then
      outOfWay[#outOfWay + 1] = tremove(ordered, worstI)
      changed = true
    end
  end

  -- A trainer stop you asked for (from the training line) comes early: in the first few stops,
  -- where it costs the least walking (after the quest givers where you're standing). Placed by
  -- distance like any errand, it was 6th of 8 for Sam's druid with Rake and Ferocious Bite waiting
  -- (4 Dec).
  do
    local soon
    for i, s in ipairs(ordered) do if s.soon then soon = tremove(ordered, i) break end end
    if not soon then for i, s in ipairs(outOfWay) do if s.soon then soon = tremove(outOfWay, i) break end end end
    if soon then
      local first = 1
      while ordered[first] and ordered[first].hereFirst do first = first + 1 end
      local bestI, bestCost
      for i = first, math.min(first + 2, #ordered + 1) do
        local prev, nxt = ordered[i - 1] or start, ordered[i]
        local d1 = prev and Dist(prev, soon) or 0
        local d2 = nxt and Dist(soon, nxt) or 0
        local d3 = (prev and nxt) and Dist(prev, nxt) or 0
        local cost = (d1 or 1e6) + (d2 or 1e6) - (d3 or 0)
        if not bestCost or cost < bestCost then bestI, bestCost = i, cost end
      end
      tinsert(ordered, bestI or first, soon)
    end
  end
  QR.PruneOrphanTurnins(ordered, outOfWay)
  if QR.PlanKeepWhole and #ordered > 0 then otherZones = QR.PlanKeepWhole(ordered, outOfWay, otherZones) end
  local firstInfo
  ordered, firstInfo = QR.ApplyFirst(ordered, { outOfWay, otherZones, elsewhere }, start)
  for _, s in ipairs(elsewhere) do
    for i = #(s.items or {}), 1, -1 do if s.items[i].q.projected then tremove(s.items, i) end end
  end
  for i = #elsewhere, 1, -1 do if not elsewhere[i].kind and #(elsewhere[i].items or {}) == 0 then tremove(elsewhere, i) end end

  local function finish(list, from)
    local cur = from
    for _, s in ipairs(list) do
      s.leg = (cur and cur.x) and Dist(cur, s) or nil
      tsort(s.items, function(a, b)
        local function rank(x) return x.q.projected and 3 or (x.q.bucket == "turnin" and 1 or 2) end
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then return ra < rb end
        return a.value > b.value
      end)
      cur = s
    end
  end
  finish(ordered, start)
  finish(outOfWay, nil)
  finish(elsewhere, nil)
  for i = #otherZones, 1, -1 do
    local s = otherZones[i]
    for j = #(s.items or {}), 1, -1 do if s.items[j].q.projected then tremove(s.items, j) end end
    if #s.items == 0 then tremove(otherZones, i) end
  end
  finish(otherZones, nil)
  for _, s in ipairs(outOfWay) do s.leg = nil end -- not on the route, so no leg distance
  for _, s in ipairs(elsewhere) do s.leg = nil end
  for _, s in ipairs(otherZones) do s.leg = nil end

  return { first = firstInfo, stops = ordered, outOfWay = outOfWay, elsewhere = elsewhere, otherZones = otherZones, buckets = buckets,
    held = held }
end

-- A planned turn-in only makes sense if the stop where you finish that quest is still on the route
-- (or in the same list). Removes the others; drops stops left empty. `others` are extra lists whose
-- stops may hold planned turn-ins too (they're checked against the route).
-- "Do this first" (Chains.lua): the chosen quest's stops lead the route, wherever they are (they're
-- pulled out of the other lists), in order: pick it up, do its work, hand it in. Quick stops you
-- pass on the way (pick-ups and hand-ins, no field work) join between them; the rest of the route
-- follows, ordered from where the quest ends. Returns the new order and what the tracker says.
QR.firstRules = { onTheWay = 150 }

function QR.ApplyFirst(ordered, others, start)
  local id = QR.FirstQuestId and QR.FirstQuestId()
  local state = QR.FirstState and QR.FirstState()
  if not id then return ordered, state and { title = state.title, step = state.step, ask = state.ask, id = state.id,
    level = state.level, elite = state.elite } or nil end
  local info = { title = state.title, step = state.step, id = id }
  local function phase(s)
    local p
    for _, it in ipairs(s.items or {}) do
      if it.q and it.q.id == id then
        local b = it.q.bucket
        local ph = (b == "pickup" and 1) or ((b == "turnin" or it.q.complete) and 3) or 2
        p = p and math.min(p, ph) or ph
      end
    end
    return p
  end
  local mine, rest = {}, {}
  for _, s in ipairs(ordered) do
    local ph = phase(s)
    if ph then s.firstPhase = ph; mine[#mine + 1] = s else rest[#rest + 1] = s end
  end
  for _, list in ipairs(others) do
    for i = #list, 1, -1 do
      local ph = phase(list[i])
      if ph then list[i].firstPhase = ph; mine[#mine + 1] = tremove(list, i) end
    end
  end
  if #mine == 0 then info.missing = true; return ordered, info end
  -- The first quest's stops keep its own items and what's done there now; other quests' planned
  -- hand-ins there ("once it's done") stay with the rest of the route, after their work.
  for _, x in ipairs(mine) do
    local keep, wait = {}, {}
    for _, it in ipairs(x.items or {}) do
      if it.q and it.q.projected and it.q.id ~= id then wait[#wait + 1] = it else keep[#keep + 1] = it end
    end
    if #wait > 0 then
      local copy = {}
      for k, v in pairs(x) do copy[k] = v end
      copy.items, copy.kinds, copy.firstPhase, copy.isFirst = wait, { later = true }, nil, nil
      for k, v in pairs(x.kinds or {}) do if k ~= "field" then copy.kinds[k] = v end end
      x.items = keep
      rest[#rest + 1] = copy
    end
  end
  -- by phase, and within one, the nearest next
  local path, cur = {}, start
  for ph = 1, 3 do
    local left = {}
    for _, s in ipairs(mine) do if s.firstPhase == ph then left[#left + 1] = s end end
    while #left > 0 do
      local bi, bd = 1, nil
      for i, s in ipairs(left) do
        local d = cur and cur.cont == s.cont and Dist(cur, s)
        if d and (not bd or d < bd) then bi, bd = i, d end
      end
      local s = tremove(left, bi)
      path[#path + 1] = s; cur = s
    end
  end
  -- quick stops on the way, each on the leg where it costs least
  local limit = QR.firstRules.onTheWay
  for i = #rest, 1, -1 do
    local s = rest[i]
    local quick = not s.kind and s.kinds and not s.kinds.field
    -- (a planned hand-in, "once it's done", waits for its work: only the stop's other quests come)
    local now = {}
    if quick then
      for _, it in ipairs(s.items or {}) do if not (it.q and it.q.projected) then now[#now + 1] = it end end
      if #now == 0 then quick = false end
    end
    if quick then
      local bestK, bestCost
      for k = 1, #path do
        local a, b = (k == 1) and start or path[k - 1], path[k]
        if a and a.cont == s.cont and b.cont == s.cont then
          local d1, d2, d3 = Dist(a, s), Dist(s, b), Dist(a, b)
          local cost = d1 and d2 and d3 and (d1 + d2 - d3)
          if cost and cost <= limit and (not bestCost or cost < bestCost) then bestK, bestCost = k, cost end
        end
      end
      if bestK then
        if #now == #(s.items or {}) then
          tinsert(path, bestK, tremove(rest, i))
        else
          local copy = {}
          for k, v in pairs(s) do copy[k] = v end
          copy.items, copy.kinds = now, {}
          for k, v in pairs(s.kinds or {}) do copy.kinds[k] = v end
          copy.kinds.later = nil
          local later = {}
          for _, it in ipairs(s.items) do if it.q and it.q.projected then later[#later + 1] = it end end
          s.items = later
          tinsert(path, bestK, copy)
        end
      end
    end
  end
  for _, s in ipairs(path) do s.firstPhase, s.isFirst = nil, nil end
  for _, s in ipairs(rest) do s.isFirst = nil end
  local tail = #rest > 1 and QR.CachedOrder(rest, path[#path]) or rest
  for _, s in ipairs(tail) do path[#path + 1] = s end
  return path, info
end


function QR.PruneOrphanTurnins(route, ...)
  local present = {}
  for _, s in ipairs(route) do for _, it in ipairs(s.items or {}) do present[it] = true end end
  local function prune(list, allowed)
    for si = #list, 1, -1 do
      local s = list[si]
      if s.items then
        for i = #s.items, 1, -1 do
          local it = s.items[i]
          if it.q.projected and not allowed[it.parent] then
            tremove(s.items, i)
            s.value = (s.value or 0) - (it.value or 0)
          end
        end
        if not s.kind and #s.items == 0 then tremove(list, si) end
      end
    end
  end
  prune(route, present)
  for _, other in ipairs({ ... }) do prune(other, present) end
end

-- Re-optimizing every refresh is wasted work when nothing changed, and can stutter with a full
-- quest log. Reuse the last order until the stops change or you move more than ~250 yards.
local cache = {}
function QR.CachedOrder(stops, start)
  local sigs = {}
  for _, s in ipairs(stops) do
    local ids = {}
    for _, it in ipairs(s.items or {}) do ids[#ids + 1] = tostring(it.q and it.q.id or "?") .. (it.q and it.q.bucket or "") end
    tsort(ids)
    s.sig = (s.kind or "") .. table.concat(ids, ",")
    sigs[#sigs + 1] = s.sig
  end
  tsort(sigs)
  local key = table.concat(sigs, "|")
  local moved = true
  if cache.start and start and start.x then
    local d = Dist(cache.start, start)
    moved = not d or d > 250
  elseif not cache.start and not (start and start.x) then
    moved = false
  end
  if cache.key == key and not moved and cache.order then
    local bySig = {}
    for _, s in ipairs(stops) do bySig[s.sig] = s end
    local order = {}
    for _, sig in ipairs(cache.order) do
      if bySig[sig] then order[#order + 1] = bySig[sig] end
    end
    if #order == #stops then return order end
  end
  local order = QR.OrderStops(stops, start)
  cache.key = key
  cache.start = (start and start.x) and { cont = start.cont, x = start.x, y = start.y } or nil
  cache.order = {}
  for _, s in ipairs(order) do cache.order[#cache.order + 1] = s.sig end
  return order
end
function QR.ClearRouteCache() cache = {} end

-- Inside a time-sliced refresh, hand the rest of the work to the next frame once this frame's
-- budget is used. Only called from code that isn't wrapped in pcall (a pause can't cross one).
-- Every slice of Headway work (refreshes and session previews) is noted here, so a profile can
-- say how long the worst single frame of Headway work was, and how many went over 20 ms.
QR.sliceStats = { worst = 0, over = 0, count = 0 }
function QR.NoteSlice(ms)
  local S = QR.sliceStats
  S.count = S.count + 1
  if ms > S.worst then S.worst = ms end
  if ms > 20 then S.over = S.over + 1 end
end

function QR.MaybeYield()
  if not QR.inSlice then return end
  if debugprofilestop() - (QR.sliceStart or 0) < (QR.frameBudgetMs or 6) then return end
  QR.inSlice = false
  coroutine.yield()
end

-- pcall that can pause. In WoW's Lua (5.1) a pause (coroutine.yield) inside pcall fails with
-- "attempt to yield across metamethod/C-call boundary", and the pcall quietly returns false: the
-- step is lost. YPcall runs fn in its own coroutine instead, passing each pause on to the plan's
-- coroutine, and returns like pcall: true and fn's results, or false and the error.
local unpack = unpack or table.unpack
function QR.YPcall(fn, ...)
  local co = coroutine.create(fn)
  local res = { coroutine.resume(co, ...) }
  while coroutine.status(co) ~= "dead" do
    coroutine.yield() -- fn paused (MaybeYield): pause the plan too, then carry on
    res = { coroutine.resume(co) }
  end
  return unpack(res, 1, table.maxn(res))
end

-- Shortest open path through the stops from `start`: nearest neighbour, then local search.
function QR.OrderStops(stops, start)
  local n = #stops
  if n == 0 then return {} end
  -- Each pair's walking estimate is worked out once and remembered: the local search below asks
  -- for the same pairs thousands of times, and the estimate is slow (zone crossings). A startup
  -- profile showed a single ordering taking over 2 seconds without this.
  local memo, misses = {}, 0
  local function d(a, b)
    if not (a and b) then return 0 end
    local row = memo[a]
    if not row then row = {}; memo[a] = row end
    local v = row[b]
    if v == nil then
      v = Dist(a, b) or 0
      row[b] = v
      misses = misses + 1
      if misses % 16 == 0 then QR.MaybeYield() end -- a check every few new estimates is plenty
    end
    return v
  end

  -- A stop with a planned turn-in must come after the stop where you finish that quest.
  local stopOf, after = {}, {}
  for _, s in ipairs(stops) do for _, it in ipairs(s.items or {}) do stopOf[it] = s end end
  local anyDeps = false
  for _, s in ipairs(stops) do
    for _, it in ipairs(s.items or {}) do
      local ps = it.parent and stopOf[it.parent]
      if ps and ps ~= s then
        after[s] = after[s] or {}
        after[s][ps] = true
        anyDeps = true
      end
      if s.hereFirst then
        for _, o in ipairs(stops) do
          if o ~= s and not o.hereFirst then
            after[o] = after[o] or {}
            after[o][s] = true
            anyDeps = true
          end
        end
      end
      -- a pick-up whose work is at another stop comes first, so you have it when you get there
      for _, w in ipairs(it.before or {}) do
        local ws = stopOf[w]
        if ws and ws ~= s then
          after[ws] = after[ws] or {}
          after[ws][s] = true
          anyDeps = true
        end
      end
    end
  end

  local remaining, order, placed = {}, {}, {}
  for i, s in ipairs(stops) do remaining[i] = s end
  local function ready(s)
    for p in pairs(after[s] or {}) do if not placed[p] then return false end end
    return true
  end
  local cur = start
  if not cur then
    -- No position: begin at the most valuable stop.
    local bi
    for i, s in ipairs(remaining) do
      if ready(s) and (not bi or s.value > remaining[bi].value) then bi = i end
    end
    cur = tremove(remaining, bi or 1)
    order[1] = cur
    placed[cur] = true
  end
  while #remaining > 0 do
    local bi, bd
    for pass = 1, 2 do -- second pass only if a loop in the constraints leaves nothing ready
      for i, s in ipairs(remaining) do
        if pass == 2 or ready(s) then
          local dist = d(cur, s)
          if not bd or dist < bd then bi, bd = i, dist end
        end
      end
      if bi then break end
    end
    cur = tremove(remaining, bi)
    order[#order + 1] = cur
    placed[cur] = true
  end

  local function violations(o)
    if not anyDeps then return 0 end
    local pos = {}
    for i, s in ipairs(o) do pos[s] = i end
    local v = 0
    for s, ps in pairs(after) do
      for p in pairs(ps) do if pos[p] and pos[s] and pos[p] > pos[s] then v = v + 1 end end
    end
    return v
  end

  -- Cost = total distance + average distance travelled before reaching each stop. The second
  -- term keeps nearby stops near the front instead of saving them for the end of a loop.
  local function cost(o)
    local total, arrivals, prev = 0, 0, start
    for _, s in ipairs(o) do
      total = total + d(prev, s)
      arrivals = arrivals + total
      prev = s
    end
    return total + QR.config.urgency * arrivals / #o + 1e7 * violations(o)
  end

  -- Local search: reverse segments (2-opt) and move single stops, keeping any improvement.
  local first = (start == nil) and 2 or 1
  local best = cost(order)
  -- One spare array for trying changes, swapped with `order` when a change is kept: making a new
  -- array for every try made tens of thousands of tables (and garbage collection hitches).
  local trial = {}
  local improved, passes = true, 0
  while improved and passes < 30 do
    improved, passes = false, passes + 1
    for i = first, n - 1 do
      QR.MaybeYield()
      for k = i + 1, n do
        for j = 1, n do trial[j] = order[j] end
        local lo, hi = i, k
        while lo < hi do
          trial[lo], trial[hi] = trial[hi], trial[lo]
          lo, hi = lo + 1, hi - 1
        end
        local c = cost(trial)
        if c + 1 < best then order, trial, best, improved = trial, order, c, true end
      end
    end
    for i = first, n do
      QR.MaybeYield()
      for k = first, n do
        if i ~= k then
          for j = 1, n do trial[j] = order[j] end
          local s = tremove(trial, i)
          tinsert(trial, k, s)
          local c = cost(trial)
          if c + 1 < best then order, trial, best, improved = trial, order, c, true end
        end
      end
    end
  end
  return order
end

return QR
