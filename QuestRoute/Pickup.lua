-- Headway: quests to pick up. Uses Questie's own list of quests you can accept right now,
-- keeps the ones at a sensible level near you or near your route, and hands them to the router.

local _, ns = ...
local QR = ns.QR

QR.pickupRules = {
  -- While you have quest work or turn-ins open, a quest giver only joins the route when it's on
  -- the way: this close to you or to a stop you're going to anyway. Leaving the area to collect
  -- new quests waits until the work here is done.
  nearPlayer = 200,   -- yards
  nearRoute = 200,    -- yards
  -- With nothing left to do nearby, givers this far away lead you on to the next area.
  nextArea = 1500,    -- yards
  -- A quest whose work is this close to work you're already heading out to do is picked up first,
  -- from a giver as far as nextArea, so you don't come back to find it and have to go out again.
  workNear = 300,     -- yards
  fetchFirst = 0.75,  -- ...only if the detour now is under this share of the trip back later
  valueFactor = 0.5,  -- a pick-up is worth this share of the quest's XP value now
  sameTown = 150,     -- yards: givers this close to a pick-up or turn-in on the route all come along
}

local function AvailableSet()
  local loader = rawget(_G, "QuestieLoader")
  if not (loader and loader.ImportModule) then return nil end
  local ok, mod = pcall(loader.ImportModule, loader, "AvailableQuests")
  if ok and mod and type(mod.__availableQuests) == "table" then return mod.__availableQuests end
  return nil
end

-- Quests Questie wrongly holds back. Questie checks each quest's race and class once and keeps the
-- answer (QuestieDB.autoBlacklist); a check that runs before it has read your race answers "no",
-- and that "no" stays all session, every session. Sam's Tauren druid at Freewind Post (5 Dec):
-- Wind Rider and WANTED: Arnak Grimtotem on offer in the game, hidden by Questie as "race" though
-- QuestiePlayer.HasRequiredRace said yes. Here: those quests checked again, with the rest of the
-- checks Questie skipped after the race (done, hidden, earlier quests, only-one-of). A quest with a
-- profession, reputation or spell requirement stays out: Headway can't check those as Questie does.
local recovered, recoveredKey = {}, nil
local function RecoveredQuests()
  local loader = rawget(_G, "QuestieLoader")
  if not (loader and loader.ImportModule) then return recovered end
  local okD, D = pcall(loader.ImportModule, loader, "QuestieDB")
  local okP, P = pcall(loader.ImportModule, loader, "QuestiePlayer")
  if not (okD and D and type(D.autoBlacklist) == "table" and D.QueryQuestSingle and okP and P and P.HasRequiredRace) then
    return recovered
  end
  local Q = rawget(_G, "Questie")
  local char = Q and Q.db and Q.db.char or {}
  local done, hidden = char.complete or {}, char.hidden or {}
  local nDone, nBlack = 0, 0
  for _ in pairs(done) do nDone = nDone + 1 end
  for _ in pairs(D.autoBlacklist) do nBlack = nBlack + 1 end
  local key = ((UnitLevel and UnitLevel("player")) or 0) .. ":" .. nDone .. ":" .. nBlack
  if key == recoveredKey then return recovered end
  recoveredKey, recovered = key, {}
  local okC, C = pcall(loader.ImportModule, loader, "QuestieCorrections")
  local hiddenAll = okC and C and C.hiddenQuests or {}
  local function q(id, field)
    local ok, v = pcall(D.QueryQuestSingle, id, field)
    return ok and v or nil
  end
  local function set(v) return v ~= nil and v ~= 0 and not (type(v) == "table" and next(v) == nil) end
  for id, why in pairs(D.autoBlacklist) do
    if (why == "race" or why == "class") and not done[id] and not hidden[id] and not hiddenAll[id] then
      local races, classes = q(id, "requiredRaces"), q(id, "requiredClasses")
      local okRace = not set(races) or P.HasRequiredRace(races)
      local okClass = not set(classes) or not P.HasRequiredClass or P.HasRequiredClass(classes)
      if okRace and okClass and not (set(q(id, "requiredSkill")) or set(q(id, "requiredMinRep"))
          or set(q(id, "requiredMaxRep")) or set(q(id, "requiredSpell")) or set(q(id, "parentQuest"))) then
        local keep = true
        local single, group = q(id, "preQuestSingle"), q(id, "preQuestGroup")
        if type(single) == "table" and next(single) then
          keep = false
          for _, pid in pairs(single) do if done[pid] then keep = true break end end
        elseif type(group) == "table" then
          for _, pid in pairs(group) do if not done[pid] then keep = false break end end
        end
        local ex = q(id, "exclusiveTo")
        if keep and type(ex) == "table" then
          for _, x in pairs(ex) do if done[x] then keep = false break end end
        end
        if keep then recovered[id] = true end
      end
    end
  end
  return recovered
