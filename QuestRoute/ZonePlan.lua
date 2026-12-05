-- Headway: the plan. Which zone you're leveling in, so the route stays about that zone wherever
-- you're standing. A trip to town doesn't move it; Headway asks (one line on the route card) before
-- switching zones, and only for a clear reason. The route inside the plan is the usual one, ordered
-- live from where you are (Core.lua: QR.BuildRoute calls QR.PlanSplit).
--
-- The zone chooser (Session.lua) is where the player picks; this replaced the old Zones card.

local _, ns = ...
local QR = ns.QR

QR.planRules = {
  minQuests = 3,          -- a zone needs this many of your quests to become the plan on its own
  ahead = 3,              -- the zone chooser looks this many levels ahead: quests that open as you level
  betterBy = 1.5,         -- the chooser's best pick beats your zone by this much: the route card says "your best pick now" (less: "a little better now")
  activityTurnins = 2,    -- turn-ins in another zone within activityWindow: you're questing there now
  activityWindow = 1800,  -- seconds
  passBy = 300,           -- yards: another zone's stop this close to the route goes on it
  nearYou = 600,          -- yards: ...or this close to you, in the zone you're standing in (a whole city)
  keepFor = 1800,         -- after "keep", the same suggestion waits this long
  -- Runway (QR.ZoneRunway): how many levels a zone's quests carry you from where you are.
  horizon = 6,            -- levels ahead it looks; more runway than this counts the same
  questShare = 0.7,       -- share of leveling XP that comes from quests (the rest: kills on the way)
  moveMinutes = 10,       -- getting to another zone on your continent (another continent: x2.5)
  pathNudge = 0.25,       -- levels: the leveling guides' path tips a close call
  switchAt = 0.5,         -- levels: a zone must carry you this much further to be worth the move
  grindMax = 1,           -- levels: when a zone's next quests open a level up, kills get you there
  grindWorth = 0.5,       -- ...counted at half (grinding is slow)
}

local function DB()
  QuestRouteCharDB = QuestRouteCharDB or {}
  return QuestRouteCharDB
end

-- Always on since 4.0 (no switch; it was a test flag while it was being built).
function QR.PlanEnabled() return true end

