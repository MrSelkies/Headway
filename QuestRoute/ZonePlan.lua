-- Headway: the plan. Which zone you're leveling in, so the route stays about that zone wherever
-- you're standing. A trip to town doesn't move it; Headway asks (one line on the route card) before
-- switching zones, and only for a clear reason. The route inside the plan is the usual one, ordered
-- live from where you are (Core.lua: QR.BuildRoute calls QR.PlanSplit).
--
-- Off until 4.0: /hw plan on (QuestRouteDB.planEnabled).

local _, ns = ...
local QR = ns.QR

QR.planRules = {
  minQuests = 3,          -- a zone needs this many of your quests to become the plan on its own
  mostlyElsewhere = 2,    -- another zone has this many times the plan's quests (and at least minQuests)
  activityTurnins = 2,    -- turn-ins in another zone within activityWindow: you're questing there now
  activityWindow = 1800,  -- seconds
  keepFor = 1800,         -- after "keep", the same suggestion waits this long
}

local function DB()
  QuestRouteCharDB = QuestRouteCharDB or {}
  return QuestRouteCharDB
end

function QR.PlanEnabled()
  return QuestRouteDB and QuestRouteDB.planEnabled == true or false
end

-- The zone a map belongs to: sub-zone and building maps climb to their zone.
local zoneOf = {}
function QR.ZoneMapOf(uiMap)
  if not uiMap then return nil end
  if zoneOf[uiMap] ~= nil then return zoneOf[uiMap] or nil end
  local id, guard = uiMap, 0
  if C_Map and C_Map.GetMapInfo then
    while guard < 6 do
      guard = guard + 1
      local ok, info = pcall(C_Map.GetMapInfo, id)
      if not (ok and info) then break end
      if (info.mapType or 3) <= 3 or not info.parentMapID or info.parentMapID == 0 then break end
      id = info.parentMapID
    end
  end
  zoneOf[uiMap] = id or false
  return id
end

local function IsCity(uiMap) return uiMap and QR.cities and QR.cities[uiMap] and true or false end

local function Now() return (time and time()) or (GetTime and GetTime()) or 0 end

-- Where a quest's work is: the zones of its steps on the map (not a planned turn-in: that comes
-- along with its quest, it doesn't pull the quest into another zone), then Questie's zone for it.
local function QuestZones(group)
  local zones = {}
  for _, it in ipairs(group) do
    local z = not (it.q and it.q.projected) and it.spot and QR.ZoneMapOf(it.spot.uiMap)
    if z then zones[z] = true end
  end
  local id = group[1] and group[1].q and (group[1].q.id or (group[1].q.parentQ and group[1].q.parentQ.id))
  local area = id and QR.dbGet and QR.dbGet("Quest", id, "zoneOrSort")
  local ui = type(area) == "number" and area > 0 and QR.UiMapForArea and QR.UiMapForArea(area)
  if ui then zones[QR.ZoneMapOf(ui)] = true end
  return zones
end

