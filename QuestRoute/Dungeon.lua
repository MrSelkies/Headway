-- Headway: dungeons. For each level-appropriate dungeon, weighs the quests you have and the
-- quests you could pick up against level fit, quests about to go gray, gear and who's around to
-- group with, and says whether to form a group, join one if it's there, wait, or skip.
-- Read-only: it reads the guild roster and party size but never invites, whispers or queues.

local _, ns = ...
local QR = ns.QR
local floor = math.floor

-- Level bands. The nine new WoW Forever dungeons from Blizzard's own list (forum post on
-- Krol'dok Stronghold, which corrected the BlizzCon ranges; checked 4 Dec 2026); classic dungeons
-- follow the usual community bands. Dungeons missing here fall back to their quest levels.
QR.dungeonLevelsAsOf = "2026-12-04"
QR.dungeonLevels = {
  ["Ragefire Chasm"] = { 13, 18 }, ["The Hall of Thanes"] = { 13, 18 },
  ["Ruins of Lordaeron"] = { 15, 20 }, ["Wailing Caverns"] = { 17, 24 },
  ["The Deadmines"] = { 17, 24 }, ["Shadowfang Keep"] = { 18, 25 },
  ["Blackfathom Deeps"] = { 22, 30 }, ["The Stockade"] = { 22, 30 },
  ["Razorfen Kraul"] = { 24, 32 }, ["Gnomeregan"] = { 25, 33 },
  ["Excavation Site: Wetlands"] = { 24, 29 }, ["City of Dalaran"] = { 28, 33 },
  ["Scarlet Monastery"] = { 30, 44 }, ["Razorfen Downs"] = { 34, 42 },
  ["Uldaman"] = { 35, 45 }, ["The Drowned City"] = { 35, 40 },
  ["Krol'dok Stronghold"] = { 40, 45 }, ["Zul'Farrak"] = { 42, 48 },
  ["Maraudon"] = { 42, 52 }, ["The Temple of Atal'Hakkar"] = { 45, 55 },
  ["Alcaz Prison"] = { 48, 53 }, ["Blackrock Depths"] = { 48, 60 },
  ["Blackrock Spire"] = { 53, 60 }, ["Dire Maul"] = { 54, 60 },
  ["Stratholme"] = { 55, 60 }, ["Scholomance"] = { 57, 60 },
  ["Blackmaw Hold"] = { 55, 60 }, ["Shaper's Terrace"] = { 58, 60 },
}

QR.dungeonRules = {
  guildRange = 3,       -- guild members within this many levels of the dungeon band count
  maxListed = 5,        -- quests listed per dungeon
  -- Chains (from Questie's prerequisites) that unlock a dungeon quest. A short one (this many
  -- steps or fewer) whose next step is near you or the entrance joins a Dungeon Run by itself;
  -- longer ones are offered. You can add or remove any of them.
  chainAuto = 2,
  chainNear = 800,      -- yards
  chainMax = 25,        -- steps walked back at most (a guard against loops in the data)
  stepMinutes = 4,      -- rough time per chain step, on top of the walk to its first step
  prepShare = 0.5,      -- a quest's outside work is done on the way when at least this share of
                        -- its known spots are outside the dungeon
}

------------------------------------------------------------------------------------------
-- Dungeon list and quest index (built once, in small steps so the game never stutters)
------------------------------------------------------------------------------------------

local function ZoneDB()
  local loader = rawget(_G, "QuestieLoader")
  if not (loader and loader.ImportModule) then return nil end
  local ok, mod = pcall(loader.ImportModule, loader, "ZoneDB")
  return ok and mod or nil
end

local dungeonInfo, areaToDungeon -- [mainArea] = {name, area, entrance}, [anyArea] = mainArea
local insideArea                 -- [area] = true for every instance area Questie knows (raids too)
local function LoadDungeons()
  if dungeonInfo then return true end
  local z = ZoneDB()
  local list = z and z.private and z.private.dungeons
  if type(list) ~= "table" then return false end
  dungeonInfo, areaToDungeon, insideArea = {}, {}, {}
  for area, d in pairs(list) do
    local name = d[1]
    insideArea[area] = true
    for _, alt in pairs(d[2] or {}) do insideArea[alt] = true end
    if name and QR.dungeonLevels[name] then -- only 5-player leveling dungeons
      local entrance
      local loc = d[4] and d[4][1]
      if loc then entrance = { area = loc[1], zx = loc[2], zy = loc[3] } end
      dungeonInfo[area] = { name = name, area = area, entrance = entrance }
      areaToDungeon[area] = area
      for _, alt in pairs(d[2] or {}) do areaToDungeon[alt] = area end
    end
  end
  return true
end

function QR.DungeonForArea(area)
  if not LoadDungeons() then return nil end
  return area and areaToDungeon[area]
end

local starterCache = {} -- [quest] = where it starts (Starter below)
local questIndex      -- [dungeonArea] = { questIds }
local prevOf          -- [quest] = { quests whose nextQuestInChain is it }, only along dungeon chains
local indexing = false
function QR.DungeonIndexReady() return questIndex ~= nil end
-- Forget the index so the next look builds it again (Questie updated mid-session; tests).
function QR.ResetDungeonIndex()
  questIndex, prevOf, indexing, starterCache = nil, nil, false, {}
  dungeonInfo, areaToDungeon, insideArea = nil, nil, nil
  if QuestRouteDB and QuestRouteDB.indexCache then QuestRouteDB.indexCache.dungeonQuests2 = nil end
end

