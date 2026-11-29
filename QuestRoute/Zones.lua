-- Quest Route: when to change zones. Counts the quests worth doing in each zone (in your log, and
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

local cached, cachedAt, cachedKey
function QR.ZoneAdvice(st)
  local now = GetTime and GetTime() or 0
  local key = st.level .. ":" .. #st.quests .. ":" .. ((st.player and st.player.mapID) or 0)
  if cached and cachedKey == key and now - cachedAt < QR.zoneRules.cacheSeconds then return cached end

  local rules = QR.zoneRules
  local zones = {}
  local function bump(z, color, inLog)
    local e = zones[z]
    if not e then
      local ui = QR.UiMapForArea(z)
      e = { area = z, uiMap = ui, name = ui and QR.MapName(ui) or nil, good = 0, green = 0, log = 0, avail = 0 }
      zones[z] = e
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

  -- Which zone are you in?
  local current
  local here = st.player and st.player.mapID
  for _, e in pairs(zones) do
    e.score = e.good + rules.greenWeight * e.green
    if here and e.uiMap == here then current = e end
  end
  if not current and here then
    current = { uiMap = here, name = QR.MapName(here), good = 0, green = 0, log = 0, avail = 0, score = 0 }
  end

  local list = {}
  for _, e in pairs(zones) do
    if e.name and e ~= current and e.score >= rules.minNext and not (QR.cities and QR.cities[e.uiMap]) and not Enemy(e.area) then
      list[#list + 1] = e
    end
  end
  table.sort(list, function(a, b) return a.score > b.score end)
  local nextZones = {}
  for i = 1, math.min(rules.listed, #list) do nextZones[i] = list[i] end

  local advice
  local inCity = current and QR.cities and QR.cities[current.uiMap]
  if current and current.name and not inCity then
    if current.good <= rules.nearlyDone and not nextZones[1] then
      advice = string.format("%d quest%s left at your level in %s.", current.good, current.good == 1 and "" or "s", current.name)
    elseif current.good <= rules.nearlyDone then
      advice = string.format("%s is nearly done for you (%d quest%s left at your level). Time to move on: %s has %d.",
        current.name, current.good, current.good == 1 and "" or "s", nextZones[1].name, nextZones[1].good)
    elseif current.green > current.good and nextZones[1] then
      advice = string.format("Most of what's left in %s is turning green. Finish what's on your route, then head to %s.",
        current.name, nextZones[1].name)
    else
      advice = string.format("Plenty left in %s: %d quests at your level.", current.name, current.good)
    end
  end

  cached = { current = current, next = nextZones, advice = advice,
    moveOn = (current and not inCity and current.good <= rules.nearlyDone and nextZones[1]) and true or false }
  cachedAt, cachedKey = now, key
  return cached
end

function QR.ClearZoneCache() cached = nil end
