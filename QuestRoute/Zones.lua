-- Headway: when to change zones. Counts the quests worth doing in each zone (in your log, and
-- available to pick up per Questie), and says when your current zone is running dry and which zones
-- have the most waiting for you.

local _, ns = ...
local QR = ns.QR

QR.zoneRules = {
  nearlyDone = 3,   -- this many or fewer worthwhile quests left: time to think about moving on
  minNext = 3,      -- a zone needs at least this much to be suggested
  listed = 3,       -- how many zones to suggest
  greenWeight = 0.5,
  cacheSeconds = 10,
}

local function AvailableSet()
  local loader = rawget(_G, "QuestieLoader")
  if not (loader and loader.ImportModule) then return nil end
  local ok, mod = pcall(loader.ImportModule, loader, "AvailableQuests")
  return ok and mod and mod.__availableQuests or nil
end

local function ZoneOf(qid)
  local z = QR.dbGet("Quest", qid, "zoneOrSort")
  if type(z) ~= "number" or z <= 0 then return nil end
  if QR.DungeonForArea and QR.DungeonForArea(z) then return nil end
  return z
end

local function Enemy(z) return QR.IsEnemyZone and QR.IsEnemyZone(z) end

-- Where players actually level: each questing zone's level range (WoW Forever guides: Icy Veins'
-- "Every zone from 1 to 60", Nov 2026; checked 4 Dec 2026, see docs/DATA-REVIEW.md), and whose
-- it is. A starting zone ("start") is only for its own races, never a place to travel to; a
-- faction's own zones ("H"/"A") are never suggested to the other side. Keyed by the map's name.
QR.levelZonesAsOf = "2026-12-04"
QR.levelZones = {
  -- starting zones
  ["Durotar"] = { 1, 10, "H", start = true }, ["Mulgore"] = { 1, 10, "H", start = true },
  ["Tirisfal Glades"] = { 1, 10, "H", start = true }, ["Elwynn Forest"] = { 1, 10, "A", start = true },
  ["Dun Morogh"] = { 1, 10, "A", start = true }, ["Teldrassil"] = { 1, 10, "A", start = true },
  ["Zephras Isle"] = { 1, 12, start = true },
  -- secondary zones
  ["The Barrens"] = { 10, 25, "H" }, ["Silverpine Forest"] = { 10, 20, "H" },
  ["Darkshore"] = { 10, 20, "A" }, ["Loch Modan"] = { 10, 20, "A" }, ["Westfall"] = { 10, 20, "A" },
  ["Redridge Mountains"] = { 15, 25, "A" }, ["Duskwood"] = { 18, 30, "A" }, ["Wetlands"] = { 20, 30, "A" },
  -- contested
  ["Stonetalon Mountains"] = { 15, 25 }, ["Ashenvale"] = { 18, 30 }, ["Hillsbrad Foothills"] = { 20, 30 },
  ["Thousand Needles"] = { 25, 35 }, ["Arathi Highlands"] = { 30, 40 }, ["Alterac Mountains"] = { 30, 40 },
  ["Desolace"] = { 30, 40 }, ["Stranglethorn Vale"] = { 30, 45 }, ["Badlands"] = { 35, 45 },
  ["Swamp of Sorrows"] = { 35, 45 }, ["Dustwallow Marsh"] = { 35, 45 }, ["Riverglades"] = { 35, 45 },
  ["The Riverglades"] = { 35, 45 }, ["Shen'dralas"] = { 40, 45 }, ["Feralas"] = { 40, 50 }, ["Tanaris"] = { 40, 50 },
  ["The Hinterlands"] = { 40, 50 }, ["Searing Gorge"] = { 45, 50 }, ["Blasted Lands"] = { 45, 55 },
  ["Azshara"] = { 45, 55 }, ["Felwood"] = { 48, 55 }, ["Un'Goro Crater"] = { 48, 55 },
  ["Burning Steppes"] = { 50, 58 }, ["Western Plaguelands"] = { 51, 58 }, ["Eastern Plaguelands"] = { 53, 60 },
  ["Silithus"] = { 55, 60 }, ["Winterspring"] = { 55, 60 }, ["Deadwind Pass"] = { 50, 60 },
  ["Mount Hyjal"] = { 60, 60 },
}

local function ZoneInfo(name) return name and QR.levelZones[name] or nil end