end

QR.RecoveredQuests = function() return RecoveredQuests() end

local starterCache = {}
local starterPatrol = {}
-- The quest giver walks a path (see QR.AddNpcPoints): its name, or nil.
function QR.StarterPatrol(qid) return starterPatrol[qid] end
local function StarterPoints(qid)
  if starterCache[qid] ~= nil then return starterCache[qid] or nil end
  local sb = QR.dbGet("Quest", qid, "startedBy")
  local raw = {}
  local name
  local ctx = {}
  if type(sb) == "table" then
    for _, npc in pairs(sb[1] or {}) do
      local nm = QR.dbGet("Npc", npc, "name")
      name = name or nm
      QR.AddNpcPoints(raw, npc, nm, ctx)
    end
    for _, ob in pairs(sb[2] or {}) do
      local nm = QR.dbGet("Object", ob, "name")
      name = name or nm
      QR.AddSpawnPoints(raw, QR.dbGet("Object", ob, "spawns"), nm)
    end
  end
  starterPatrol[qid] = ctx.patrol
  local pts = QR.Finalize(raw)
  local usable = {}
  for _, p in ipairs(pts) do if p.x then usable[#usable + 1] = p end end
  if #usable == 0 then
    starterCache[qid] = false
    return nil
  end
  starterCache[qid] = { points = usable, name = name }
  return starterCache[qid]
end

function QR.ClearPickupCache() starterCache = {} end

-- items: route items already chosen ({ spot = ... }), used to judge "near the route".
------------------------------------------------------------------------------------------
-- PvP filter: Questie's PvP tag, the Battlegrounds quest category, battleground zones,
-- the "flags you for PvP" quest flag, and a few telltale names as a last resort.
------------------------------------------------------------------------------------------

local BATTLEGROUND_SORT = -25
local PVP_ZONES = { [2597] = true, [3277] = true, [3358] = true } -- Alterac Valley, Warsong Gulch, Arathi Basin
local QUEST_FLAGS_PVP = 8192
local PVP_WORDS = { "battleground", "warsong gulch", "arathi basin", "alterac valley", "call to arms", "honor the fallen" }

local questieDB
local function QuestieDBModule()
  if questieDB == nil then
    questieDB = false
    local loader = QuestieLoader
    if loader and loader.ImportModule then
      local ok, mod = pcall(loader.ImportModule, loader, "QuestieDB")
      if ok and mod then questieDB = mod end
    end
  end
  return questieDB or nil
end

function QR.IsPvPQuest(qid)
  local db = QuestieDBModule()
  if db and db.IsPvPQuest then
    local ok, yes = pcall(db.IsPvPQuest, qid)
    if ok and yes then return true end
  end
  local zos = QR.dbGet("Quest", qid, "zoneOrSort")
  if zos == BATTLEGROUND_SORT or PVP_ZONES[zos] then return true end
  local flags = QR.dbGet("Quest", qid, "questFlags")
  if type(flags) == "number" and flags % (2 * QUEST_FLAGS_PVP) >= QUEST_FLAGS_PVP then return true end
  local name = (QR.dbGet("Quest", qid, "name") or ""):lower()
  for _, w in ipairs(PVP_WORDS) do
    if name:find(w, 1, true) then return true end
  end
  return false
end

function QR.PickupCandidates(st, items)
  if not QR.Opt("showPickups") then return {} end
  local set = AvailableSet()
  if not set then return {} end
  local inLog = {}
  for _, q in ipairs(st.quests) do if q.id then inLog[q.id] = true end end
  local rules = QR.pickupRules
  local from = (st.player and st.player.x) and st.player or nil
  local out = {}
  -- Whether b is within `limit` of a. The walking estimate (QR.Dist) is never shorter than a
  -- straight line, and it's far slower (it works out zone crossings), so the straight line rules
  -- out the many far-away pairs first. A profile showed 16,000+ estimates here in one refresh.
  local function Within(a, b, limit)
    if not (a and b and a.x and b.x) or a.cont ~= b.cont then return false end
    local dx, dy = a.x - b.x, a.y - b.y
    if dx * dx + dy * dy > limit * limit then return false end
    local d = QR.Dist(a, b)
    return d ~= nil and d <= limit
  end
  -- busy: you have quest work or turn-ins on this continent
  local busy = false
  for _, it in ipairs(items or {}) do
    if it.spot and (not from or it.spot.cont == from.cont) then busy = true break end
  end
  local playerRange = busy and rules.nearPlayer or rules.nextArea
  -- The walks that leave an enclosed valley run along its road (through its exit): a giver beside
  -- that road is on the way too.
  local roads = {}
  if from and QR.ViaPoints then
    for _, it in ipairs(items or {}) do
      local via = it.spot and QR.ViaPoints(from, it.spot) or {}
      if #via > 0 then
        local prev = from
        for _, v in ipairs(via) do roads[#roads + 1] = { prev, v }; prev = v end
        roads[#roads + 1] = { prev, it.spot }
      end
    end
  end
  local function NearRoad(p)
    for _, sg in ipairs(roads) do
      local a, b = sg[1], sg[2]
      if a.cont == p.cont and b.cont == p.cont then
        local vx, vy = b.x - a.x, b.y - a.y
        local L = vx * vx + vy * vy
        local t = L > 0 and math.max(0, math.min(1, ((p.x - a.x) * vx + (p.y - a.y) * vy) / L)) or 0
        local dx, dy = p.x - (a.x + t * vx), p.y - (a.y + t * vy)
        if dx * dx + dy * dy <= rules.nearRoute * rules.nearRoute then return true end
      end
    end
    return false
  end
  -- the quest work out in the field you're heading to (kill, collect), to match new quests against
  local field = {}
  for _, it in ipairs(items or {}) do
    if it.q and it.q.bucket == "active" and it.spot then field[#field + 1] = it end
  end
  -- `giver`: where you'd pick it up. Only worth fetching first when that's clearly cheaper than
  -- coming back for it later: the detour to the giver now must cost well under the round trip from
  -- the giver back out to the work.
  local function WorkHere(qid, giver)
    if #field == 0 or not QR.QuestPoints then return nil end
    local ok, pts = pcall(QR.QuestPoints, { id = qid, complete = false, objectives = {} })
    if not ok or not pts then return nil end
    local with = {}
    for _, it in ipairs(field) do
      local hit = false
      for _, p in ipairs(pts) do
        if p.x then
          if Within(p, it.spot, rules.workNear) then hit = true break end
          for _, a in ipairs(it.area or {}) do
            if Within(p, a, rules.workNear) then hit = true break end
          end
          if hit then break end
        end
      end
      if hit then with[#with + 1] = it end
    end
    if #with == 0 then return nil end
    if from and giver then
      local work, wd
      for _, it in ipairs(with) do
        local dd = QR.Dist(from, it.spot)
        if dd and (not wd or dd < wd) then work, wd = it.spot, dd end
      end
      local toGiver, giverToWork = QR.Dist(from, giver), work and QR.Dist(giver, work)
      if not (wd and toGiver and giverToWork) then return nil end
      local now = toGiver + giverToWork - wd    -- extra walking to fetch it first
      local later = 2 * giverToWork             -- coming back out for it afterwards
      if now > rules.fetchFirst * later then return nil end
    end
    return with
  end
  -- The zone you're leveling in, when none of your quests are there yet (you just chose it in the
  -- zone chooser): its givers lead you there, or the route never goes. Picking Thousand Needles
  -- from the Barrens changed nothing, and the plan fell back to the Barrens (Sam, 5 Dec).
  local planZone = QuestRouteCharDB and QuestRouteCharDB.plan and QuestRouteCharDB.plan.uiMap
  if planZone and QR.ZoneMapOf then
    for _, it in ipairs(items or {}) do
      if it.spot and it.spot.uiMap and QR.ZoneMapOf(it.spot.uiMap) == planZone then planZone = nil break end
    end
  end
  local planCands = {}
  local skipPvP = QR.Opt("skipPvP")
  local all = set
  local extra = RecoveredQuests()
  if next(extra) then
    all = {}
    for qid in pairs(set) do all[qid] = true end
    for qid in pairs(extra) do all[qid] = true end
  end
  for qid in pairs(all) do
    QR.MaybeYield() -- many quests can be available: let the frame go on between them
    if not inLog[qid] and not (skipPvP and QR.IsPvPQuest(qid)) and (not QR.QuestForMe or QR.QuestForMe(qid)) then
      local req = QR.dbGet("Quest", qid, "requiredLevel") or 0
      local qLevel = QR.dbGet("Quest", qid, "questLevel") or req
      local zos = QR.dbGet("Quest", qid, "zoneOrSort")
      local isDungeon = type(zos) == "number" and zos > 0 and QR.DungeonForArea and QR.DungeonForArea(zos)
      if qLevel and qLevel > 0 and req <= st.level and not isDungeon then
        local color = QR.Difficulty(qLevel, st.level)
        -- red too: how hard is too hard is the player's call; its line says "very hard" (Sam, 5 Dec)
        if color ~= "gray" then
          local s = StarterPoints(qid)
          if s then
            local best, bd
            for _, p in ipairs(s.points) do
              local d = from and QR.Dist(from, p)
              if d and (not bd or d < bd) then best, bd = p, d end
            end
            best = best or s.points[1]
            local near = bd and bd <= playerRange
            -- a core class quest is worth the trip anywhere on your continent
            if not near and from and best.cont == from.cont and QR.ClassQuestTier
              and QR.classQuestRules.coreAnyDistance and QR.ClassQuestTier(qid) == "core" then near = true end
            if not near then
              for _, it in ipairs(items) do
                if Within(it.spot, best, rules.nearRoute) then near = true break end
              end
            end
            if not near and best.x and NearRoad(best) then near = true end
            -- the next step of the chain you're doing first: wherever its giver is
            if not near and QR.FirstQuestId and QR.FirstQuestId() == qid then near = true end
            -- its work is out where you're already going: pick it up before you head out
            local workWith
            if not near and busy and bd and bd <= rules.nextArea then
              workWith = WorkHere(qid, best)
              if workWith then near = true end
            end
            local inPlan = not near and planZone and best.uiMap and QR.ZoneMapOf(best.uiMap) == planZone
            if near or inPlan then
              local q = {
                id = qid, title = QR.dbGet("Quest", qid, "name") or ("Quest " .. qid), level = qLevel,
                complete = false, objectives = {}, pickup = true, color = color, npc = s.name,
                elite = QR.QuestIsElite and QR.QuestIsElite(qid) or nil,
              }
              local c = {
                q = q, spot = { cont = best.cont, x = best.x, y = best.y, uiMap = best.uiMap, zx = best.zx, zy = best.zy },
                dist = bd or 0, before = workWith, -- before: field work this pick-up must come ahead of
              }
              if near then out[#out + 1] = c else planCands[#planCands + 1] = c end
            end
          end
        end
      end
    end
  end
  -- The new zone's first hub: the giver there nearest you, and the others around it.
  if #planCands > 0 then
    local hub
    for _, c in ipairs(planCands) do
      if c.dist > 0 and (not hub or c.dist < hub.dist) then hub = c end
    end
    hub = hub or planCands[1]
    for _, c in ipairs(planCands) do
      local dx, dy = (c.spot.x or 0) - (hub.spot.x or 0), (c.spot.y or 0) - (hub.spot.y or 0)
      if c.spot.cont == hub.spot.cont and dx * dx + dy * dy <= rules.nextArea * rules.nextArea then c.planHub = true; out[#out + 1] = c end
    end
  end
  return out
end