-- Group route items by quest (a planned turn-in belongs with its quest).
local function ByQuest(items)
  local groups, order = {}, {}
  for _, it in ipairs(items) do
    local q = it.q or {}
    local key = (q.parentQ and q.parentQ.id) or q.id or it
    if not groups[key] then groups[key] = {}; order[#order + 1] = key end
    local g = groups[key]
    g[#g + 1] = it
  end
  return groups, order
end

-- Counts of your quests by zone: in the log (count), and to pick up (pickups).
local function CountByZone(groups, order)
  local count, pickups = {}, {}
  for _, key in ipairs(order) do
    local g = groups[key]
    local q = g[1].q or {}
    local t = q.bucket == "pickup" and pickups or count
    for z in pairs(QuestZones(g)) do
      if not IsCity(z) then t[z] = (t[z] or 0) + 1 end
    end
  end
  return count, pickups
end

local function SetPlan(uiMap, chosen)
  local db = DB()
  db.plan = { uiMap = uiMap, name = QR.MapName and QR.MapName(uiMap) or tostring(uiMap), setAt = Now(),
    chosen = chosen or nil }
end

-- Pick a zone: where you are, if enough of your quests are there; otherwise where most of them are.
local function ChooseZone(count, st)
  local here = st.player and QR.ZoneMapOf(st.player.mapID)
  if here and not IsCity(here) and (count[here] or 0) >= QR.planRules.minQuests then return here end
  local best, bestN
  for z, n in pairs(count) do
    if not bestN or n > bestN or (n == bestN and z == here) then best, bestN = z, n end
  end
  return best
end

-- Recent turn-ins by zone (for "you've been questing in X").
local activity = {}
function QR.NotePlanActivity()
  local p = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local z = p and QR.ZoneMapOf(p)
  if z and not IsCity(z) then activity[#activity + 1] = { zone = z, at = Now() } end
end

local function RecentIn(zone)
  local n, cutoff = 0, Now() - QR.planRules.activityWindow
  for _, a in ipairs(activity) do if a.zone == zone and a.at >= cutoff then n = n + 1 end end
  return n
end

-- Split the route's items into the plan's and everyone else's. Returns planItems, otherItems
-- (other zones' quests; pick-ups outside the plan are dropped: they were only suggestions near
-- you). Sets st.plan for the route card. Does nothing (returns items) while the plan is off.
function QR.PlanSplit(items, st)
  if not QR.PlanEnabled() then return items, {} end
  local rules = QR.planRules
  local groups, order = ByQuest(items)
  local count, pickups = CountByZone(groups, order)
  local db = DB()
  local plan = db.plan
  -- No plan yet, or nothing left there for you (its quests done or abandoned, nothing to pick up):
  -- choose again, quietly. A zone you chose with only quests to pick up is still a plan.
  if not plan or not plan.uiMap or ((count[plan.uiMap] or 0) + (pickups[plan.uiMap] or 0)) == 0 then
    local z = ChooseZone(count, st)
    if z then SetPlan(z, false) end
    plan = db.plan
  end
  if not plan then return items, {} end
  local zone = plan.uiMap

  local mine, other = {}, {}
  for _, key in ipairs(order) do
    local g = groups[key]
    local q = g[1].q or {}
    local zones = QuestZones(g)
    -- A quest's own steps stay together even across the border (never cut a quest in half).
    if zones[zone] then
      for _, it in ipairs(g) do mine[#mine + 1] = it end
    elseif q.bucket ~= "pickup" then
      for _, it in ipairs(g) do other[#other + 1] = it end
    end
  end

  -- Where you are, relative to the plan.
  local hereZone = st.player and QR.ZoneMapOf(st.player.mapID)
  local away = hereZone ~= zone
  if not away and st.player and st.player.x then
    plan.lastPos = { cont = st.player.cont, x = st.player.x, y = st.player.y, uiMap = st.player.mapID }
  end

  -- Should Headway ask about switching? Only for a clear reason, and not right after "keep".
  local suggest
  local n = count[zone] or 0
  local bestZ, bestN
  for z, c in pairs(count) do
    if z ~= zone and (not bestN or c > bestN) then bestZ, bestN = z, c end
  end
  local kept = plan.kept and plan.kept.zone and plan.kept.at and Now() - plan.kept.at < rules.keepFor and plan.kept.zone
  if bestZ and bestZ ~= kept then
    local name = QR.MapName and QR.MapName(bestZ) or tostring(bestZ)
    if RecentIn(bestZ) >= rules.activityTurnins and bestN >= 1 then
      suggest = { uiMap = bestZ, name = name, text = "You've been questing in " .. name }
    elseif bestN >= rules.minQuests and bestN >= rules.mostlyElsewhere * math.max(n, 1) then
      suggest = { uiMap = bestZ, name = name, text = "Most of your quests are in " .. name .. " now" }
    end
  end

  st.plan = { uiMap = zone, name = plan.name, quests = n, away = away, chosen = plan.chosen,
    suggest = suggest, lastPos = plan.lastPos, hereZone = hereZone }
  return mine, other
end

-- The plan's continent (for the route), and where to order the route from when you're away.
function QR.PlanStart(st)
  local p = st.plan
  if not p then return nil, nil end
  local cont = QR.ToWorld and QR.ToWorld(p.uiMap, 0.5, 0.5)
  if st.player and st.player.x and st.player.cont == cont then return cont, st.player end
  return cont, p.lastPos and p.lastPos.cont == cont and p.lastPos or nil
end

-- The player's choices.
function QR.SetPlanZone(uiMap)
  if not uiMap then return end
  SetPlan(uiMap, true)
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

function QR.KeepPlan(zoneDeclined)
  local plan = DB().plan
  if plan then plan.kept = { zone = zoneDeclined, at = Now() } end
  if QR.Refresh then QR.Refresh() end
end

function QR.ResetPlan()
  DB().plan = nil
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:SetScript("OnEvent", function() pcall(QR.NotePlanActivity) end)