-- Could you sensibly go quest there? Not someone else's starting zone, not the other faction's.
local function ZoneForMe(name, st, current)
  local z = ZoneInfo(name)
  if not z then return false end
  if z.start and name ~= current then return false end
  local mine = st.faction == "Alliance" and "A" or "H"
  if z[3] and z[3] ~= mine then return false end
  return true
end
QR.ZoneForMe = ZoneForMe

-- A zone's map ID from its name (once, from the game's map list).
local byName
function QR.ClearUiMapByName() byName = nil end -- (tests: their map list changes)
function QR.UiMapByName(name)
  if not byName then
    byName = {}
    if C_Map and C_Map.GetMapInfo then
      for id = 1, 2500 do
        local ok, info = pcall(C_Map.GetMapInfo, id)
        if ok and info and info.name and (info.mapType == nil or info.mapType == 3) then
          local key = info.name:lower()
          if not byName[key] then byName[key] = id end
        end
      end
    end
  end
  return name and byName[name:lower()] or nil
end

local contOf = {}
local function ContinentOf(e)
  if not e.uiMap then return nil end
  if contOf[e.uiMap] == nil then
    local cont = QR.ToWorld and QR.ToWorld(e.uiMap, 0.5, 0.5)
    contOf[e.uiMap] = cont or false
  end
  return contOf[e.uiMap] or nil
end

