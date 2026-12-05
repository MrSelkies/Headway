-- Headway: Legacy challenges. Reads your progress from the game (the Legacy challenges are
-- achievements), and turns the ones that are about going places into routes:
--   Explorer: every subzone of every zone, on one character (the Explore route style, and
--             "explore while questing" for the ones on the way)
--   Spelunker: the dungeons still needed (marked in the Dungeon Run chooser)
--   Class levels: the 25 / 45 / 60 that earn a point (marked on the route)
-- Read-only: it only reads achievement progress and where you are.

local _, ns = ...
local QR = ns.QR

QR.legacyRules = {
  onTheWay = 250,     -- yards: a subzone this much of a detour (or less) goes on a questing route
  onTheWayMax = 5,    -- at most this many on-the-way subzones on a questing route
  legacyOnTheWay = 400, legacyOnTheWayMax = 8, -- the same, in the Legacy leveling style
  questBonus = 1.0,   -- Legacy leveling: added to a quest whose work or giver is in a subzone you haven't discovered
  questReach = 200,   -- yards from an undiscovered subzone's centre that count as "in" it
  spelunkerBonus = 1.5, -- Legacy leveling: added to a dungeon's score when Spelunker still needs it
  tooHigh = 5,        -- a zone whose range starts this far above your level isn't suggested to explore
  cacheSeconds = 30,  -- re-read the challenges at least this often (and whenever they change)
}

local IDS = {
  exploreEK = 62353, exploreKalimdor = 62355, exploreAzeroth = 62053, explorer = 62382,
  spelunker = { 62031, 62032, 62033 }, valthalak = 62054,
}
local CLASS_TIERS = { { 25, "Novice" }, { 45, "Experienced" }, { 60, "Master" } }

local function Low(s) return s and s:lower() or "" end

------------------------------------------------------------------------------------------
-- Reading the challenges
------------------------------------------------------------------------------------------

local loadedUI
local function LoadUI()
  if loadedUI then return end
  loadedUI = true
  if LegacySystemFrame_LoadUI then pcall(LegacySystemFrame_LoadUI) end
end

local function Achievement(id)
  if not GetAchievementInfo then return nil end
  local ok, aid, name, _, done = pcall(GetAchievementInfo, id)
  if not ok or not aid then return nil end
  return { id = aid, name = name, done = done and true or false }
end