-- Questie links a chain two ways: a quest names what it needs (preQuestSingle / preQuestGroup),
-- or the step before names it as its nextQuestInChain. The second needs a reverse lookup, built
-- in the same background pass as the dungeon index and then trimmed to the chains that lead to
-- a dungeon quest, so what's saved stays small.
-- (about 1,200 quests to follow on WoW Forever's data, so it runs a few milliseconds a frame too)
local function TrimPrev(all, idx, onDone)
  local keep, seen, todo = {}, {}, {}
  for _, list in pairs(idx) do for _, q in ipairs(list) do todo[#todo + 1] = q end end
  local function step()
    local clock = debugprofilestop or function() return 0 end
    local t0 = clock()
    while #todo > 0 and clock() - t0 < QR.indexBudgetMs do
      local q = table.remove(todo)
      if not seen[q] then
        seen[q] = true
        local before = {}
        for _, key in ipairs({ "preQuestSingle", "preQuestGroup" }) do
          local pre = QR.dbGetRaw("Quest", q, key)
          if type(pre) == "table" then for _, p in pairs(pre) do before[#before + 1] = math.abs(p) end end
        end
        if all[q] then keep[q] = all[q]; for _, p in ipairs(all[q]) do before[#before + 1] = p end end
        for _, p in ipairs(before) do if not seen[p] then todo[#todo + 1] = p end end
      end
    end
    if #todo > 0 then C_Timer.After(0, step) else onDone(keep) end
  end
  step()
end

function QR.BuildDungeonIndex(onDone)
  if questIndex or indexing then return end
  local L = rawget(_G, "LibQuestieDB")
  if not (L and L.Quest and L.Quest.GetAllIds and LoadDungeons()) then return end
  local saved = QR.SavedIndex("dungeonQuests2")
  if saved and saved.byArea then
    questIndex, prevOf = saved.byArea, saved.prevOf or {}
    if onDone then onDone() end
    return
  end
  local ok, ids = pcall(L.Quest.GetAllIds)
  if not ok or type(ids) ~= "table" then return end
  indexing = true
  local idx, prev, i, n = {}, {}, 1, #ids
  -- A few milliseconds a frame (QR.indexBudgetMs), so logging in doesn't stutter.
  local function step()
    local clock = debugprofilestop or function() return 0 end
    local t0 = clock()
    local stop = i - 1
    while stop < n and clock() - t0 < QR.indexBudgetMs do
      stop = stop + 1
      local qid = ids[stop]
      local zos = QR.dbGetRaw("Quest", qid, "zoneOrSort")
      local d = type(zos) == "number" and zos > 0 and areaToDungeon[zos]
      if d then
        idx[d] = idx[d] or {}
        idx[d][#idx[d] + 1] = qid
      end
      local nx = QR.dbGetRaw("Quest", qid, "nextQuestInChain")
      if type(nx) == "number" and nx > 0 and nx ~= qid then
        prev[nx] = prev[nx] or {}
        prev[nx][#prev[nx] + 1] = qid
      end
    end
    i = stop + 1
    if i <= n then
      C_Timer.After(0, step)
    else
      C_Timer.After(0, function()
        TrimPrev(prev, idx, function(keep)
          questIndex, prevOf, indexing = idx, keep, false
          QR.SaveIndex("dungeonQuests2", { byArea = questIndex, prevOf = prevOf })
          if onDone then onDone() end
        end)
      end)
    end
  end
  step()
end

------------------------------------------------------------------------------------------
-- Who could you group with?
------------------------------------------------------------------------------------------

local lastRosterRequest = 0
local function GuildmatesInRange(minL, maxL)
  if not (IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then return 0, {} end
  local now = GetTime and GetTime() or 0
  if now - lastRosterRequest > 60 then
    lastRosterRequest = now
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif GuildRoster then pcall(GuildRoster) end
  end
  -- Never count yourself: check the name (with or without realm) and your character ID.
  local me = (UnitName and UnitName("player") or ""):lower()
  local myGuid = UnitGUID and UnitGUID("player")
  local names = {}
  local total = GetNumGuildMembers() or 0
  for i = 1, total do
    local name, _, _, level, _, _, _, _, online, _, _, _, _, isMobile, _, _, guid = GetGuildRosterInfo(i)
    local short = name and name:match("^[^-]+")
    local isMe = (short and short:lower() == me) or (guid and myGuid and guid == myGuid)
    if online and not isMobile and level and short and not isMe then
      if level >= minL - QR.dungeonRules.guildRange and level <= maxL + QR.dungeonRules.guildRange then
        names[#names + 1] = short .. " (" .. level .. ")"
      end
    end
  end
  table.sort(names)
  return #names, names
end

------------------------------------------------------------------------------------------
-- Where a quest starts: an NPC, an object (a book, a wanted poster) or an item that drops.
-- Outside spots are kept so the nearest one to you can be chosen; a giver who only stands
-- inside a dungeon is marked `inside` (picked up in there, nothing to route).
------------------------------------------------------------------------------------------

local function IsDoable(qid)
  local loader = rawget(_G, "QuestieLoader")
  if not loader then return false end
  local ok, qdb = pcall(loader.ImportModule, loader, "QuestieDB")
  if not (ok and qdb and qdb.IsDoable) then return false end
  local ok2, r = pcall(qdb.IsDoable, qid)
  if ok2 and r then return true end
  -- Questie's early "wrong race" answer (Pickup.lua, QR.RecoveredQuests): Blackfathom Villainy and
  -- the Zoram'gar quests were missing for a Tauren (Sam, 5 Dec).
  local rec = QR.RecoveredQuests and QR.RecoveredQuests()
  return rec and rec[qid] and true or false
end

local function Completed(qid)
  local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")
  if not f then return false end
  local ok, done = pcall(f, qid)
  return ok and done and true or false
end

-- Spots of `spawns`: { outside = finalized points with a position, inside = true when every
-- known spawn is in an instance }.
local function Spots(spawns, label)
  local raw = {}
  QR.AddSpawnPoints(raw, spawns, label)
  local out, nIn = {}, 0
  for _, p in ipairs(QR.Finalize(raw)) do
    if insideArea[p.area] then nIn = nIn + 1
    elseif p.x then out[#out + 1] = p end
  end
  return out, nIn > 0 and #out == 0
end

local function StarterInfo(qid)
  local c = starterCache[qid]
  if c then return c end
  local sb = QR.dbGet("Quest", qid, "startedBy")
  c = false
  if type(sb) == "table" then
    for _, npc in pairs(sb[1] or {}) do
      local name = QR.dbGet("Npc", npc, "name")
      local pts, inside = Spots(QR.dbGet("Npc", npc, "spawns"), name)
      c = { name = name, pts = pts, inside = inside }
      if #pts > 0 then break end
    end
    if not (c and #c.pts > 0) then
      for _, ob in pairs(sb[2] or {}) do
        local name = QR.dbGet("Object", ob, "name")
        local pts, inside = Spots(QR.dbGet("Object", ob, "spawns"), name)
        if not c or #pts > 0 or inside then c = { name = name, pts = pts, inside = inside, object = true } end
        if #pts > 0 then break end
      end
    end
    if not (c and #c.pts > 0) then
      -- An item that starts the quest: where it drops.
      for _, item in pairs(sb[3] or {}) do
        local iname = QR.dbGet("Item", item, "name") or "an item"
        local pts, anyInside, dropper = {}, false, nil
        for _, npc in pairs(QR.dbGet("Item", item, "npcDrops") or {}) do
          local nname = QR.dbGet("Npc", npc, "name")
          local p, inside = Spots(QR.dbGet("Npc", npc, "spawns"), nname)
          if #p > 0 and not dropper then dropper = nname end
          for _, x in ipairs(p) do pts[#pts + 1] = x end
          anyInside = anyInside or inside
        end
        for _, ob in pairs(QR.dbGet("Item", item, "objectDrops") or {}) do
          local oname = QR.dbGet("Object", ob, "name")
          local p, inside = Spots(QR.dbGet("Object", ob, "spawns"), oname)
          if #p > 0 and not dropper then dropper = oname end
          for _, x in ipairs(p) do pts[#pts + 1] = x end
          anyInside = anyInside or inside
        end
        c = { name = #pts > 0 and (iname .. " (from " .. dropper .. ")") or (iname .. (anyInside and " (drops inside)" or "")),
          pts = pts, inside = #pts == 0 and anyInside, item = true }
        if #pts > 0 then break end
      end
    end
  end
  starterCache[qid] = c
  return c
end
function QR.ClearDungeonStarters() starterCache = {} end

-- Where to go for `qid`, nearest to `from`: { name, uiMap, zx, zy, cont, x, y } when there's a
-- spot outside; { name, inside = true } when it's picked up inside; { name } when Questie has
-- no spot; nil when Questie doesn't say who gives it.
local function Starter(qid, from)
  local c = StarterInfo(qid)
  if not c then return nil end
  local p = QR.PickNearest and QR.PickNearest(c.pts, from) or c.pts[1]
  if p then
    return { name = c.name, uiMap = p.uiMap, zx = p.zx, zy = p.zy, cont = p.cont, x = p.x, y = p.y,
      object = c.object, item = c.item }
  end
  return { name = c.name, inside = c.inside or nil, object = c.object, item = c.item }
end
QR.DungeonQuestStarter = Starter

------------------------------------------------------------------------------------------
-- Chains, from Questie alone: the quests that have to come before a dungeon quest
------------------------------------------------------------------------------------------

local function ForMe(qid) return not QR.QuestForMe or QR.QuestForMe(qid) end

-- What `qid` still needs first, for you: all of preQuestGroup, one of preQuestSingle (none if
-- you've done any of them), and the step whose nextQuestInChain is `qid`.
local function Needs(qid)
  local out = {}
  local g = QR.dbGet("Quest", qid, "preQuestGroup")
  if type(g) == "table" then
    for _, p in pairs(g) do p = math.abs(p); if ForMe(p) then out[#out + 1] = p end end
  end
  local one = QR.dbGet("Quest", qid, "preQuestSingle")
  if type(one) == "table" then
    local pick, met = nil, false
    for _, p in pairs(one) do
      p = math.abs(p)
      if Completed(p) then met = true break end
      if not pick and ForMe(p) then pick = p end
    end
    if pick and not met then out[#out + 1] = pick end
  end
  for _, p in ipairs(prevOf and prevOf[qid] or {}) do
    if ForMe(p) then out[#out + 1] = p end
  end
  return out
end

-- The steps before `qid` you haven't done, in the order they come (earliest first). A step in
-- your log ends its branch: what comes before it is done.
function QR.DungeonChain(qid, inLog)
  inLog = inLog or {}
  local steps, seen = {}, { [qid] = true }
  local max = QR.dungeonRules.chainMax
  local function visit(id, depth)
    if depth > max then return end
    for _, p in ipairs(Needs(id)) do
      if not seen[p] and not Completed(p) then
        seen[p] = true
        if not inLog[p] then visit(p, depth + 1) end
        steps[#steps + 1] = p
      end
    end
  end
  visit(qid, 0)
  return steps
end

------------------------------------------------------------------------------------------
-- A dungeon's quests for you, sorted: ready to pick up (avail), behind a chain (locked), and
-- the rest with the reason they're not on a run (other). Quests for the other faction, a
-- class or race you're not, or ones you've done aren't listed at all.
------------------------------------------------------------------------------------------

local function Exclusive(qid, inLog)
  local ex = QR.dbGet("Quest", qid, "exclusiveTo")
  if type(ex) ~= "table" then return false end
  for _, e in pairs(ex) do if inLog[e] or Completed(e) then return true end end
  return false
end

local function DungeonQuests(area, level, inLog, from)
  local avail, locked, other = {}, {}, {}
  if not questIndex then return avail, locked, other end
  local rules = QR.dungeonRules
  for _, qid in ipairs(questIndex[area] or {}) do
    if QR.MaybeYield then QR.MaybeYield() end
    if not inLog[qid] and not Completed(qid) and ForMe(qid) and not Exclusive(qid, inLog) then
      local req = QR.dbGet("Quest", qid, "requiredLevel") or 0
      local maxL = QR.dbGet("Quest", qid, "requiredMaxLevel") or 0
      local qLevel = QR.dbGet("Quest", qid, "questLevel") or req
      local title = QR.dbGet("Quest", qid, "name") or ("Quest " .. qid)
      if qLevel > 0 and qLevel <= 60 then
        local color = QR.Difficulty(qLevel, level)
        local e = { id = qid, title = title, level = qLevel, color = color }
        if color == "gray" then
          e.why = "too low for you now (little XP)"
          other[#other + 1] = e
        elseif maxL > 0 and level > maxL then
          e.why = "only up to level " .. maxL
          other[#other + 1] = e
        elseif IsDoable(qid) then
          if req <= level + 1 then
            e.starter, e.notYet = Starter(qid, from), req > level
            avail[#avail + 1] = e
          else
            e.why = "from level " .. req
            other[#other + 1] = e
          end
        elseif req > level + 3 then
          e.why = "from level " .. req
          other[#other + 1] = e
        else
          local steps = QR.DungeonChain(qid, inLog)
          local nextStep
          for _, s in ipairs(steps) do
            if inLog[s] or IsDoable(s) then nextStep = s break end
          end
          if nextStep then
            local st = { id = nextStep, name = QR.dbGet("Quest", nextStep, "name") or ("Quest " .. nextStep),
              inLog = inLog[nextStep] or false, doable = not inLog[nextStep] }
            if not st.inLog then st.starter = Starter(nextStep, from) end
            e.step, e.left, e.steps = st, #steps, steps
            if st.starter and st.starter.inside then
              e.why = "its chain starts inside the dungeon"
              other[#other + 1] = e
            else
              -- rough time: the walk to its first step, then a few minutes a step
              local sec = #steps * rules.stepMinutes * 60
              local s0 = st.starter
              if s0 and s0.x and from and from.x and QR.Dist and QR.TravelSpeed then
                local d = QR.Dist(from, s0)
                if d then sec = sec + d / QR.TravelSpeed(level) end
              end
              e.seconds = sec
              locked[#locked + 1] = e
            end
          elseif #steps > 0 then
            e.why = "its chain isn't open to you yet"
            other[#other + 1] = e
          else
            local rep = QR.dbGet("Quest", qid, "requiredMinRep")
            local skill = QR.dbGet("Quest", qid, "requiredSkill")
            e.why = (type(rep) == "table" and rep[1]) and "needs reputation first"
              or (type(skill) == "table" and skill[1]) and "needs a profession"
              or "needs something else first"
            other[#other + 1] = e
          end
        end
      end
    end
  end
  table.sort(avail, function(a, b) return a.level < b.level end)
  table.sort(locked, function(a, b) return a.left < b.left end)
  table.sort(other, function(a, b) return a.level < b.level end)
  return avail, locked, other
end

------------------------------------------------------------------------------------------
-- The verdict
------------------------------------------------------------------------------------------

local ORDER = { high = 1, medium = 2, low = 3, wait = 4, outgrown = 5 }

-- Whose capital each city map is. A dungeon whose entrance is inside the other faction's capital
-- (The Hall of Thanes in Ironforge, for the Horde) isn't listed at all: you can't get to it.
local CITY_FACTION = { [1454] = "Horde", [1456] = "Horde", [1458] = "Horde",
  [1453] = "Alliance", [1455] = "Alliance", [1457] = "Alliance" }

-- Where a dungeon's entrance is, for your faction: "city" (the other faction's capital), "enemy"
-- (the other faction's zone), or nil. Also the zone's name and its faction, for the tag and tooltip.
local function EntranceSide(info)
  local e = info.entrance
  if not e then return nil end
  local mine = UnitFactionGroup and UnitFactionGroup("player")
  if mine ~= "Horde" and mine ~= "Alliance" then return nil end
  local other = mine == "Horde" and "Alliance" or "Horde"
  local ui = QR.UiMapForArea and QR.UiMapForArea(e.area)
  local name = ui and QR.MapName and QR.MapName(ui) or nil
  local city = ui and CITY_FACTION[ui]
  if city then
    if city == other then return "city", name, other end
    return nil
  end
  if QR.IsEnemyZone and QR.IsEnemyZone(e.area) then return "enemy", name, other end
  return nil
end

function QR.DungeonAnalysis(st, gearVerdict)
  local level = st.level
  local rules = QR.dungeonRules
  local results = {}
  if not LoadDungeons() then return results, true end -- no Questie dungeon data: nothing to wait for
  if not questIndex then QR.BuildDungeonIndex(function() if QR.RequestRefresh then QR.RequestRefresh() end end) end

  -- How your quests where you're leveling fit you: mostly hard (orange or red) is the moment a
  -- dungeon at your level makes sense, to level into them (Sam, 5 Dec: a druid at 25 in Thousand
  -- Needles with only hard quests left).
  local planZone = st.plan and st.plan.uiMap
  local hereN, hereHard = 0, 0
  for _, q in ipairs(st.quests) do
    if not q.complete and not q.dungeon and q.level and q.level > 0 then
      local zos = q.id and QR.dbGet("Quest", q.id, "zoneOrSort")
      local ui = type(zos) == "number" and zos > 0 and QR.UiMapForArea and QR.UiMapForArea(zos)
      local z = ui and QR.ZoneMapOf and QR.ZoneMapOf(ui) or ui
      if not planZone or not z or z == planZone then
        hereN = hereN + 1
        local c = QR.Difficulty(q.level, level)
        if c == "orange" or c == "red" then hereHard = hereHard + 1 end
      end
    end
  end
  local hardHere = hereN >= 2 and hereHard * 2 >= hereN
  local hereName = planZone and QR.MapName and QR.MapName(planZone) or nil
  -- XP as levels from where you are now
  local xpNow = UnitXP and UnitXP("player") or 0
  local function LevelsFrom(xp)
    local lv, have = level, xpNow + xp
    while QR.xpToLevel and QR.xpToLevel[lv] and have >= QR.xpToLevel[lv] and lv < 60 do have = have - QR.xpToLevel[lv]; lv = lv + 1 end
    local need = QR.xpToLevel and QR.xpToLevel[lv]
    return lv + (need and need > 0 and have / need or 0)
  end
  local startAt = LevelsFrom(0)
  QR.dungeonContext = { hardHere = hardHere, zone = hereName }

  -- Quests in the log, grouped by dungeon.
  local inLog, byDungeon = {}, {}
  for _, q in ipairs(st.quests) do
    if q.id then inLog[q.id] = true end
    local zos = q.id and QR.dbGet("Quest", q.id, "zoneOrSort")
    local d = type(zos) == "number" and areaToDungeon[zos]
    if not d and q.dungeon then
      for area, info in pairs(dungeonInfo) do
        if info.name == q.header then d = area end
      end
    end
    if d and not q.complete then
      byDungeon[d] = byDungeon[d] or {}
      table.insert(byDungeon[d], q)
    end
  end

  local grouped = IsInGroup and IsInGroup() or false
  local groupSize = GetNumGroupMembers and GetNumGroupMembers() or 0

  for area, info in pairs(dungeonInfo) do
    local band = QR.dungeonLevels[info.name]
    local minL, maxL = band[1], band[2]
    local logQuests = byDungeon[area] or {}
    local fits = level >= minL - 1 and level <= maxL + 2
    local side, sideZone, sideFaction = EntranceSide(info)
    if side ~= "city" and (#logQuests > 0 or fits) then
      local avail, locked, other = {}, {}, {}
      if fits then avail, locked, other = DungeonQuests(area, level, inLog, st.player) end
      local gd = fits and QR.GSDungeon and QR.GSDungeon(info.name, area) or nil
      if #logQuests > 0 or #avail > 0 or gd then
        local r = { name = info.name, area = area, minL = minL, maxL = maxL, log = logQuests, avail = avail, reasons = {},
          locked = locked, other = other }
        if side == "enemy" then r.enemyZone, r.entranceZone = sideFaction, sideZone end

        -- What it holds for you, in levels: the XP of its quests (yours and the ones you can pick
        -- up now), as levels from where you are. Hard ones count too: how hard is too hard is yours
        -- to judge. Not "is it worth the wait": a dungeon makes sense when it fits you (Sam, 5 Dec).
        local xp, graySoon, grayNow, nQuests = 0, 0, 0, 0
        for _, q in ipairs(logQuests) do
          local color = (q.level and q.level > 0) and QR.Difficulty(q.level, level) or "yellow"
          if color == "gray" then
            grayNow = grayNow + 1
          else
            nQuests = nQuests + 1
            xp = xp + (q.id and QR.QuestXPOr(q.id, level, q.level) or 0)
            if q.level and QR.Difficulty(q.level, level + 1) == "gray" then graySoon = graySoon + 1 end
          end
        end
        for _, a in ipairs(avail) do
          if not a.notYet then
            nQuests = nQuests + 1
            xp = xp + QR.QuestXPOr(a.id, level, a.level)
          end
        end
        -- kill XP: measured on an earlier visit near your level (XP.lua), else unknown ("+ kill xp")
        local killLevels = QR.DungeonKillLevels and QR.DungeonKillLevels(info.name, level)
        local reach = LevelsFrom(xp)
        local worth = reach - startAt
        if killLevels then worth, reach = worth + killLevels, reach + killLevels end
        r.nQuests, r.killsMeasured = nQuests, killLevels ~= nil
        local guildies, guildNames = GuildmatesInRange(minL, maxL)
        local spel = QR.SpelunkerNeed and QR.SpelunkerNeed(info.name)
        if spel then r.spelunker = spel end
        -- (score: for ordering only, in levels; gear, Legacy and the Group style add a little)
        local score = worth + (gd and 0.3 or 0) + ((spel and QR.LegacyLeveling and QR.LegacyLeveling()) and 0.3 or 0)
          + ((QR.Opt and QR.Opt("routeStyle") == "group" and worth > 0) and 0.3 or 0)
        r.score, r.guildies, r.graySoon, r.value, r.worth, r.reach = score, guildies, graySoon, worth, worth, reach

        if level < minL - 1 then
          r.level = "wait"
          r.advice = "Below its range: from level " .. (minL - 1) .. "."
        elseif level > maxL + 2 then
          r.level = "outgrown"
          r.advice = "Past its range" .. (#logQuests > 0 and ": its quests give little XP now." or ".")
        else
          -- How well it fits you now: a good fit holds most of a level for you (half of one when
          -- your quests where you're leveling are mostly hard); it fits when there's something for
          -- you there (quests or gear); otherwise little.
          if worth >= 0.75 or (hardHere and worth >= 0.4) then r.level = "high"
          elseif worth >= 0.2 or gd then r.level = "medium"
          else r.level = "low" end
          -- Recommended: quests worth half a level or more, a third when your quests where you're
          -- leveling are mostly hard (that's when a dungeon makes sense). Any number of dungeons.
          r.recommended = (worth >= 0.5 or (hardHere and worth >= 0.33)) or nil
          -- Deep in the other faction's land isn't a sensible trip, whatever it holds (Sam, 5 Dec).
          if r.enemyZone then r.recommended = nil end
          -- already in a group, or plenty of guildies around: the chance is there now
          if worth >= 0.2 and ((grouped and groupSize >= 3) or guildies >= 4) then
            if r.level == "low" then r.level = "medium" elseif r.level == "medium" then r.level = "high" end
          end
          if nQuests > 0 and worth >= 0.05 then
            r.advice = string.format("Its %d quest%s%s: about %.1f level%s for you (%.1f to %.1f).", nQuests, nQuests == 1 and "" or "s",
              killLevels and " and kills" or "", worth, (worth >= 0.95 and worth < 1.05) and "" or "s", startAt, reach)
            if hardHere and hereName and worth >= 0.4 then
              r.advice = r.advice .. " Your quests in " .. hereName .. " are mostly hard: this levels you into them."
            end
          elseif gd then
            r.advice = "Few quests for you there; gear is the reason to go."
          else
            r.advice = "Little there for you now."
          end
        end

        if #logQuests > 0 then
          r.reasons[#r.reasons + 1] = #logQuests .. " quest" .. (#logQuests == 1 and "" or "s") .. " for it in your log"
        end
        if gd then
          r.reasons[#r.reasons + 1] = "gear upgrades for " .. gd.slots .. " slot" .. (gd.slots == 1 and "" or "s") ..
            (gd.bestPct and (gd.bestPct > QR.gsRules.wordsAbovePct and " (some far better than what you wear)"
              or string.format(" (best +%d%%)", math.floor(gd.bestPct + 0.5))) or "") ..
            (#gd.bosses > 0 and (": " .. table.concat(gd.bosses, ", ")) or "") .. ", by GearScout"
          r.gear = gd
        end
        local ready, later = 0, 0
        for _, a in ipairs(avail) do
          if a.notYet then later = later + 1 elseif a.color ~= "red" then ready = ready + 1 end
        end
        if ready > 0 then
          r.reasons[#r.reasons + 1] = ready .. " quest" .. (ready == 1 and "" or "s") .. " you can pick up" .. (later > 0 and (" (" .. later .. " more at the next level)") or "")
        end
        if grayNow > 0 then
          r.reasons[#r.reasons + 1] = grayNow .. " of your quests for it " .. (grayNow == 1 and "is" or "are") .. " already gray (little XP)"
        end
        if graySoon > 0 then
          r.reasons[#r.reasons + 1] = graySoon .. " of your quests for it go gray at your next level, so sooner is better"
        end
        if grouped then
          r.reasons[#r.reasons + 1] = "you're already in a group of " .. groupSize
        end
        if guildies > 0 then
          local shown = {}
          for k = 1, math.min(#guildNames, 4) do shown[k] = guildNames[k] end
          local list = table.concat(shown, ", ") .. (#guildNames > 4 and (" +" .. (#guildNames - 4) .. " more") or "")
          r.reasons[#r.reasons + 1] = guildies .. " guild member" .. (guildies == 1 and "" or "s") .. " online near its level: " .. list
        end
        if gearVerdict and gearVerdict.level == "high" and r.level ~= "wait" and r.level ~= "outgrown" then
          r.reasons[#r.reasons + 1] = "your gear needs work, and dungeon drops would help"
        end

        if info.entrance then
          local ui = QR.UiMapForArea and QR.UiMapForArea(info.entrance.area)
          if ui then r.entrance = { uiMap = ui, zx = info.entrance.zx, zy = info.entrance.zy, label = info.name .. " entrance" } end
        end
        results[#results + 1] = r
      end
    end
  end

  table.sort(results, function(a, b)
    -- dungeons in your own faction's land first
    if (a.enemyZone ~= nil) ~= (b.enemyZone ~= nil) then return b.enemyZone ~= nil end
    local oa, ob = ORDER[a.level] or 9, ORDER[b.level] or 9
    if oa ~= ob then return oa < ob end
    return (a.score or 0) > (b.score or 0)
  end)
  return results, questIndex ~= nil
end

------------------------------------------------------------------------------------------
-- Dungeon Run, the fourth route style. The route becomes one dungeon's quests to pick up, then
-- its entrance. Your usual style comes back once you've been inside and come back out, or when
-- you pick another style. Still only suggestions: you walk there, you form the group.
------------------------------------------------------------------------------------------

local function RunDB()
  QuestRouteCharDB = QuestRouteCharDB or {}
  return QuestRouteCharDB
end

-- The run's target, but only while Dungeon Run is the style.
function QR.DungeonRun()
  if (QR.Opt and QR.Opt("routeStyle")) ~= "dungeon" then return nil end
  return RunDB().dungeonRun
end

QR.styleNames = { efficient = "Standard", chill = "Chill", group = "Group", dungeon = "Dungeon Run", explore = "Explore",
  legacy = "Legacy leveling" }

-- A dungeon's tag: the fact, not a verdict (Sam, 5 Dec: "fits" was still Headway's judgment; the
-- question a player asks is whether it's worth their time, and the levels answer it).
function QR.DungeonTag(d)
  if d.level == "wait" then return "FROM LEVEL " .. (d.minL - 1) end
  if d.level == "outgrown" then return "PAST ITS RANGE" end
  if d.worth and d.worth >= 0.05 then return string.format("+%.1f LEVEL%s", d.worth, (d.worth >= 0.95 and d.worth < 1.05) and "" or "S") end
  if d.gear then return "GEAR ONLY" end
  return "NOTHING FOR YOU"
end

-- A dungeon's facts as tags (Sam, 5 Dec: "facts at a glance", like the route styles' buttons):
-- { icon, text, tip }. Quests, levels (with "+ kill xp" until kill XP is measured there), gear
-- upgrades, Legacy. Out of range or empty: one tag that says so.
function QR.DungeonTags(d)
  if d.level == "wait" then return { { icon = "trend", text = "From level " .. (d.minL - 1) } } end
  if d.level == "outgrown" then return { { icon = "trend", text = "Past its range" } } end
  local tags = {}
  local n = d.nQuests or 0
  if n > 0 then tags[#tags + 1] = { icon = "log", text = n .. " quest" .. (n == 1 and "" or "s") } end
  if d.worth and d.worth >= 0.05 then
    tags[#tags + 1] = { icon = "trend", text = string.format("+%.1f level%s", d.worth, (d.worth >= 0.95 and d.worth < 1.05) and "" or "s") ..
      (d.killsMeasured and "" or " + kill xp"),
      tip = d.killsMeasured and "Its quests and kills, as measured on your last visit near this level"
        or "Its quests. Kill XP isn't counted until Headway has measured it on a visit" }
  end
  if d.gear and d.gear.slots and d.gear.slots > 0 then
    tags[#tags + 1] = { icon = "helmet", text = d.gear.slots .. " gear upgrade" .. (d.gear.slots == 1 and "" or "s") }
  end
  -- (asked now, not from the analysis: Legacy data can still be loading when that runs)
  local spel = d.spelunker or (QR.SpelunkerNeed and QR.SpelunkerNeed(d.name))
  if spel then tags[#tags + 1] = { icon = "star", text = "Legacy", tip = spel .. ": this dungeon counts" } end
  if #tags == 0 then tags[1] = { icon = "dot", text = "Nothing for you here" } end
  if d.enemyZone then
    tags[#tags + 1] = { icon = "swords", text = d.enemyZone .. " zone", warn = true,
      tip = "Its entrance is in " .. (d.entranceZone or "the other faction's land") }
  end
  return tags
end

-- A dungeon's tooltip: a few facts, label and value (Sam, 5 Dec: no quest list, no guild, no
-- sentences). Lines: the title, "" for a gap, { left, right } for a fact.
function QR.DungeonTipLines(d)
  local lines = { d.name .. "  " .. d.minL .. "-" .. d.maxL, "" }
  if d.enemyZone then
    lines[#lines + 1] = { left = "Entrance", right = (d.entranceZone or "?") .. " (" .. d.enemyZone .. ")" }
  end
  if d.level == "wait" then lines[#lines + 1] = { left = "Level", right = "from " .. (d.minL - 1) } return lines end
  if d.level == "outgrown" then lines[#lines + 1] = { left = "Level", right = "past its range" } return lines end
  if (d.nQuests or 0) > 0 then lines[#lines + 1] = { left = "Quests", right = tostring(d.nQuests) } end
  if d.worth and d.worth >= 0.05 and d.reach then
    lines[#lines + 1] = { left = "Levels", right = string.format("%.1f to %.1f  (+%.1f%s)", d.reach - d.worth, d.reach, d.worth,
      d.killsMeasured and "" or " + kill xp") }
  end
  if d.gear and d.gear.slots and d.gear.slots > 0 then
    lines[#lines + 1] = { left = "Gear", right = d.gear.slots .. " upgrade" .. (d.gear.slots == 1 and "" or "s") }
  end
  local spel = d.spelunker or (QR.SpelunkerNeed and QR.SpelunkerNeed(d.name))
  if spel then lines[#lines + 1] = { left = "Legacy", right = spel } end
  if #lines == 2 then lines[#lines + 1] = { left = "Nothing for you here", right = "" } end
  return lines
end

-- The dungeon a Dungeon Run heads for when you don't name one: the one with the most for you
-- (high or medium inside), else any in your range that has quests for you.
function QR.DungeonRunPick(dungeons)
  for _, d in ipairs(dungeons or {}) do
    if d.level == "high" or d.level == "medium" then return d end
  end
  for _, d in ipairs(dungeons or {}) do
    if d.level == "low" and ((d.log and #d.log > 0) or (d.avail and #d.avail > 0)) then return d end
  end
  return nil
end

local function RunRefresh()
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.styleButton and QR.styleButton.Update then pcall(QR.styleButton.Update) end
  if QR.Refresh then QR.Refresh() end
end

-- Every change of route style goes through here (title bar, Options, session picker, the
-- Dungeons card). For "dungeon", `d` names the dungeon; without it the best one is picked.
-- Returns false if Dungeon Run had no dungeon to go to.
function QR.SetRouteStyle(style, d, quiet)
  local cur = (QR.Opt and QR.Opt("routeStyle")) or "efficient"
  if style == "dungeon" then
    if not d and not quiet and QR.ShowDungeonPicker then
      QR.ShowDungeonPicker(QR.last) -- you choose; picking one starts the run
      return false
    end
    d = d or QR.DungeonRunPick(QR.last and QR.last.dungeons)
    if not d then
      if not quiet then print("|cff40ff40Headway:|r no dungeon in your level range has quests for you right now.") end
      return false
    end
    local e = d.entrance
    local prev = (cur ~= "dungeon" and cur) or (RunDB().dungeonRun and RunDB().dungeonRun.prev) or "efficient"
    RunDB().dungeonRun = { name = d.name, minL = d.minL, maxL = d.maxL, prev = prev,
      entrance = e and { uiMap = e.uiMap, zx = e.zx, zy = e.zy } or nil }
    QR.SetOpt("routeStyle", "dungeon")
  elseif style == "explore" then
    -- d: the zone to explore (a name). Without one (and not quiet), you choose from the list.
    if type(d) ~= "string" and not quiet and QR.ShowExplorePicker then
      QR.ShowExplorePicker(QR.last)
      return false
    end
    local prevRun = RunDB().exploreRun
    local prev = (cur ~= "explore" and cur ~= "dungeon" and cur) or (prevRun and prevRun.prev) or "efficient"
    RunDB().dungeonRun = nil
    RunDB().exploreRun = { prev = prev, zone = type(d) == "string" and d or nil }
    QR.SetOpt("routeStyle", "explore")
  else
    RunDB().dungeonRun = nil
    RunDB().exploreRun = nil
    QR.SetOpt("routeStyle", style)
  end
  if not quiet then RunRefresh() end
  return true
end

-- reason: "done" (came back out) or "cancel" (clicked End). Goes back to the style you had.
function QR.EndDungeonRun(reason)
  local run = RunDB().dungeonRun
  local prev = (run and run.prev) or "efficient"
  if prev == "dungeon" then prev = "efficient" end
  RunDB().dungeonRun = nil
  if (QR.Opt and QR.Opt("routeStyle")) == "dungeon" then QR.SetOpt("routeStyle", prev) end
  if reason == "done" and QR.ShowToast then
    QR.ShowToast("Welcome back", "Back to " .. (QR.styleNames[prev] or "Standard") .. " questing.", "check", QR.Theme.gold, "stop")
  end
  RunRefresh()
end

local function Bare(name) return (tostring(name or ""):lower():gsub("^the ", "")) end

-- From the instance check: going in marks the run, coming back out ends it.
function QR.DungeonRunInstance(instanceName)
  local run = QR.DungeonRun()
  if not run then return end
  if instanceName then
    if Bare(instanceName) == Bare(run.name) then run.entered = true end
  elseif run.entered then
    QR.EndDungeonRun("done")
  end
end

-- Add or take off a chain (by the dungeon quest it unlocks). Short chains near you are on by
-- default; this remembers your choice either way.
function QR.SetDungeonChain(qid, on)
  local run = RunDB().dungeonRun
  if not run then return end
  run.chains = run.chains or {}
  run.chains[qid] = on and true or false
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

-- Is this chain on the run? Your choice if you made one, else on when it's short and its next
-- step is near you or the entrance.
local function ChainOn(run, l, p, entrance)
  local c = run.chains and run.chains[l.id]
  if c ~= nil then return c end
  local rules = QR.dungeonRules
  if l.left > rules.chainAuto then return false end
  if l.step.inLog then return true end
  local s0 = l.step.starter
  if not (s0 and s0.x) then return false end
  for _, at in ipairs({ p, entrance }) do
    local d = at and at.x and QR.Dist(at, s0)
    if d and d <= rules.chainNear then return true end
  end
  return false
end

-- Every stop of your questing route (route, out of the way, other zones), to find a quest's work.
local function AllStops(r)
  local out = {}
  for _, list in ipairs({ r.stops or {}, r.outOfWay or {}, r.otherZones or {} }) do
    for _, s in ipairs(list) do out[#out + 1] = s end
  end
  return out
end

-- The stops where quest `qid` (in your log) has something to do, copied with only its items.
local function StopsFor(all, qid, mark)
  local out = {}
  for _, s in ipairs(all) do
    local mine = {}
    for _, it in ipairs(s.items or {}) do if it.q and it.q.id == qid then mine[#mine + 1] = it end end
    if #mine > 0 then
      local c = { cont = s.cont, x = s.x, y = s.y, uiMap = s.uiMap, zx = s.zx, zy = s.zy,
        label = s.label, items = mine, value = 1, area = s.area }
      for k, v in pairs(mark) do c[k] = v end
      out[#out + 1] = c
    end
  end
  return out
end

-- Called from QR.Compute: swaps the route's stops for the run's, if a run is on.
function QR.ApplyDungeonRun(r, st, dungeons)
  if (QR.Opt and QR.Opt("routeStyle")) ~= "dungeon" then return false end
  local run = RunDB().dungeonRun
  if not run then
    -- Dungeon Run without a target (say, set from an old saved setting): pick one now
    local d = QR.DungeonRunPick(dungeons)
    if not d then return false end
    QR.SetRouteStyle("dungeon", d, true)
    run = RunDB().dungeonRun
  end
  local d
  for _, x in ipairs(dungeons or {}) do if x.name == run.name then d = x break end end
  local entrance = (d and d.entrance) or run.entrance
  local p = st and st.player
  local rules = QR.dungeonRules

  local finish
  if entrance and entrance.uiMap and QR.ToWorld then
    local cont, x, y = QR.ToWorld(entrance.uiMap, entrance.zx / 100, entrance.zy / 100)
    if cont then
      finish = { kind = "dungeon", cont = cont, x = x, y = y, uiMap = entrance.uiMap,
        zx = entrance.zx, zy = entrance.zy, label = run.name, items = {}, value = 1 }
    end
  end

  local all = AllStops(r)
  local stops = {}        -- everything to do before the entrance; ordered below
  local used = {}         -- quest IDs already on the run
  local pickups, prep = 0, 0
  local function pickupStop(s0, q, mark)
    local stop
    for _, s in ipairs(stops) do
      if s.pickupStop and s.cont == s0.cont and QR.Dist(s, s0) and QR.Dist(s, s0) <= 30 then stop = s break end
    end
    if not stop then
      stop = { cont = s0.cont, x = s0.x, y = s0.y, uiMap = s0.uiMap, zx = s0.zx, zy = s0.zy, label = s0.name,
        items = {}, value = 1, dungeonPrep = true, pickupStop = true }
      stops[#stops + 1] = stop
    end
    for k, v in pairs(mark or {}) do stop[k] = v end
    stop.items[#stop.items + 1] = { q = q, value = 1 }
  end

  -- 1. Chains on the run: each one's next step. Finish it and the next step takes over.
  local chainsOn = {}
  for _, l in ipairs(d and d.locked or {}) do
    local on = ChainOn(run, l, p, finish)
    l.on = on
    if on then
      chainsOn[#chainsOn + 1] = l
      local step = l.step
      if step.inLog then
        for _, c in ipairs(StopsFor(all, step.id, { dungeonChain = l.id })) do stops[#stops + 1] = c end
        used[step.id] = true
      elseif step.starter and step.starter.x and not used[step.id] then
        local s0 = step.starter
        pickupStop(s0, { id = step.id, title = step.name, level = QR.dbGet("Quest", step.id, "questLevel"),
          complete = false, objectives = {}, pickup = true, npc = s0.name, bucket = "pickup" }, { dungeonChain = l.id })
        used[step.id] = true
      end
    end
  end

  -- 2. Its quests you can pick up now, one stop per quest giver (or object, or drop).
  local inside, leftOut = {}, {}
  for _, a in ipairs(d and d.avail or {}) do
    local s0 = a.starter
    if used[a.id] then
      -- (already on the run as a chain step)
    elseif a.notYet then
      leftOut[#leftOut + 1] = { id = a.id, title = a.title, level = a.level, color = a.color, why = "at your next level" }
    elseif a.color == "red" then
      leftOut[#leftOut + 1] = { id = a.id, title = a.title, level = a.level, color = a.color, why = "too hard for now" }
    elseif s0 and s0.inside then
      inside[#inside + 1] = a
    elseif s0 and s0.x then
      pickupStop(s0, { id = a.id, title = a.title, level = a.level, complete = false, objectives = {}, pickup = true,
        color = a.color, npc = s0.name, bucket = "pickup" })
      used[a.id] = true
      pickups = pickups + 1
    else
      leftOut[#leftOut + 1] = { id = a.id, title = a.title, level = a.level, color = a.color,
        why = s0 and "no location for " .. (s0.name or "its giver") .. " yet" or "Questie doesn't say who gives it" }
    end
  end

  -- 3. Quests for it in your log with work outside: done on the way, when most of their known
  -- spots are outside (mobs that live mostly inside are left for the run itself).
  for _, q in ipairs(d and d.log or {}) do
    if q.id and not q.complete and not used[q.id] and QR.QuestPoints then
      local pts = QR.QuestPoints(q)
      local out, nIn = {}, 0
      for _, pt in ipairs(pts or {}) do
        if insideArea and insideArea[pt.area] then nIn = nIn + 1 elseif pt.x then out[#out + 1] = pt end
      end
      if #out > 0 and #out >= rules.prepShare * (#out + nIn) then
        local spot = QR.PickSpot(out, p)
        if spot and spot.x then
          stops[#stops + 1] = { cont = spot.cont, x = spot.x, y = spot.y, uiMap = spot.uiMap, zx = spot.zx, zy = spot.zy,
            label = q.npc or q.title, items = { { q = q, value = 1, area = out } }, value = 1, dungeonPrep = true, prepWork = true }
          used[q.id] = true
          prep = prep + 1
        end
      end
    end
  end

  -- Chains you can add, and the rest, for the "not on the run" list.
  for _, o in ipairs(d and d.other or {}) do leftOut[#leftOut + 1] = o end
  table.sort(leftOut, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.title < b.title end)

  -- Shortest way from you through every stop, ending at the entrance. There are only a few
  -- stops, so every order is tried (nearest-first beyond seven).
  local function D(a, b)
    if not (a and b and a.x and b.x) then return 0 end
    return QR.Dist(a, b) or 1e6 -- other continent: very far
  end
  local ordered = stops
  if #stops > 1 and p and p.x then
    if #stops <= 7 then
      local best, bestLen = nil, math.huge
      local taken, cur = {}, {}
      local function try(depth, len, last)
        if len >= bestLen then return end
        if depth > #stops then
          local total = len + (finish and D(last, finish) or 0)
          if total < bestLen then bestLen, best = total, { unpack(cur) } end
          return
        end
        for i, s in ipairs(stops) do
          if not taken[i] then
            taken[i], cur[depth] = true, s
            try(depth + 1, len + D(last, s), s)
            taken[i], cur[depth] = nil, nil
          end
        end
      end
      try(1, 0, p)
      ordered = best or stops
    else
      local left, at = { unpack(stops) }, p
      ordered = {}
      while #left > 0 do
        local bi, bd = 1, math.huge
        for i, s in ipairs(left) do local dd = D(at, s) if dd < bd then bi, bd = i, dd end end
        at = table.remove(left, bi)
        ordered[#ordered + 1] = at
      end
    end
  end
  if finish then ordered[#ordered + 1] = finish end

  local held = 0
  for _, s in ipairs(r.stops or {}) do if not s.kind then held = held + 1 end end
  r.questStops = r.stops -- your questing route, shown (waiting) in the Quest route card
  r.stops = ordered
  r.dungeonRun = { name = run.name, pickups = pickups, prep = prep, held = held, minL = run.minL, maxL = run.maxL,
    entered = run.entered, d = d, prev = run.prev, chainsOn = #chainsOn, inside = inside, leftOut = leftOut }
  return true
end