-- The zone a map belongs to: sub-zone and building maps climb to their zone. Dungeons aren't
-- places to level (a dungeon quest is about its dungeon, not a zone), so they give nil.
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
      if info.mapType == 4 then id = nil break end -- a dungeon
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
  -- a dungeon's quests are filed under the dungeon: that's no zone to level in
  if type(area) == "number" and QR.DungeonForArea and QR.DungeonForArea(area) then area = nil end
  local ui = type(area) == "number" and area > 0 and QR.UiMapForArea and QR.UiMapForArea(area)
  local z = ui and QR.ZoneMapOf(ui)
  if z then zones[z] = true end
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
-- With an empty quest log (a new character), where the quests to pick up are, else the zone you're
-- standing in: the route always says which zone it's about, so the zone chooser is always one click
-- away (a fresh Human had no "Questing in" line at all; Sam, 4 Dec).
local function ChooseZone(count, st, pickups)
  local here = st.player and QR.ZoneMapOf(st.player.mapID)
  if here and not IsCity(here) and (count[here] or 0) >= QR.planRules.minQuests then return here end
  local function most(t)
    local best, bestN
    for z, n in pairs(t or {}) do
      if not bestN or n > bestN or (n == bestN and z == here) then best, bestN = z, n end
    end
    return best
  end
  local best = most(count)
  if best then return best end
  if here and not IsCity(here) and (pickups and pickups[here] or 0) > 0 then return here end
  best = most(pickups)
  if best then return best end
  if here and not IsCity(here) then return here end
  return nil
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
-- (other zones' quests and pick-ups: the ones near the route still go on it, see QR.BuildRoute).
-- Sets st.plan for the route card. Does nothing (returns items) while the plan is off.
function QR.PlanSplit(items, st)
  if not QR.PlanEnabled() then return items, {} end
  local rules = QR.planRules
  local groups, order = ByQuest(items)
  local count, pickups = CountByZone(groups, order)
  local db = DB()
  local plan = db.plan
  -- No plan yet, or nothing left there for you (its quests done or abandoned, nothing to pick up):
  -- choose again, quietly. A zone you chose with only quests to pick up is still a plan.
  -- A zone that still has quests for you (the chooser's count) stays the plan even before any of
  -- them is in your log or on the route.
  local left = 0
  if plan and plan.uiMap and ((count[plan.uiMap] or 0) + (pickups[plan.uiMap] or 0)) == 0 and QR.ZoneQuestsForYou then
    local ok, good, green, soon = pcall(QR.ZoneQuestsForYou, plan.uiMap, st)
    if ok then left = (good or 0) + (green or 0) + (soon or 0) end
  end
  if not plan or not plan.uiMap or ((count[plan.uiMap] or 0) + (pickups[plan.uiMap] or 0) + left) == 0 then
    local z = ChooseZone(count, st, pickups)
    -- (the same zone again, say an empty one you're standing in: leave it, don't reset it every refresh)
    if z and not (plan and plan.uiMap == z) then SetPlan(z, false) end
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
    else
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
    -- (Where your quests are is in the chooser's ranking, which the route card asks about; this
    -- is the other signal: where you've actually been questing.)
    if RecentIn(bestZ) >= rules.activityTurnins and bestN >= 1 then
      suggest = { uiMap = bestZ, name = name, text = "You've been questing in " .. name }
    end
  end

  st.plan = { uiMap = zone, name = plan.name, quests = n, away = away, chosen = plan.chosen,
    suggest = suggest, lastPos = plan.lastPos, hereZone = hereZone, counts = count, pickups = pickups }
  return mine, other
end

-- Another zone's stops that are close to the route go on it, where they cost least (inserted into
-- route); returns the rest, minus pick-ups (those were only suggestions). Close: no more than passBy
-- yards out of the way, or right where you are (the zone you're standing in: near you, or anywhere
-- in the city you're in). Headway never sends you off past a turn-in you're standing next to.
function QR.PlanPassBy(route, others, start, cont, here)
  local Dist = QR.Dist
  local passBy = QR.planRules.passBy
  local hereZone = here and here.mapID and QR.ZoneMapOf(here.mapID)
  local keep, list, later = {}, {}, {}
  for _, s in ipairs(others) do
    -- A planned turn-in ("once it's done") belongs after its quest's work: such stops are placed
    -- only after the work they follow is on the route (below), never on their own.
    local projected = {}
    for i = #(s.items or {}), 1, -1 do
      if s.items[i].q.projected then table.insert(projected, 1, table.remove(s.items, i)) end
    end
    if #projected > 0 then later[#later + 1] = { s = s, items = projected } end
    if s.kind or #(s.items or {}) > 0 then list[#list + 1] = s end
  end
  -- cities the route already goes into (a trainer, a repair): everything there comes along
  local citiesOnRoute = {}
  for _, r in ipairs(route) do
    local z = QR.ZoneMapOf(r.uiMap)
    if z and IsCity(z) then citiesOnRoute[z] = true end
  end
  for _, s in ipairs(list) do
    local bestI, bestC
    local nearYou = false
    local sz = QR.ZoneMapOf(s.uiMap)
    -- Another zone's quest work (kills, items) stays out of the plan: you chose where to level, and
    -- being near it doesn't change that (Sam, 3 Dec: Avenge My Village, 5 levels below him, came
    -- along because he stood beside it). Turn-ins come along; so does anything in a city the route
    -- goes into or you're in (errands). The work waits under Other zones.
    local inCity = sz and (citiesOnRoute[sz] or (sz == hereZone and IsCity(sz)))
    if not inCity and not s.kind then
      local work = {}
      for k = #(s.items or {}), 1, -1 do
        local it = s.items[k]
        if it.q.bucket == "active" and not it.q.projected then table.insert(work, 1, table.remove(s.items, k)) end
      end
      if #work > 0 then
        keep[#keep + 1] = { cont = s.cont, x = s.x, y = s.y, uiMap = s.uiMap, zx = s.zx, zy = s.zy,
          items = work, value = 0, kinds = {} }
      end
    end
    if hereZone and here.x and s.cont == here.cont and sz == hereZone then
      local d = Dist(here, s)
      nearYou = IsCity(hereZone) or (d and d <= QR.planRules.nearYou) or false
    end
    if sz and citiesOnRoute[sz] then nearYou = true end
    if s.cont == cont then
      for i = 0, #route do
        local a = (i == 0) and start or route[i]
        local b = route[i + 1]
        local c
        if a and b then
          local d1, d2, d3 = Dist(a, s), Dist(s, b), Dist(a, b)
          if d1 and d2 then c = d1 + d2 - (d3 or 0) end
        elseif a then c = Dist(a, s)
        elseif b then c = Dist(s, b) end
        if c and (not bestC or c < bestC) then bestI, bestC = i, c end
      end
    end
    -- near you: always on the route, where it costs least (like any other stop on the way)
    if not s.kind and #(s.items or {}) == 0 then
      -- (only its work was here: it went to Other zones above)
    elseif (nearYou and bestI) or (bestC and bestC <= passBy) then
      s.passBy = true
      table.insert(route, bestI + 1, s)
    else
      local real = false
      for _, it in ipairs(s.items or {}) do if it.q.bucket ~= "pickup" then real = true break end end
      if real then
        for i = #s.items, 1, -1 do if s.items[i].q.bucket == "pickup" then table.remove(s.items, i) end end
        keep[#keep + 1] = s
      end
    end
  end
  -- Planned turn-ins whose work went on the route follow it: the cheapest place after that work.
  local at = {}
  for i, r in ipairs(route) do for _, it in ipairs(r.items or {}) do at[it] = i end end
  -- (Each turn-in on its own: one quest giver often takes several, and only some of their quests'
  -- work may be on the route. All or nothing left Sam's Avenge My Village without its turn-in.)
  for _, l in ipairs(later) do
    local after = 0
    local items = {}
    for _, it in ipairs(l.items) do
      local i = it.parent and at[it.parent]
      if i then
        items[#items + 1] = it
        if i > after then after = i end
      end
    end
    if #items > 0 then
      local s = { cont = l.s.cont, x = l.s.x, y = l.s.y, uiMap = l.s.uiMap, zx = l.s.zx, zy = l.s.zy,
        items = items, value = 0, kinds = { later = true }, passBy = true }
      local bestI, bestC
      for i = after, #route do
        local a, b = route[i], route[i + 1]
        local c
        if a and b then
          local d1, d2, d3 = Dist(a, s), Dist(s, b), Dist(a, b)
          if d1 and d2 then c = d1 + d2 - (d3 or 0) end
        elseif a then c = Dist(a, s) end
        if c and (not bestC or c < bestC) then bestI, bestC = i, c end
      end
      if bestI then
        table.insert(route, bestI + 1, s)
        for k, r in ipairs(route) do for _, it in ipairs(r.items or {}) do at[it] = k end end
      end
    end
  end
  return keep
end

-- A quest from another zone is on the route only if the route finishes it: its work and its turn-in
-- both. Work picked up on the way whose turn-in isn't on the route (left out, or dropped as out of the
-- way) waits under Other zones, with its turn-in. (Sam, 3 Dec: the route sent him to kill Grimtotems
-- and Serena Bloodfeather, never turned either in, then hearthed to Ashenvale.)
function QR.PlanKeepWhole(route, outOfWay, others)
  local finished = {}
  for _, s in ipairs(route) do
    for _, it in ipairs(s.items or {}) do if it.q.projected and it.parent then finished[it.parent] = true end end
  end
  local moved = {}
  for i = #route, 1, -1 do
    local s = route[i]
    if s.passBy and not s.kind then
      local left = {}
      for k = #(s.items or {}), 1, -1 do
        local it = s.items[k]
        -- (only quests whose turn-in could be planned: with no known turn-in, there's nothing to wait for)
        if it.q.bucket == "active" and not it.q.projected and it.q.turninPlanned and not finished[it] then
          moved[it] = true
          table.insert(left, 1, table.remove(s.items, k))
        end
      end
      if #left > 0 then
        others[#others + 1] = { cont = s.cont, x = s.x, y = s.y, uiMap = s.uiMap, zx = s.zx, zy = s.zy,
          items = left, value = 0, kinds = {} }
      end
      local real = false
      for _, it in ipairs(s.items or {}) do if it.q.bucket ~= "pickup" then real = true break end end
      if not real then table.remove(route, i) end
    end
  end
  -- their turn-ins go with them, not under Out of the way
  for i = #outOfWay, 1, -1 do
    local s = outOfWay[i]
    for k = #(s.items or {}), 1, -1 do
      local it = s.items[k]
      if it.q.projected and it.parent and moved[it.parent] then table.remove(s.items, k) end
    end
    if not s.kind and #(s.items or {}) == 0 then table.remove(outOfWay, i) end
  end
  return others
end

-- The plan's continent (for the route), and where to order the route from when you're away.
function QR.PlanStart(st)
  local p = st.plan
  if not p then return nil, nil end
  local cont = QR.ToWorld and QR.ToWorld(p.uiMap, 0.5, 0.5)
  if st.player and st.player.x and st.player.cont == cont then return cont, st.player end
  return cont, p.lastPos and p.lastPos.cont == cont and p.lastPos or nil
end

------------------------------------------------------------------------------------------
-- What a zone still holds for you: every quest Questie knows there, not just the ones you can pick
-- up this minute (a hub's chains open as you go). Built once, a little at a time, and saved.
------------------------------------------------------------------------------------------

local zoneQuests, zqBuilding -- [questieArea] = { { id, questLevel, requiredLevel, pre }, ... }
local areasOf -- [zone map] = { questieArea, ... } (see AreasOf)
local zqCache = {}
local runwayCache = {} -- (QR.ZoneRunway)
function QR.SetZoneQuestIndex(map) zoneQuests, areasOf, zqCache, runwayCache = map, nil, {}, {} end -- (for the tests)
function QR.BuildZoneQuestIndex(onDone)
  if zoneQuests or zqBuilding then return end
  local lib = rawget(_G, "LibQuestieDB")
  if not (lib and lib.Quest and lib.Quest.GetAllIds) then return end
  local saved = QR.SavedIndex and QR.SavedIndex("zoneQuests2")
  if saved then zoneQuests = saved; if onDone then onDone() end return end
  local ok, ids = pcall(lib.Quest.GetAllIds)
  if not ok or type(ids) ~= "table" then return end
  zqBuilding = true
  local list = {}
  for _, id in pairs(ids) do list[#list + 1] = id end
  local idx, map = 1, {}
  local function step()
    local clock = debugprofilestop or function() return 0 end
    local t0 = clock()
    local stop = idx - 1
    while stop < #list and clock() - t0 < (QR.indexBudgetMs or 2) do
      stop = stop + 1
      local id = list[stop]
      local area = QR.dbGetRaw("Quest", id, "zoneOrSort")
      local flags = QR.dbGetRaw("Quest", id, "specialFlags")
      local repeatable = type(flags) == "number" and flags % 2 == 1
      if type(area) == "number" and area > 0 and not repeatable then
        local ql = QR.dbGetRaw("Quest", id, "questLevel")
        local rl = QR.dbGetRaw("Quest", id, "requiredLevel")
        -- quests not for everyone: a profession, a reputation or a spell first
        local function set(v) return v ~= nil and v ~= 0 and not (type(v) == "table" and next(v) == nil) end
        local special = set(QR.dbGetRaw("Quest", id, "requiredSkill")) or set(QR.dbGetRaw("Quest", id, "requiredMinRep"))
          or set(QR.dbGetRaw("Quest", id, "requiredSpell"))
        local ex = QR.dbGetRaw("Quest", id, "exclusiveTo")
        if type(ex) ~= "table" or next(ex) == nil then ex = nil end
        local ps, pg = QR.dbGetRaw("Quest", id, "preQuestSingle"), QR.dbGetRaw("Quest", id, "preQuestGroup")
        local pre
        if (type(ps) == "table" and next(ps)) or (type(pg) == "table" and next(pg)) then
          pre = { s = type(ps) == "table" and next(ps) and ps or nil, g = type(pg) == "table" and next(pg) and pg or nil }
        end
        if type(ql) == "number" and ql > 0 and not special then
          map[area] = map[area] or {}
          table.insert(map[area], { id, ql, type(rl) == "number" and rl or 0, pre, ex })
        end
      end
    end
    idx = stop + 1
    if idx <= #list then
      C_Timer.After(0, step)
    else
      zoneQuests, zqBuilding, areasOf = map, false, nil
      if QR.SaveIndex then QR.SaveIndex("zoneQuests2", map) end
      if onDone then onDone() end
    end
  end
  step()
end

-- The Questie areas that make up a zone map (a zone and its subzones), once.
local function AreasOf(uiMap)
  if not areasOf then
    areasOf = {}
    for area in pairs(zoneQuests or {}) do
      if not (QR.DungeonForArea and QR.DungeonForArea(area)) then
        local ui = QR.UiMapForArea and QR.UiMapForArea(area)
        local z = ui and QR.ZoneMapOf(ui)
        if z then areasOf[z] = areasOf[z] or {}; table.insert(areasOf[z], area) end
      end
    end
  end
  return areasOf[uiMap] or {}
end

local function DoneSet()
  local q = rawget(_G, "Questie") and Questie.db and Questie.db.char and Questie.db.char.complete
  return type(q) == "table" and q or {}
end

-- Quests a zone still holds for you: not done, for your race, class and faction, a sensible level
-- (not gray, not red, required level reached or nearly), and either open now or opened by
-- quests in the same zone (or ones you've done or have). Returns good (yellow and up) and green.
-- An estimate: Questie's data isn't perfect, and seasonal or hidden quests can slip in.
function QR.ZoneQuestsForYou(uiMap, st)
  if not zoneQuests then return nil end
  local L = st.level or 1
  local done = DoneSet()
  local nDone = 0
  for _ in pairs(done) do nDone = nDone + 1 end
  local inLog = {}
  for _, q in ipairs(st.quests or {}) do if q.id then inLog[q.id] = true end end
  local key = uiMap .. ":" .. L .. ":" .. nDone .. ":" .. #(st.quests or {})
  local c0 = zqCache[key]
  if c0 then return c0.good, c0.green, c0.soon, c0.worth end
  -- Now: open to you and not gray or red. Soon: opens within the next few levels (QR.planRules.ahead),
  -- as you level in the zone (a zone for your level keeps growing; one you're outgrowing doesn't).
  local H = (QR.planRules and QR.planRules.ahead) or 3
  local cand = {}
  for _, area in ipairs(AreasOf(uiMap)) do
    for _, e in ipairs(zoneQuests[area] or {}) do
      local id, ql, rl = e[1], e[2], e[3]
      if not done[id] and rl <= L + H and (not QR.QuestForMe or QR.QuestForMe(id)) then
        local color = QR.Difficulty(ql, L)
        if color ~= "gray" then
          if rl <= L + 1 and color ~= "red" then
            cand[id] = { color = color, ql = ql, pre = e[4], ex = e[5] }
          elseif ql <= L + H + 2 then -- (yellow by the time you get there)
            cand[id] = { color = "soon", ql = ql, pre = e[4], ex = e[5] }
          end
        end
      end
    end
  end
  -- Keep a quest only if what it needs is done, in your log, or itself counted here (a chain in
  -- the zone); repeat until nothing changes.
  local function ok(p) p = math.abs(p); return done[p] or inLog[p] or cand[p] ~= nil end
  local changed = true
  while changed do
    changed = false
    for id, c in pairs(cand) do
      local pre, keep = c.pre, true
      if pre and pre.g then for _, p in pairs(pre.g) do if not ok(p) then keep = false break end end end
      if keep and pre and pre.s then
        local any = false
        for _, p in pairs(pre.s) do if ok(p) then any = true break end end
        keep = any
      end
      if not keep then cand[id] = nil; changed = true end
    end
  end
  -- What a quest is worth to you, in quests of your level: quest XP grows about 7% a level, a green
  -- quest goes gray within a level or two (x0.6), and one that opens later needs leveling first (x0.8).
  -- (Sam's Druid at 23: Stonetalon's 18-20 quests are worth about half of Ashenvale's 23-26 ones.)
  local function weigh(c)
    local w = 1 + 0.07 * (c.ql - L)
    if w < 0.3 then w = 0.3 elseif w > 1.5 then w = 1.5 end
    if c.color == "green" then w = w * 0.6 elseif c.color == "soon" then w = w * 0.8 end
    return w
  end
  -- "only one of these" sets (exclusiveTo) count once
  local good, green, soon, worth = 0, 0, 0, 0
  local taken = {}
  local ids = {}
  for id in pairs(cand) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local c = cand[id]
    local dup = taken[id]
    if not dup then
      for _, x in pairs(c.ex or {}) do taken[math.abs(x)] = true end
      if c.color == "green" then green = green + 1 elseif c.color == "soon" then soon = soon + 1 else good = good + 1 end
      worth = worth + weigh(c)
    end
  end
  zqCache[key] = { good = good, green = green, soon = soon, worth = worth }
  return good, green, soon, worth
end

-- How far a zone's quests carry you: walk your next levels in order, doing each quest from the level
-- it opens (and only while it's neither red nor gray), at the XP it gives you then, with the kills on
-- the way (questShare). Returns the levels gained (capped at planRules.horizon), the level you'd
-- reach, and how many quests that took. A zone you're outgrowing runs out fast (its quests go gray);
-- one for your level keeps opening new ones. Replaces counting quests, which made a zone you're
-- nearly done with look as good as one you're just starting (Sam, 5 Dec: the Barrens at 24 over
-- Thousand Needles).
function QR.ZoneRunway(uiMap, st)
  if not zoneQuests then return nil end
  local R = QR.planRules
  local L = st.level or 1
  local done = DoneSet()
  local nDone = 0
  for _ in pairs(done) do nDone = nDone + 1 end
  local inLog = {}
  for _, q in ipairs(st.quests or {}) do if q.id then inLog[q.id] = true end end
  local xpNow = (UnitXP and UnitXP("player")) or 0
  local key = uiMap .. ":" .. L .. ":" .. math.floor(xpNow / 500) .. ":" .. nDone .. ":" .. #(st.quests or {})
  local c0 = runwayCache[key]
  if c0 then return c0.levels, c0.reach, c0.quests end
  local top = L + R.horizon
  local cand = {}
  for _, area in ipairs(AreasOf(uiMap)) do
    for _, e in ipairs(zoneQuests[area] or {}) do
      local id, ql, rl = e[1], e[2], e[3]
      if not done[id] and (inLog[id] or (rl <= top and QR.Difficulty(ql, L) ~= "gray"))
        and (not QR.QuestForMe or QR.QuestForMe(id)) then
        cand[id] = { id = id, ql = ql, rl = rl, pre = e[4], ex = e[5] }
      end
    end
  end
  -- (the same chain rule as ZoneQuestsForYou: what a quest needs is done, in your log, or here)
  local function ok(p) p = math.abs(p); return done[p] or inLog[p] or cand[p] ~= nil end
  local changed = true
  while changed do
    changed = false
    for id, c in pairs(cand) do
      local pre, keep = c.pre, true
      if pre and pre.g then for _, p in pairs(pre.g) do if not ok(p) then keep = false break end end end
      if keep and pre and pre.s then
        local any = false
        for _, p in pairs(pre.s) do if ok(p) then any = true break end end
        keep = any
      end
      if not keep then cand[id] = nil; changed = true end
    end
  end
  local list, taken = {}, {}
  local ids = {}
  for id in pairs(cand) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    if not taken[id] then
      for _, x in pairs(cand[id].ex or {}) do taken[math.abs(x)] = true end
      list[#list + 1] = cand[id]
    end
  end
  -- lowest first: those go gray soonest
  table.sort(list, function(a, b) if a.ql ~= b.ql then return a.ql < b.ql end return a.id < b.id end)
  local function need(lv) return (QR.xpToLevel and QR.xpToLevel[lv]) or (lv * 1000) end
  local function xpFor(c, lv)
    local x = QR.QuestXP and QR.QuestXP(c.id, lv)
    if not x then
      -- no XP data for it: about 1/15 of a level of its own, scaled like the game does
      local base = need(c.ql) / 15
      local mult = math.max(1, math.min(10, 2 * (c.ql - lv) + 20)) / 10
      x = base * mult
    end
    return x / R.questShare
  end
  local lv, xp = L, math.min(xpNow, need(L))
  local start = L + xp / need(L)
  local usedQ, n = {}, 0
  local progress = true
  local grind = 0
  while progress and lv < top do
    progress = false
    -- Nothing open at this level, but quests open at the next: kill your way there (at most
    -- grindMax levels in all). Thousand Needles at 23 had none open and so no runway at all.
    local opensNext = false
    for _, c in ipairs(list) do
      if not usedQ[c.id] and c.rl <= lv + 1 then
        local col = QR.Difficulty(c.ql, lv + 1)
        if col ~= "red" and col ~= "gray" then opensNext = true break end
      end
    end
    local openNow = false
    for _, c in ipairs(list) do
      if not usedQ[c.id] and c.rl <= lv then
        local col = QR.Difficulty(c.ql, lv)
        if col ~= "red" and col ~= "gray" then openNow = true break end
      end
    end
    if not openNow and opensNext and grind < R.grindMax then
      local short = (need(lv) - xp) / need(lv)
      if grind + short <= R.grindMax then
        grind = grind + short
        xp, lv = 0, lv + 1
      end
    end
    for _, c in ipairs(list) do
      if not usedQ[c.id] and c.rl <= lv then
        local col = QR.Difficulty(c.ql, lv)
        if col ~= "red" and col ~= "gray" then
          usedQ[c.id] = true; n = n + 1; progress = true
          xp = xp + xpFor(c, lv)
          while xp >= need(lv) and lv < top do xp = xp - need(lv); lv = lv + 1 end
          if lv >= top then break end
        end
      end
    end
  end
  local reach = lv + (lv < top and xp / need(lv) or 0)
  local levels = math.max(0, reach - start - grind * (1 - R.grindWorth))
  runwayCache[key] = { levels = levels, reach = reach, quests = n }
  return levels, reach, n
end

-- The zone chooser's list: zones with your quests, and zones for your level with quests waiting.
-- Each has why it fits; the best one (what "Show my best route" picks) comes first.
function QR.PlanZoneOptions(result)
  result = result or QR.last or {}
  local st = result.st or {}
  local p = st.plan
  if not p then return {}, nil end
  local z = QR.ZoneAdvice and QR.ZoneAdvice(st) or {}
  local byMap, list = {}, {}
  local function get(ui)
    if not ui or IsCity(ui) then return nil end
    local e = byMap[ui]
    if not e then
      e = { uiMap = ui, name = QR.MapName and QR.MapName(ui) or nil, log = 0, pick = 0, waiting = 0, green = 0 }
      byMap[ui] = e
      list[#list + 1] = e
    end
    return e
  end
  for ui, n in pairs(p.counts or {}) do local e = get(ui); if e then e.log = n end end
  for ui, n in pairs(p.pickups or {}) do local e = get(ui); if e then e.pick = n end end
  for _, a in ipairs(z.all or {}) do
    local e = get(a.uiMap)
    if e then e.waiting, e.green, e.min, e.max = a.good or 0, a.green or 0, a.min, a.max end
  end
  local L = st.level or 1
  -- zones on the leveling table for your level, even with nothing open there yet
  for name, zi in pairs(QR.levelZones or {}) do
    if zi[1] <= L + 2 and zi[2] >= L and (not QR.ZoneForMe or QR.ZoneForMe(name, st, p.name)) then
      local ui = QR.UiMapByName and QR.UiMapByName(name)
      if ui then get(ui) end
    end
  end
  -- the leveling path (PathData.lua): its zones for your level are always in the list
  local race
  if UnitRace then race = select(2, UnitRace("player")) end
  local path = QR.PathStations and QR.PathStations(L, race, st.faction) or {}
  for name in pairs(path) do
    local ui = QR.UiMapByName and QR.UiMapByName(name)
    if ui then get(ui) end
  end
  -- what each zone still holds for you (counted from all of Questie's quests there)
  if not zoneQuests and QR.BuildZoneQuestIndex then
    QR.BuildZoneQuestIndex(function() if QR.zoneChooserShown and QR.zoneChooserShown() then QR.ShowZoneChooser() end end)
  end
  for _, e in ipairs(list) do
    local good, green, soon, worth = QR.ZoneQuestsForYou(e.uiMap, st)
    -- a total below what's open right now means the data for that zone is incomplete: don't show it
    if good and good + (green or 0) >= e.waiting then
      e.total, e.totalGreen, e.soon, e.weighed = good, green, soon or 0, worth
    end
  end
  for _, e in ipairs(list) do
    e.current = e.uiMap == p.uiMap
    -- How much leveling the zone holds for you: its quests now and over the next few levels, each
    -- weighed by its XP to you (ZoneQuestsForYou), or else what's open now (green at half).
    -- Counting quests alone made a zone you're outgrowing look as good as one for your level.
    e.worth = math.max(e.waiting + 0.5 * e.green,
      e.weighed or ((e.total or 0) + 0.5 * (e.totalGreen or 0)))
    -- the zone's level range comes from the zone table, whether or not quests were counted there
    local zi = e.name and QR.levelZones and QR.levelZones[e.name]
    if zi then e.min, e.max = e.min or zi[1], e.max or zi[2] end
    -- the range's colour, like quest difficulty: gray outleveled, green near the top, red a bit
    -- high, yellow right for you (the words say the same, so it never depends on colour alone)
    e.rangeColor, e.fitFactor = "yellow", 1
    if e.max and L >= e.max then e.fit, e.rangeColor, e.fitFactor = "you've outleveled it", "gray", 0.3
    elseif e.max and L >= e.max - 2 then e.fit, e.rangeColor, e.fitFactor = "near the top of its range", "green", 0.8
    elseif e.min and L < e.min - 1 then e.fit, e.rangeColor, e.fitFactor = "a bit high for you", "red", 0.4 end
    -- across the ocean: a boat trip first
    local cont = QR.ToWorld and QR.ToWorld(e.uiMap, 0.5, 0.5)
    e.farAway = st.player and st.player.cont and cont and cont ~= st.player.cont and not e.current or nil
    if e.farAway then e.fit = (e.fit and (e.fit .. ", ") or "") .. "on another continent" end
    -- How recommended it is: the quests there for you (your own count double), weighed by how the
    -- zone fits your level and how far it is. (The leveling path, #36, joins this later.)
    -- (your log's quests are already in what the zone holds for you; already having them is worth a
    -- little more, not double: Sam's Stonetalon was the best pick on 5 quests in the log)
    e.score = (e.worth + 0.5 * e.log + 0.5 * e.pick) * e.fitFactor * (e.farAway and 0.8 or 1)
    -- the leveling path: next on your path counts for more, an alternative on it a little more
    -- (next on your path x1.5, an alternative x1.1, a zone you've passed x0.5 in place of the
    -- zone table's "near the top". The path is the leveling guides' judgment: where the quest hubs,
    -- chains and mobs for your level are. Counting quests can't see that a zone you skipped starts
    -- every chain with green steps; Sam's Druid at 23 had Stonetalon as close as Ashenvale on counts.)
    local onPath = e.name and path[e.name]
    if onPath then
      e.path = onPath.kind
      if onPath.kind == "behind" then
        local f = math.min(e.fitFactor, 0.5) -- never kinder than outleveled
        e.score = e.score / e.fitFactor * f
        e.fitFactor = f -- (so it's never a "Good pick")
        e.pathText = "behind you on your path"
      else
        e.score = e.score * (onPath.kind == "next" and 1.5 or 1.1)
        if onPath.kind == "next" then e.hubs = onPath.hubs end
        e.pathText = onPath.kind == "next" and ("next on your path" .. (onPath.hubs and (" (" .. onPath.hubs .. ")") or ""))
          or "an alternative on your path"
      end
    end
  end
  -- Runway: how many levels each zone's quests carry you from here (QR.ZoneRunway), less the time
  -- it takes to get there, counted in levels at your pace. The leveling guides' path tips a close
  -- call (pathNudge). This is the ranking whenever the quest index is built; the counting above
  -- stays only as the fallback while it builds.
  local R = QR.planRules
  local haveRunway = zoneQuests ~= nil
  if haveRunway then
    local pace = QR.Pace and QR.Pace()
    local xpMax = UnitXPMax and UnitXPMax("player") or 0
    -- minutes a level takes you: your pace this session, or about 2.5 minutes a level of character
    local minPerLevel = (pace and pace.perHour and pace.perHour > 0 and xpMax > 0) and (xpMax / pace.perHour * 60) or (2.5 * L)
    for _, e in ipairs(list) do
      local levels, reach, n = QR.ZoneRunway(e.uiMap, st)
      e.runway, e.reach, e.runwayQuests = levels or 0, reach, n or 0
      local move = 0
      if not e.current then
        move = R.moveMinutes * (e.farAway and 2.5 or 1) / math.max(minPerLevel, 1)
      end
      e.moveCost = move
      local nudge = (e.path == "next" and R.pathNudge) or (e.path and e.path ~= "behind" and R.pathNudge / 2) or 0
      e.score = math.min(e.runway, R.horizon) - move + nudge
    end
  end
  -- Best: the best weighed. Not the zone advice's "move on to": that works from your current zone,
  -- so picking the best made a different zone the best (Sam's Stonetalon and Barrens flip). The
  -- weighing doesn't depend on which zone is yours, so the best stays put whichever you pick.
  local best
  for _, e in ipairs(list) do if not best or e.score > best.score then best = e end end
  -- The verdict, beside each zone: how recommended it is for you, against the best.
  -- Your zone stays the best unless another carries you clearly further (switchAt levels): a close
  -- call isn't worth the move, and finishing quests in your zone shouldn't flip the advice.
  if haveRunway and best and not best.current then
    for _, e in ipairs(list) do
      if e.current and best.score - e.score < R.switchAt then best = e end
    end
  end
  local top = best and best.score or 0
  for _, e in ipairs(list) do
    local r = top > 0 and e.score / top or 0
    if e == best then e.verdict, e.verdictLevel = "Best pick", "high"
    elseif haveRunway then
      -- in levels: a good pick carries you 2+ levels and nearly as far as the best
      if e.runway >= 2 and e.score >= top - 1 then e.verdict, e.verdictLevel = "Good pick", "high"
      elseif e.runway >= 1 then e.verdict, e.verdictLevel = "Fair", "medium"
      else e.verdict, e.verdictLevel = "Not now", "low" end
    elseif r >= 0.6 and e.fitFactor >= 0.8 then e.verdict, e.verdictLevel = "Good pick", "high"
    elseif r >= 0.3 then e.verdict, e.verdictLevel = "Fair", "medium"
    else e.verdict, e.verdictLevel = "Not now", "low" end
  end
  for _, e in ipairs(list) do
    local why = {}
    if e.runway then
      -- the reason, in levels: how far its quests carry you from here
      local from = math.floor(e.reach and (e.reach - e.runway) or L)
      local to = e.reach and math.floor(e.reach) or from
      if e.runway < 0.3 then why[#why + 1] = "little questing left here for you"
      elseif e.runway >= R.horizon then why[#why + 1] = string.format("%d+ levels of questing (%d to %d and on)", R.horizon, from, from + R.horizon)
      elseif to > from then why[#why + 1] = string.format("about %.1f levels of questing (%d to %d)", e.runway, from, to)
      else why[#why + 1] = string.format("about %.1f of a level of questing", e.runway) end
    end
    -- (the leveling guides' path weighs the ranking, but isn't shown: Sam, 5 Dec, it isn't something
    -- the player needs to see; the zone's quests and levels are)
    why[#why + 1] = (e.waiting == 0 and "none" or tostring(e.waiting)) .. " open now"
    if e.total then
      local all = e.total + (e.totalGreen or 0)
      why[#why + 1] = "~" .. all .. " in the zone for you" .. ((e.totalGreen or 0) > 0 and (" (" .. e.totalGreen .. " easy)") or "")
      if (e.soon or 0) > 0 then why[#why + 1] = "~" .. e.soon .. " more as you level" end
    end
    if e.log > 0 then why[#why + 1] = e.log .. " of yours in your log" end
    if e.pick > 0 then why[#why + 1] = e.pick .. " to pick up on the way" end
    if e.green > e.waiting and e.green > 0 then why[#why + 1] = "mostly green now" end
    if e.fit then why[#why + 1] = e.fit end
    e.why = table.concat(why, ", ")
    e.whyList = why
    e.best = e == best
  end
  table.sort(list, function(a, b)
    if a.best ~= b.best then return a.best end
    if a.current ~= b.current then return a.current end
    return a.score > b.score
  end)
  local out = {}
  for _, e in ipairs(list) do
    if #out >= 6 then break end
    local named = e.name and not tostring(e.name):match("^%d+$")
    -- worth listing: quests at your level, a real share of your log, or it's your zone now (a stray
    -- turn-in somewhere doesn't make it a place to level)
    local worth = e.current or e.best or e.worth >= 1 or e.log >= QR.planRules.minQuests
    -- a zone you're past the top of isn't a place to level (Sam, 5 Dec: Durotar 1-10 at 18); your
    -- quests there are still counted under What else
    local outgrown = e.max and L > e.max and not e.current
    if named and worth and not outgrown then out[#out + 1] = e end
  end
  -- When even the best is thin, say what to do: finish here, move on, or a dungeon.
  local advice, dungeon
  if best and best.worth < 5 then
    local cur
    for _, e in ipairs(list) do if e.current then cur = e end end
    local nextZ
    for _, e in ipairs(list) do
      if not e.current and e.min and e.min <= L + 2 and (not nextZ or e.worth > nextZ.worth) then nextZ = e end
    end
    for _, d in ipairs(result.dungeons or {}) do
      if (d.level == "high" or d.level == "medium") and not dungeon then dungeon = d end
    end
    local parts = { "Nothing great right now." }
    if cur and cur.log > 0 then parts[#parts + 1] = "Finish your " .. cur.log .. " quests in " .. cur.name .. (nextZ and "," or ".") end
    if nextZ then parts[#parts + 1] = ((#parts > 1) and "then head to " or "Head to ") .. nextZ.name .. (nextZ.min and (" (" .. nextZ.min .. "-" .. nextZ.max .. ")") or "") .. "." end
    if dungeon then parts[#parts + 1] = "Or run " .. dungeon.name .. " if you can get a group." end
    advice = table.concat(parts, " ")
  end
  return out, best, advice, dungeon
end

-- "Show my best route": plan from everything Headway knows, as if starting fresh.
function QR.BestPlan(result)
  local _, best = QR.PlanZoneOptions(result)
  if best then
    SetPlan(best.uiMap, false)
  else
    DB().plan = nil
  end
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

-- The player's choices. Picking Headway's own best pick isn't a change of yours: it's the
-- recommended route, so it doesn't show under "Your changes" and there's nothing to undo (Sam, 4 Dec).
function QR.SetPlanZone(uiMap)
  if not uiMap then return end
  local best
  if QR.PlanZoneOptions and QR.last and QR.last.st then
    local ok, _, b = pcall(QR.PlanZoneOptions, QR.last)
    if ok then best = b end
  end
  SetPlan(uiMap, not (best and best.uiMap == uiMap))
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