local cached, cachedAt, cachedKey
function QR.ZoneAdvice(st)
  local now = GetTime and GetTime() or 0
  local key = st.level .. ":" .. #st.quests .. ":" .. ((st.plan and st.plan.uiMap) or (st.player and st.player.mapID) or 0)
  if cached and cachedKey == key and now - cachedAt < QR.zoneRules.cacheSeconds then return cached end

  local rules = QR.zoneRules
  local zones = {}
  -- Counted by map, not by Questie's area: a zone's quests can be filed under the zone or under one
  -- of its subzones (Tirisfal Glades and Deathknell), which are the same map. Counted by area, one
  -- zone showed up twice, and Headway suggested moving on to the zone you were already in.
  local function bump(z, color, inLog)
    local ui = QR.UiMapForArea(z)
    local key = ui or ("area:" .. z)
    local e = zones[key]
    if not e then
      e = { area = z, uiMap = ui, name = ui and QR.MapName(ui) or nil, good = 0, green = 0, log = 0, avail = 0 }
      zones[key] = e
    end
    if color == "green" then e.green = e.green + 1 else e.good = e.good + 1 end
    if inLog then e.log = e.log + 1 else e.avail = e.avail + 1 end
  end

  local inLog = {}
  for _, q in ipairs(st.quests) do
    if q.id then
      inLog[q.id] = true
      local color = q.color or (q.level and QR.Difficulty(q.level, st.level)) or "yellow"
      local z = ZoneOf(q.id)
      if z and color ~= "gray" and color ~= "red" and not q.elite then bump(z, color, true) end
    end
  end
  local set = AvailableSet()
  for qid in pairs(set or {}) do
    if not inLog[qid] and not (QR.IsPvPQuest and QR.IsPvPQuest(qid)) and (not QR.QuestForMe or QR.QuestForMe(qid)) then
      local req = QR.dbGet("Quest", qid, "requiredLevel") or 0
      local ql = QR.dbGet("Quest", qid, "questLevel") or req
      if ql and ql > 0 and req <= st.level then
        local color = QR.Difficulty(ql, st.level)
        local z = ZoneOf(qid)
        if z and color ~= "gray" and color ~= "red" and not Enemy(z) then bump(z, color, false) end
      end
    end
  end

  -- Which zone are you in? With a plan (4.0), the zone you're leveling in, wherever you're standing.
  local current
  local here = (st.plan and st.plan.uiMap) or (st.player and st.player.mapID)
  for _, e in pairs(zones) do
    e.score = e.good + rules.greenWeight * e.green
    if here and e.uiMap == here then current = e end
  end
  if not current and here then
    current = { uiMap = here, name = QR.MapName(here), good = 0, green = 0, log = 0, avail = 0, score = 0 }
  end
  local inCity = current and QR.cities and QR.cities[current.uiMap]
  local curInfo = current and ZoneInfo(current.name)
  if current and curInfo then current.min, current.max = curInfo[1], curInfo[2] end
  local L = st.level
  local myCont = st.player and st.player.cont

  -- Zones for your level that you'd actually go to: right level range, yours to quest in, with
  -- quests waiting. Same continent first (no boat for nothing), then the most to do.
  local function Candidates(level)
    local list = {}
    for _, e in pairs(zones) do
      local zi = ZoneInfo(e.name)
      if zi and e ~= current and not (current and (e.uiMap == current.uiMap or e.name == current.name))
        and ZoneForMe(e.name, st, current and current.name)
        and zi[1] <= level + 1 and zi[2] >= level + 2 and e.score >= rules.minNext
        and not (QR.cities and QR.cities[e.uiMap]) and not Enemy(e.area) then
        e.min, e.max = zi[1], zi[2]
        e.sameCont = myCont ~= nil and ContinentOf(e) == myCont
        list[#list + 1] = e
      end
    end
    table.sort(list, function(a, b)
      if a.sameCont ~= b.sameCont then return a.sameCont and true or false end
      return a.score > b.score
    end)
    local out = {}
    for i = 1, math.min(rules.listed, #list) do out[i] = list[i] end
    return out
  end

  -- Time to move on: the zone is running dry, or you've outleveled it (or most of it is green).
  local outleveled = curInfo and L >= curInfo[2]
  local nearTop = curInfo and L >= curInfo[2] - 2
  local dry = current and current.good <= rules.nearlyDone
  local moveOn = current and not inCity and (dry or outleveled or (current.green > current.good)) and true or false
  local nextZones = (moveOn or nearTop or inCity or not curInfo) and Candidates(L) or {}
  -- Not time yet: what's coming up, and at what level (the next zone on from this one).
  local upcoming, upcomingAt
  if not moveOn and curInfo then
    local at = curInfo[2]
    local best
    for name, zi in pairs(QR.levelZones) do
      if name ~= current.name and ZoneForMe(name, st, current.name) and zi[1] <= at + 1 and zi[2] >= at + 2 then
        local ui = QR.UiMapByName and QR.UiMapByName(name)
        local e = { name = name, uiMap = ui, min = zi[1], max = zi[2] }
        e.sameCont = myCont ~= nil and ContinentOf(e) == myCont
        -- same continent first, then the one that fits that level best (you're near its start)
        if ui and (not best or (e.sameCont and not best.sameCont)
          or (e.sameCont == best.sameCont and math.abs(zi[1] - at) < math.abs(best.min - at))) then best = e end
      end
    end
    if best then upcoming, upcomingAt = best, at end
  end
  if not (moveOn or nearTop) and nextZones[1] then nextZones = {} end

  local advice
  if current and current.name and not inCity then
    local n, s = current.good, current.good == 1 and "" or "s"
    if outleveled and nextZones[1] then
      advice = string.format("You've outleveled %s. Finish what's on your route, then head to %s (%d-%d).",
        current.name, nextZones[1].name, nextZones[1].min, nextZones[1].max)
    elseif dry and nextZones[1] then
      advice = string.format("%s is nearly done for you (%d quest%s left at your level). Time to move on: %s (%d-%d) has %d.",
        current.name, n, s, nextZones[1].name, nextZones[1].min, nextZones[1].max, nextZones[1].good)
    elseif moveOn and nextZones[1] then
      advice = string.format("Most of what's left in %s is turning green. Finish what's on your route, then head to %s.",
        current.name, nextZones[1].name)
    elseif outleveled then
      advice = string.format("You've outleveled %s: finish what's on your route here.", current.name)
    elseif dry then
      advice = string.format("%d quest%s left at your level in %s.", n, s, current.name)
    else
      advice = string.format("Stay in %s: %d quest%s at your level here.", current.name, n, s)
    end
  end

  -- Every zone you could sensibly quest in at your level (the zone chooser lists them).
  local all = {}
  for _, e in pairs(zones) do
    local zi = ZoneInfo(e.name)
    if zi and e.uiMap and ZoneForMe(e.name, st, current and current.name) and zi[1] <= L + 2 and zi[2] >= L
      and not (QR.cities and QR.cities[e.uiMap]) and not Enemy(e.area) then
      e.min, e.max = zi[1], zi[2]
      all[#all + 1] = e
    end
  end

  cached = { current = current, next = nextZones, advice = advice, moveOn = (moveOn and nextZones[1]) and true or false, all = all,
    upcoming = upcoming, upcomingAt = upcomingAt, nearTop = nearTop and not moveOn }
  cachedAt, cachedKey = now, key
  return cached
end

function QR.ClearZoneCache() cached = nil end