local function Criteria(id)
  local list = {}
  if not (GetAchievementNumCriteria and GetAchievementCriteriaInfo) then return list end
  local ok, n = pcall(GetAchievementNumCriteria, id)
  for i = 1, (ok and n) or 0 do
    local okC, name, ctype, done, qty, req, _, _, asset = pcall(GetAchievementCriteriaInfo, id, i)
    if okC and name and name ~= "" then
      list[#list + 1] = { name = name, low = Low(name), done = done and true or false, asset = asset, type = ctype, qty = qty, req = req }
    end
  end
  return list
end

-- Subzones you walked into this session count at once (the achievement can lag a moment).
local seenNow = {}

local data, dataAt, dirty = nil, 0, true
function QR.LegacyDirty() dirty = true end

-- { explore = { zones = { [zoneLow] = zone }, list, done, total, byCont = { {name, done, total} } },
--   spelunker = { tiers = { { name, done, left = { names } } } }, classTiers = { [level] = {name, done} },
--   available = true } or nil when the game has no Legacy data.
local function Build(pause)
  LoadUI()
  if not Achievement(IDS.exploreAzeroth) then return nil end

  local d = { available = true, explore = { zones = {}, list = {}, done = 0, total = 0, byCont = {} } }
  for _, cont in ipairs({ { IDS.exploreEK, "Eastern Kingdoms" }, { IDS.exploreKalimdor, "Kalimdor" } }) do
    local c = { name = cont[2], done = 0, total = 0 }
    for _, zc in ipairs(Criteria(cont[1])) do
      pause()
      local za = zc.asset and Achievement(zc.asset)
      local zone = { name = zc.name, low = zc.low, cont = cont[2], achId = zc.asset,
        done = zc.done or (za and za.done) or false, subs = {} }
      for _, sc in ipairs(zc.asset and Criteria(zc.asset) or {}) do
        local s = { name = sc.name, low = sc.low, area = sc.asset, done = zone.done or sc.done or seenNow[zone.low .. "/" .. sc.low] or false }
        zone.subs[#zone.subs + 1] = s
      end
      zone.left = 0
      for _, s in ipairs(zone.subs) do if not s.done then zone.left = zone.left + 1 end end
      if zone.left == 0 and #zone.subs > 0 then zone.done = true end
      d.explore.zones[zone.low] = zone
      d.explore.list[#d.explore.list + 1] = zone
      c.total = c.total + 1
      if zone.done then c.done = c.done + 1 end
    end
    d.explore.byCont[#d.explore.byCont + 1] = c
    d.explore.done, d.explore.total = d.explore.done + c.done, d.explore.total + c.total
  end
  local ex = Achievement(IDS.explorer)
  d.explore.pointDone = ex and ex.done or false

  d.spelunker = { tiers = {} }
  for _, id in ipairs(IDS.spelunker) do
    local a = Achievement(id)
    if a then
      local t = { name = a.name, done = a.done, left = {}, total = 0 }
      for _, c in ipairs(Criteria(id)) do
        t.total = t.total + 1
        if not c.done then t.left[#t.left + 1] = c.name end
      end
      d.spelunker.tiers[#d.spelunker.tiers + 1] = t
    end
  end

  d.classTiers = {}
  local className = UnitClass and UnitClass("player")
  -- Finding your class's tiers means looking through every achievement in the game, so their ids
  -- are found once and saved; after that only those achievements are read.
  local savedIds = className and QuestRouteDB and QuestRouteDB.legacyClassIds and QuestRouteDB.legacyClassIds[className]
  if savedIds then
    for level, id in pairs(savedIds) do
      local a = Achievement(id)
      if a then d.classTiers[level] = { id = id, name = a.name, done = a.done } end
    end
  elseif className and GetCategoryList and GetCategoryNumAchievements then
    local want = {}
    for _, t in ipairs(CLASS_TIERS) do want[t[2] .. " " .. className] = t[1] end
    local okL, cats = pcall(GetCategoryList)
    local found = {}
    for _, cat in ipairs(okL and cats or {}) do
      pause()
      local okN, n = pcall(GetCategoryNumAchievements, cat, true)
      for i = 1, (okN and n) or 0 do
        local ok, id, name, _, done = pcall(GetAchievementInfo, cat, i)
        if ok and name and want[name] then
          d.classTiers[want[name]] = { id = id, name = name, done = done and true or false }
          found[want[name]] = id
        end
      end
    end
    if next(found) and QuestRouteDB then
      QuestRouteDB.legacyClassIds = QuestRouteDB.legacyClassIds or {}
      QuestRouteDB.legacyClassIds[className] = found
    end
  end

  local v = Achievement(IDS.valthalak)
  d.valthalak = v

  return d
end

-- Reading Legacy progress means hundreds of achievement calls, so it happens in the background a
-- few milliseconds a frame, never in the middle of working out the plan: QR.LegacyData returns the
-- last finished reading at once (nil until the first one, which waits until a few seconds after
-- login, when the game has settled) and starts a fresh one when that's out of date. The plan is
-- redone when a fresh reading changes anything.
local built, job, runner, lastSig = false, nil, nil, nil
QR.legacyRules.loginDelay = QR.legacyRules.loginDelay or 8
QR.legacyRules.budgetMs = QR.legacyRules.budgetMs or 3

local function Sig(d)
  if not d then return "none" end
  local parts = { d.explore.done, d.explore.total }
  for _, t in ipairs(d.spelunker.tiers) do parts[#parts + 1] = #t.left end
  for level, t in pairs(d.classTiers) do parts[#parts + 1] = level .. (t.done and "y" or "n") end
  for _, z in ipairs(d.explore.list) do parts[#parts + 1] = z.left end
  return table.concat(parts, ",")
end

local function Finish(d)
  data, dataAt, dirty, built = d, GetTime and GetTime() or 0, false, true
  local sig = Sig(d)
  local changed = sig ~= lastSig
  lastSig = sig
  return changed
end

function QR.LegacyData()
  local now = GetTime and GetTime() or 0
  if built and not dirty and now - dataAt < QR.legacyRules.cacheSeconds then return data end
  if QR.legacySync or not (CreateFrame and debugprofilestop) then
    Finish(Build(function() end)) -- tests, and clients without the frame clock: read it at once
    return data
  end
  if not job and now - (QR.loginTime or 0) >= QR.legacyRules.loginDelay then
    local t0 = 0
    local function pause()
      if debugprofilestop() - t0 > QR.legacyRules.budgetMs then coroutine.yield() end
    end
    job = coroutine.create(function() return Build(pause) end)
    if not runner then
      runner = CreateFrame("Frame")
      runner:SetScript("OnUpdate", function(self)
        if not job then self:Hide() return end
        t0 = debugprofilestop()
        local ok, res = coroutine.resume(job)
        if coroutine.status(job) == "dead" then
          job = nil
          self:Hide()
          local changed = Finish(ok and res or data)
          if not ok and QR.LogError then QR.LogError("legacy", res) end
          if changed and QR.RequestRefresh then QR.RequestRefresh() end
        end
      end)
    end
    runner:Show()
  end
  return data
end

------------------------------------------------------------------------------------------
-- Where subzones are: learned in game first, then the bundled positions (LegacyData.lua)
------------------------------------------------------------------------------------------

local function Seen()
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.subzoneSeen = QuestRouteDB.subzoneSeen or {}
  return QuestRouteDB.subzoneSeen
end

-- One-time import of the spots Wayfaring learned in game. Wayfaring keeps them as WayfaringDB.locs[zone][sub]
-- = { x, y, n } with x and y as 0-1 fractions of the zone map and n the number of visits, all lower case.
-- Headway keeps the same shape but in 0-100, so the numbers are scaled. Only spots seen 3 or more times are
-- trusted (the same bar Wayfaring used), and a spot you already learned here is never overwritten. The flag is
-- set only when Wayfaring's data was actually there, so installing Wayfaring later still imports.
function QR.ImportWayfaringSpots()
  local db = QuestRouteDB
  if not db or db.wayfaringImported then return 0 end
  local wf = WayfaringDB
  if type(wf) ~= "table" or type(wf.locs) ~= "table" then return 0 end
  local seen, count = Seen(), 0
  for zoneLow, subs in pairs(wf.locs) do
    if type(zoneLow) == "string" and type(subs) == "table" then
      for subLow, l in pairs(subs) do
        if type(subLow) == "string" and type(l) == "table" and type(l.x) == "number" and type(l.y) == "number"
          and (l.n or 0) >= 3 and l.x > 0 and l.x <= 1 and l.y > 0 and l.y <= 1 then
          seen[zoneLow] = seen[zoneLow] or {}
          if not seen[zoneLow][subLow] then
            seen[zoneLow][subLow] = { x = l.x * 100, y = l.y * 100, n = 5 }
            count = count + 1
          end
        end
      end
    end
  end
  db.wayfaringImported = true
  if QR.LegacyDirty then QR.LegacyDirty() end
  return count
end

-- zx, zy (0-100 on the zone map) and whether it's exact. In order: where you walked in yourself;
-- OpenMap's spot from the game's own data (MapData.lua: the middle of the ground that reveals it);
-- Wayfaring's community positions (LegacyData.lua).
function QR.SubzonePos(zoneLow, subLow)
  local l = Seen()[zoneLow] and Seen()[zoneLow][subLow]
  if l then return l.x, l.y, true end
  local o = QR.exploreSpots and QR.exploreSpots[zoneLow] and QR.exploreSpots[zoneLow][subLow]
  if o then return o[1], o[2], true, o[3] end
  local p = QR.subzonePositions and QR.subzonePositions[zoneLow] and QR.subzonePositions[zoneLow][subLow]
  if p then return p[1], p[2], false end
  return nil
end

local function ZoneMap(zone)
  if zone.uiMap == nil then zone.uiMap = (QR.UiMapByName and QR.UiMapByName(zone.name)) or false end
  return zone.uiMap or nil
end

-- A subzone as a route stop, or nil if its position isn't known yet.
local function SubStop(zone, s)
  local ui = ZoneMap(zone)
  local zx, zy, learned = QR.SubzonePos(zone.low, s.low)
  if not (ui and zx and QR.ToWorld) then return nil end
  local cont, x, y = QR.ToWorld(ui, zx / 100, zy / 100)
  if not cont then return nil end
  return { kind = "explore", cont = cont, x = x, y = y, uiMap = ui, zx = zx, zy = zy, label = s.name, items = {}, value = 1,
    explore = { zone = zone.name, sub = s.name, learned = learned } }
end

-- Learning: walking into a subzone records where it is, and counts it as found right away.
local function Learn()
  local sub = GetSubZoneText and GetSubZoneText()
  local p = QR.PlayerPosition and QR.PlayerPosition()
  if not (sub and sub ~= "" and p and p.mapID) then return end
  local zoneLow = Low(QR.MapName and QR.MapName(p.mapID))
  local d = QR.LegacyData()
  local zone = d and d.explore.zones[zoneLow]
  if not zone then return end
  local subLow = Low(sub)
  for _, s in ipairs(zone.subs) do
    if s.low == subLow then
      if p.zx and p.zx > 0 then
        local z = Seen()[zoneLow] or {}
        Seen()[zoneLow] = z
        local l = z[subLow]
        -- the first spot you see a subzone's name is its edge; nudge toward where you walk in it
        if not l then z[subLow] = { x = p.zx, y = p.zy, n = 1 }
        elseif l.n < 5 then l.x = (l.x * l.n + p.zx) / (l.n + 1); l.y = (l.y * l.n + p.zy) / (l.n + 1); l.n = l.n + 1 end
      end
      if not s.done then
        s.done = true
        seenNow[zoneLow .. "/" .. subLow] = true
        dirty = true
        if QR.ClearRouteCache then QR.ClearRouteCache() end
        if QR.RequestRefresh then QR.RequestRefresh() end
      end
      return
    end
  end
end

local ev = CreateFrame and CreateFrame("Frame")
if ev then
  for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "ACHIEVEMENT_EARNED", "CRITERIA_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  ev:SetScript("OnEvent", function(_, e)
    if e == "ACHIEVEMENT_EARNED" or e == "CRITERIA_UPDATE" then dirty = true return end
    pcall(Learn)
  end)
end

------------------------------------------------------------------------------------------
-- Which zone to explore
------------------------------------------------------------------------------------------

local function Dist(a, b) return (a and b and a.cont == b.cont and QR.Dist(a, b)) or nil end

local function ZoneStops(zone)
  local stops, unknown = {}, 0
  for _, s in ipairs(zone.subs) do
    if not s.done then
      local stop = SubStop(zone, s)
      if stop then stops[#stops + 1] = stop else unknown = unknown + 1 end
    end
  end
  return stops, unknown
end

-- Zones with no questing range of their own (QR.levelZones covers the rest).
local EXTRA_RANGES = { ["deadwind pass"] = { 50, 60 }, ["mount hyjal"] = { 60, 60 }, ["moonglade"] = { 1, 60 } }

-- A zone's level range { min, max, faction } (or nil).
local function RangeOf(zone)
  local zi = QR.levelZones and QR.levelZones[zone.name]
  if not zi then
    for name, z in pairs(QR.levelZones or {}) do if Low(name) == zone.low then zi = z break end end
  end
  return zi or EXTRA_RANGES[zone.low]
end

-- Too dangerous for your level? (its level range starts well above you)
local function TooHigh(zone, level)
  local zi = RangeOf(zone)
  return zi and level and zi[1] > level + QR.legacyRules.tooHigh or false
end

-- Every zone with subzones left, for choosing where to explore. Order: how suitable it is (your
-- level range, then your faction's zones before contested ones before the enemy's), then how far
-- along you are (closest to done first), then how close it is.
function QR.ExploreZoneList(st)
  local d = QR.LegacyData()
  if not d then return {} end
  local level = st and st.level or 1
  local mine = (st and st.faction == "Alliance") and "A" or "H"
  local hereLow = st and st.player and st.player.mapID and Low(QR.MapName and QR.MapName(st.player.mapID))
  local out = {}
  for _, z in ipairs(d.explore.list) do
    if not z.done and z.left > 0 then
      local zi = RangeOf(z)
      local left = {}
      for _, s in ipairs(z.subs) do if not s.done then left[#left + 1] = s.name end end
      -- how far: to the nearest subzone you'd discover there (straight line), or another continent
      local p = st and st.player
      local dist, otherCont
      for _, stop in ipairs((ZoneStops(z))) do
        if p and p.cont and stop.cont ~= p.cont then otherCont = true
        else
          local dd = Dist(p, stop)
          if dd and (not dist or dd < dist) then dist = dd end
        end
      end
      if dist then otherCont = nil end
      local inRange = zi ~= nil and zi[1] <= level + 2 and zi[2] >= level
      local relation = (zi and zi[3] == mine) and 0 or ((zi and zi[3]) and 2 or 1) -- allied / contested / enemy
      -- allied in range, contested in range, allied out of range, contested out of range, then the
      -- enemy's zones (guards and other-faction players: worse than a few levels off)
      local tier = (relation == 2) and (inRange and 4 or 5) or ((inRange and 0 or 2) + relation)
      if zi and zi[1] > level + QR.legacyRules.tooHigh then tier = tier + 3 end
      out[#out + 1] = { zone = z, distance = dist, otherCont = otherCont, tier = tier, relation = relation,
        progress = (#z.subs - z.left) / math.max(1, #z.subs), name = z.name, cont = z.cont, left = z.left, total = #z.subs, names = left,
        min = zi and zi[1], max = zi and zi[2],
        inRange = zi ~= nil and zi[1] <= level + 2 and zi[2] >= level,
        tooHigh = zi ~= nil and zi[1] > level + QR.legacyRules.tooHigh,
        enemy = zi ~= nil and zi[3] ~= nil and zi[3] ~= mine,
        here = z.low == hereLow }
    end
  end
  local function far(z) return z.distance or (z.otherCont and 1e7) or 1e8 end
  table.sort(out, function(a, b)
    if a.tier ~= b.tier then return a.tier < b.tier end
    if math.abs(a.progress - b.progress) > 0.001 then return a.progress > b.progress end
    if far(a) ~= far(b) then return far(a) < far(b) end
    return a.name < b.name
  end)
  return out
end

-- The zone to explore next: yours if it has subzones left, otherwise the nearest one on your
-- continent that isn't far above your level. Returns zone, its stops, how many have no position.
function QR.ExploreTarget(st, wanted)
  local d = QR.LegacyData()
  if not d then return nil end
  local p = st and st.player
  if wanted then
    local z = d.explore.zones[Low(wanted)]
    if z and not z.done then
      local stops, unknown = ZoneStops(z)
      if #stops > 0 or unknown > 0 then return z, stops, unknown end
    end
  end
  local here = p and p.mapID and d.explore.zones[Low(QR.MapName and QR.MapName(p.mapID))]
  if here and not here.done then
    local stops, unknown = ZoneStops(here)
    if #stops > 0 then return here, stops, unknown end
  end
  local best, bestStops, bestUnknown, bestD
  for _, z in ipairs(d.explore.list) do
    if not z.done and z ~= here and not TooHigh(z, st and st.level) then
      local stops, unknown = ZoneStops(z)
      local nearest
      for _, s in ipairs(stops) do
        local dd = Dist(p, s)
        if dd and (not nearest or dd < nearest) then nearest = dd end
      end
      if nearest and (not bestD or nearest < bestD) then best, bestStops, bestUnknown, bestD = z, stops, unknown, nearest end
    end
  end
  return best, bestStops, bestUnknown
end

-- Shortest walk through the stops from where you are: nearest first, then untangled (2-opt).
local function Order(stops, from)
  local left, path, at = {}, {}, from
  for i, s in ipairs(stops) do left[i] = s end
  while #left > 0 do
    local bi, bd = 1, math.huge
    for i, s in ipairs(left) do
      local dd = (at and at.x and Dist(at, s)) or 0
      if dd < bd then bi, bd = i, dd end
    end
    at = table.remove(left, bi)
    path[#path + 1] = at
  end
  local function D(a, b) return (a and b and Dist(a, b)) or 0 end
  local improved, guard = true, 0
  while improved and guard < 20 do
    improved, guard = false, guard + 1
    for i = 1, #path - 1 do
      for j = i + 1, #path do
        local a = (i == 1) and from or path[i - 1]
        local b, c, e = path[i], path[j], path[j + 1]
        local before = (a and a.x and D(a, b) or 0) + (e and D(c, e) or 0)
        local after = (a and a.x and D(a, c) or 0) + (e and D(b, e) or 0)
        if after + 1 < before then
          local k, l = i, j
          while k < l do path[k], path[l] = path[l], path[k]; k, l = k + 1, l - 1 end
          improved = true
        end
      end
    end
  end
  return path
end

------------------------------------------------------------------------------------------
-- The Explore route style
------------------------------------------------------------------------------------------

local function RunDB()
  QuestRouteCharDB = QuestRouteCharDB or {}
  return QuestRouteCharDB
end
function QR.ExploreRun() return RunDB().exploreRun end
function QR.SetExploreRun(v) RunDB().exploreRun = v end

-- Replaces the stops with the way through the zone's undiscovered subzones. Your questing route
-- waits in r.questStops. Returns true when it applied.
function QR.ApplyExploreRoute(r, st)
  if (QR.Opt and QR.Opt("routeStyle")) ~= "explore" then return false end
  local run = RunDB().exploreRun or {}
  RunDB().exploreRun = run
  local zone, stops, unknown = QR.ExploreTarget(st, run.zone)
  if run.zone and (not zone or zone.low ~= Low(run.zone)) then run.zone = nil end -- that one's done
  local held = 0
  for _, s in ipairs(r.stops or {}) do if not s.kind then held = held + 1 end end
  r.questStops = r.stops
  r.stops = zone and Order(stops or {}, st and st.player) or {}
  -- what's after this zone
  local nextZone
  if zone then
    local saved = zone.done
    zone.done = true -- (just to look past it)
    local okN, nz = pcall(QR.ExploreTarget, { player = r.stops[#r.stops] or (st and st.player), level = st and st.level })
    zone.done = saved
    nextZone = okN and nz or nil
  end
  local d = QR.LegacyData()
  r.exploreRun = { zone = zone and zone.name, left = zone and zone.left or 0, total = zone and #zone.subs or 0,
    unknown = unknown or 0, next = nextZone and nextZone.name, prev = run.prev, held = held,
    zonesDone = d and d.explore.done or 0, zonesTotal = d and d.explore.total or 0 }
  return true
end

------------------------------------------------------------------------------------------
-- Exploring while questing: subzones that are nearly on the way join the route
------------------------------------------------------------------------------------------

function QR.LegacyLeveling() return false end -- (Legacy leveling was a route style until 5 Dec)

function QR.ExploreOnTheWayOn()
  if QR.LegacyLeveling() then return true end
  return QuestRouteCharDB and QuestRouteCharDB.exploreOnTheWay and true or false
end
function QR.SetExploreOnTheWay(on)
  RunDB().exploreOnTheWay = on and true or nil
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

-- Inserts on-the-way subzones into r.stops (cheapest place, small detours only). Returns the count.
function QR.ApplyExploreOnTheWay(r, st)
  if not QR.ExploreOnTheWayOn() then return 0 end
  local d = QR.LegacyData()
  local p = st and st.player
  if not (d and p and p.x) then return 0 end
  -- zones you're in or the route passes through
  local zones = {}
  local function addZone(ui)
    local z = ui and d.explore.zones[Low(QR.MapName and QR.MapName(ui))]
    if z and not z.done then zones[z.low] = z end
  end
  addZone(p.mapID)
  for i = 1, math.min(#(r.stops or {}), 6) do addZone(r.stops[i].uiMap) end
  local cands = {}
  for _, z in pairs(zones) do
    local stops = ZoneStops(z)
    for _, s in ipairs(stops) do s.onTheWay = true; cands[#cands + 1] = s end
  end
  local rules, added = QR.legacyRules, 0
  local maxN = QR.LegacyLeveling() and rules.legacyOnTheWayMax or rules.onTheWayMax
  local reach = QR.LegacyLeveling() and rules.legacyOnTheWay or rules.onTheWay
  local path = r.stops or {}
  -- Each pair's estimate is worked out once (the same pairs come up in every round), with a pause
  -- check per candidate: a startup profile showed this taking 90 ms in a single frame.
  local memo = {}
  local function Dist(a, b)
    local row = memo[a]
    if not row then row = {}; memo[a] = row end
    local v = row[b]
    if v == nil then v = (a and b and a.cont == b.cont and QR.Dist(a, b)) or false; row[b] = v end
    return v or nil
  end
  while added < maxN and #cands > 0 do
    local bestC, bestI, bestCost
    for ci, c in ipairs(cands) do
      QR.MaybeYield()
      for i = 1, #path + 1 do
        local a = (i == 1) and p or path[i - 1]
        local b = path[i]
        local ac = Dist(a, c)
        if ac then
          local cost
          if b then
            local cb, ab = Dist(c, b), Dist(a, b)
            cost = cb and ab and (ac + cb - ab) or nil
          else
            cost = ac -- after the last stop
          end
          if cost and (not bestCost or cost < bestCost) then bestC, bestI, bestCost = ci, i, cost end
        end
      end
    end
    if not bestCost or bestCost > reach then break end
    table.insert(path, bestI, table.remove(cands, bestC))
    added = added + 1
  end
  r.stops = path
  r.exploreOnTheWay = added
  return added
end

------------------------------------------------------------------------------------------
-- Legacy leveling: quests that take you into undiscovered subzones are worth more
------------------------------------------------------------------------------------------

-- Every undiscovered subzone with a known spot, on your continent (world positions).
local function MissingSpots(st)
  local d = QR.LegacyData()
  local cont = st and st.player and st.player.cont
  if not (d and cont) then return {} end
  local out = {}
  for _, z in ipairs(d.explore.list) do
    if not z.done then
      for _, s in ipairs(z.subs) do
        if not s.done then
          local stop = SubStop(z, s)
          if stop and stop.cont == cont then out[#out + 1] = stop end
        end
      end
    end
  end
  return out
end

-- The undiscovered subzone a quest takes you into (its giver or turn-in spot, or any of its
-- mobs and objects), or nil.
local function SubzoneFor(spots, spot, area)
  local R = QR.legacyRules.questReach
  local function near(p)
    if not (p and p.x) then return nil end
    for _, s in ipairs(spots) do
      if s.cont == p.cont and math.abs(s.x - p.x) <= R and math.abs(s.y - p.y) <= R and QR.Dist(s, p) <= R then return s end
    end
  end
  local hit = near(spot)
  if hit then return hit end
  for _, p in ipairs(area or {}) do
    hit = near(p)
    if hit then return hit end
  end
end

-- Adds the bonus to route items (and pick-up candidates) in the Legacy leveling style.
function QR.ApplyLegacyBonus(list, st)
  if not QR.LegacyLeveling() then return 0 end
  local spots = MissingSpots(st)
  if #spots == 0 then return 0 end
  local n = 0
  for _, it in ipairs(list or {}) do
    local s = it.q and SubzoneFor(spots, it.spot, it.area)
    if s then
      it.value = (it.value or 0) + QR.legacyRules.questBonus
      it.q.legacySub = s.label
      n = n + 1
    end
  end
  return n
end

------------------------------------------------------------------------------------------
-- Spelunker and class levels
------------------------------------------------------------------------------------------

local function Bare(name) return (Low(name):gsub("^the ", "")) end

-- The Spelunker challenge a dungeon still counts for ("Novice Spelunker"), or nil.
function QR.SpelunkerNeed(dungeonName)
  local d = QR.LegacyData()
  if not (d and dungeonName) then return nil end
  local want = Bare(dungeonName)
  for _, t in ipairs(d.spelunker.tiers) do
    if not t.done then
      for _, n in ipairs(t.left) do
        for part in (n .. " or "):gmatch("(.-) or ") do
          if Bare(part) == want then return t.name end
        end
      end
    end
  end
  return nil
end

-- The class challenge a level earns ("Novice Shaman"), or nil.
function QR.LegacyLevelPoint(level)
  local d = QR.LegacyData()
  local t = d and d.classTiers[level]
  return (t and not t.done) and t.name or nil
end
