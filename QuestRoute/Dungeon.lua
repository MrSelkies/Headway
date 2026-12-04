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
  pickupFactor = 0.6,   -- quests you still have to fetch count for this much of their value
  high = 4,             -- score for "worth forming a group now"
  medium = 2,           -- score for "join one if it's going"
  guildRange = 3,       -- guild members within this many levels of the dungeon band count
  maxListed = 5,        -- quests listed per dungeon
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
local function LoadDungeons()
  if dungeonInfo then return true end
  local z = ZoneDB()
  local list = z and z.private and z.private.dungeons
  if type(list) ~= "table" then return false end
  dungeonInfo, areaToDungeon = {}, {}
  for area, d in pairs(list) do
    local name = d[1]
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

local questIndex      -- [dungeonArea] = { questIds }
local indexing = false
function QR.DungeonIndexReady() return questIndex ~= nil end

function QR.BuildDungeonIndex(onDone)
  if questIndex or indexing then return end
  local L = rawget(_G, "LibQuestieDB")
  if not (L and L.Quest and L.Quest.GetAllIds and LoadDungeons()) then return end
  local saved = QR.SavedIndex("dungeonQuests")
  if saved then questIndex = saved; if onDone then onDone() end return end
  local ok, ids = pcall(L.Quest.GetAllIds)
  if not ok or type(ids) ~= "table" then return end
  indexing = true
  local idx, i, n = {}, 1, #ids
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
    end
    i = stop + 1
    if i <= n then
      C_Timer.After(0, step)
    else
      questIndex, indexing = idx, false
      QR.SaveIndex("dungeonQuests", idx)
      if onDone then onDone() end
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
-- Available (not yet picked up) quests
------------------------------------------------------------------------------------------

local function IsDoable(qid)
  local loader = rawget(_G, "QuestieLoader")
  if not loader then return false end
  local ok, qdb = pcall(loader.ImportModule, loader, "QuestieDB")
  if not (ok and qdb and qdb.IsDoable) then return false end
  local ok2, r = pcall(qdb.IsDoable, qid)
  return ok2 and r and true or false
end

local function Starter(qid)
  local sb = QR.dbGet("Quest", qid, "startedBy")
  if type(sb) ~= "table" then return nil end
  for _, npc in pairs(sb[1] or {}) do
    local raw = {}
    local name = QR.dbGet("Npc", npc, "name")
    QR.AddSpawnPoints(raw, QR.dbGet("Npc", npc, "spawns"), name)
    local pts = QR.Finalize(raw)
    if pts[1] then
      local p = pts[1]
      return { name = name, uiMap = p.uiMap, zx = p.zx, zy = p.zy, cont = p.cont, x = p.x, y = p.y }
    end
    return { name = name }
  end
  for _, ob in pairs(sb[2] or {}) do
    return { name = QR.dbGet("Object", ob, "name") }
  end
  for _, item in pairs(sb[3] or {}) do
    return { name = (QR.dbGet("Item", item, "name") or "an item") .. " (drops inside)", item = true }
  end
  return nil
end

local function AvailableQuests(area, level, inLog)
  local out = {}
  if not questIndex then return out end
  for _, qid in ipairs(questIndex[area] or {}) do
    if not inLog[qid] then
      local req = QR.dbGet("Quest", qid, "requiredLevel") or 0
      local maxL = QR.dbGet("Quest", qid, "requiredMaxLevel") or 0
      local qLevel = QR.dbGet("Quest", qid, "questLevel") or req
      if req <= level + 1 and (maxL == 0 or level <= maxL) and qLevel > 0 then
        local color = QR.Difficulty(qLevel, level)
        if color ~= "gray" and IsDoable(qid) then
          out[#out + 1] = {
            id = qid, title = QR.dbGet("Quest", qid, "name") or ("Quest " .. qid), level = qLevel,
            color = color, starter = Starter(qid), notYet = req > level,
          }
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.level < b.level end)
  return out
end

------------------------------------------------------------------------------------------
-- Quests locked behind a chain (DungeonJournal knows the chains)
------------------------------------------------------------------------------------------

local function Completed(qid)
  local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")
  if not f then return false end
  local ok, done = pcall(f, qid)
  return ok and done and true or false
end

-- DungeonJournal's list of the quests that unlock `qid`, in order, or nil.
function QR.DJChain(qid)
  local ns = rawget(_G, "ForeverDungeonJournal_NS")
  local chains = type(ns) == "table" and ns.QUEST_PREREQ_CHAINS
  local c = type(chains) == "table" and chains[qid]
  return type(c) == "table" and #c > 0 and c or nil
end
function QR.DJInstalled()
  local ns = rawget(_G, "ForeverDungeonJournal_NS")
  return type(ns) == "table" and type(ns.QUEST_PREREQ_CHAINS) == "table"
end

-- A dungeon's quests you can't pick up yet because a chain comes first: each with the chain's
-- next step for you (to pick up, or already in your log) and how many steps are left.
local function LockedQuests(area, level, inLog)
  local out = {}
  if not (questIndex and QR.DJInstalled()) then return out end
  for _, qid in ipairs(questIndex[area] or {}) do
    local chain = QR.DJChain(qid)
    if chain and not inLog[qid] and not Completed(qid) and not IsDoable(qid)
      and (not QR.QuestForMe or QR.QuestForMe(qid)) then
      local req = QR.dbGet("Quest", qid, "requiredLevel") or 0
      local qLevel = QR.dbGet("Quest", qid, "questLevel") or req
      if qLevel > 0 and req <= level + 3 and QR.Difficulty(qLevel, level) ~= "gray" then
        local left, step = 0, nil
        for _, c in ipairs(chain) do
          if c.id and c.id ~= qid and not c.itemStep and not c.startsInDungeon and not c.needsDungeon
            and not Completed(c.id) and (not QR.QuestForMe or QR.QuestForMe(c.id)) then
            left = left + 1
            if not step then
              step = { id = c.id, name = QR.dbGet("Quest", c.id, "name") or c.name or ("Quest " .. c.id),
                inLog = inLog[c.id] or false, doable = IsDoable(c.id) }
              if not step.inLog then step.starter = Starter(c.id) end
            end
          end
        end
        if step then
          out[#out + 1] = { id = qid, title = QR.dbGet("Quest", qid, "name") or ("Quest " .. qid), level = qLevel,
            color = QR.Difficulty(qLevel, level), step = step, left = left }
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.left < b.left end)
  return out
end

------------------------------------------------------------------------------------------
-- The verdict
------------------------------------------------------------------------------------------

local ORDER = { high = 1, medium = 2, low = 3, wait = 4, outgrown = 5 }

function QR.DungeonAnalysis(st, gearVerdict)
  local level = st.level
  local rules = QR.dungeonRules
  local results = {}
  if not LoadDungeons() then return results, true end -- no Questie dungeon data: nothing to wait for
  if not questIndex then QR.BuildDungeonIndex(function() if QR.RequestRefresh then QR.RequestRefresh() end end) end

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
    if #logQuests > 0 or fits then
      local avail = fits and AvailableQuests(area, level, inLog) or {}
      local gd = fits and QR.GSDungeon and QR.GSDungeon(info.name, area) or nil
      if #logQuests > 0 or #avail > 0 or gd then
        local r = { name = info.name, area = area, minL = minL, maxL = maxL, log = logQuests, avail = avail, reasons = {},
          locked = fits and LockedQuests(area, level, inLog) or {} }

        local value, graySoon, grayNow = 0, 0, 0
        for _, q in ipairs(logQuests) do
          local color = (q.level and q.level > 0) and QR.Difficulty(q.level, level) or "yellow"
          value = value + (QR.colorFactor[color] or 1)
          if color == "gray" then
            grayNow = grayNow + 1
          elseif q.level and QR.Difficulty(q.level, level + 1) == "gray" then
            graySoon = graySoon + 1
          end
        end
        for _, a in ipairs(avail) do
          if not a.notYet and a.color ~= "red" then value = value + rules.pickupFactor * (QR.colorFactor[a.color] or 1) end
        end

        -- Gear upgrades for you there (GearScout) make it worth more.
        local gearBonus = QR.GSDungeonBonus and QR.GSDungeonBonus(gd) or 0
        value = value + gearBonus
        local guildies, guildNames = GuildmatesInRange(minL, maxL)
        local score = value
        if graySoon > 0 then score = score + 1 end
        if gearVerdict and gearVerdict.level == "high" then score = score + 0.5 end
        if QR.Opt and QR.Opt("routeStyle") == "group" and value > 0 then score = score + 1 end
        local spel = QR.SpelunkerNeed and QR.SpelunkerNeed(info.name)
        if spel then
          r.spelunker = spel
          if QR.LegacyLeveling and QR.LegacyLeveling() then score = score + QR.legacyRules.spelunkerBonus end
        end
        r.score, r.guildies, r.graySoon, r.value = score, guildies, graySoon, value

        if level < minL - 1 then
          r.level = "wait"
          r.advice = "Too low for now: come back at level " .. (minL - 1) .. "."
        elseif level > maxL + 2 then
          r.level = "outgrown"
          r.advice = #logQuests > 0 and "You've outgrown it: abandon these, or do them only if friends are running it."
            or "You've outgrown it."
        else
          if score >= rules.high then r.level = "high"
          elseif score >= rules.medium then r.level = "medium"
          else r.level = "low" end
          -- Being grouped already, or having plenty of guildies around, makes it cheaper to do,
          -- but only if there's something worth doing there.
          if value >= 1 and ((grouped and groupSize >= 3) or guildies >= 4) then
            if r.level == "low" then r.level = "medium" elseif r.level == "medium" then r.level = "high" end
          end
          if r.level == "high" then
            r.advice = "A good option if you can get a group: plenty here for you. Questing on is fine too."
          elseif r.level == "medium" then
            r.advice = "Join a group if one is going (guild or group finder), but don't spend long waiting."
          elseif value < 0.5 and #logQuests == 0 then
            local readyN, laterN = 0, 0
            for _, a in ipairs(avail) do if a.notYet then laterN = laterN + 1 else readyN = readyN + 1 end end
            if gd then
              r.advice = "Only if a group invites you: there's gear for you, but few quests."
            elseif laterN > 0 and readyN == 0 then
              r.advice = "Nothing worth doing there yet: its quests are too high for you."
            else
              r.advice = "Not much left for you there: its quests are too easy now."
            end
          else
            r.advice = "Only if a group invites you; otherwise keep questing" ..
              (#logQuests > 0 and " and consider abandoning these." or ".")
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

-- The dungeon a Dungeon Run heads for when you don't name one: the best one rated GOOD or
-- MAYBE, else any in your range that has quests for you.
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

-- Called from QR.Compute: swaps the route's stops for the run's, if a run is on.
-- Add (or remove) a locked quest's chain to the Dungeon Run.
function QR.SetDungeonChain(qid, on)
  local run = RunDB().dungeonRun
  if not run then return end
  run.chains = run.chains or {}
  run.chains[qid] = on and true or nil
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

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

  -- Chains you chose to work through first (from DungeonJournal): each one's next step leads the
  -- run, in the order your questing route already does it. Finish it and the next step takes over.
  local chainStops, chainsShown = {}, {}
  local wanted = run.chains or {}
  for _, l in ipairs(d and d.locked or {}) do
    if wanted[l.id] then
      local step = l.step
      chainsShown[#chainsShown + 1] = l
      if step.inLog then
        for _, s in ipairs(r.stops or {}) do
          local mine = {}
          for _, it in ipairs(s.items or {}) do if it.q and it.q.id == step.id then mine[#mine + 1] = it end end
          if #mine > 0 then
            chainStops[#chainStops + 1] = { cont = s.cont, x = s.x, y = s.y, uiMap = s.uiMap, zx = s.zx, zy = s.zy,
              label = s.label, items = mine, value = 1, area = s.area, dungeonChain = l.id }
          end
        end
      elseif step.doable and step.starter and step.starter.x then
        local s0 = step.starter
        local q = { id = step.id, title = step.name, level = QR.dbGet("Quest", step.id, "questLevel"), complete = false,
          objectives = {}, pickup = true, npc = s0.name, bucket = "pickup" }
        chainStops[#chainStops + 1] = { cont = s0.cont, x = s0.x, y = s0.y, uiMap = s0.uiMap, zx = s0.zx, zy = s0.zy,
          label = s0.name, items = { { q = q, value = 1 } }, value = 1, dungeonChain = l.id }
      end
    end
  end

  -- quests for it you can pick up now, one stop per quest giver
  local stops = {}
  local pickups = 0
  for _, a in ipairs(d and d.avail or {}) do
    local s0 = a.starter
    if not a.notYet and a.color ~= "red" and s0 and s0.x then
      local stop
      for _, s in ipairs(stops) do
        if s.cont == s0.cont and QR.Dist(s, s0) and QR.Dist(s, s0) <= 30 then stop = s break end
      end
      if not stop then
        stop = { cont = s0.cont, x = s0.x, y = s0.y, uiMap = s0.uiMap, zx = s0.zx, zy = s0.zy, label = s0.name,
          items = {}, value = 1, dungeonPrep = true }
        stops[#stops + 1] = stop
      end
      local q = { id = a.id, title = a.title, level = a.level, complete = false, objectives = {}, pickup = true,
        color = a.color, npc = s0.name, bucket = "pickup" }
      stop.items[#stop.items + 1] = { q = q, value = 1 }
      pickups = pickups + 1
    end
  end
  local finish
  if entrance and entrance.uiMap and QR.ToWorld then
    local cont, x, y = QR.ToWorld(entrance.uiMap, entrance.zx / 100, entrance.zy / 100)
    if cont then
      finish = { kind = "dungeon", cont = cont, x = x, y = y, uiMap = entrance.uiMap,
        zx = entrance.zx, zy = entrance.zy, label = run.name, items = {}, value = 1 }
    end
  end

  -- Shortest way from you through the quest givers, ending at the entrance. There are only a
  -- few givers, so every order is tried (nearest-first beyond seven).
  local p = st and st.player
  local function D(a, b)
    if not (a and b and a.x and b.x) then return 0 end
    return QR.Dist(a, b) or 1e6 -- other continent: very far
  end
  local ordered = stops
  if #stops > 1 and p and p.x then
    if #stops <= 7 then
      local best, bestLen = nil, math.huge
      local used, cur = {}, {}
      local function try(depth, len, last)
        if len >= bestLen then return end
        if depth > #stops then
          local total = len + (finish and D(last, finish) or 0)
          if total < bestLen then bestLen, best = total, { unpack(cur) } end
          return
        end
        for i, s in ipairs(stops) do
          if not used[i] then
            used[i], cur[depth] = true, s
            try(depth + 1, len + D(last, s), s)
            used[i], cur[depth] = nil, nil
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
  if #chainStops > 0 then
    for i = #chainStops, 1, -1 do table.insert(ordered, 1, chainStops[i]) end
  end

  local held = 0
  for _, s in ipairs(r.stops or {}) do if not s.kind then held = held + 1 end end
  r.questStops = r.stops -- your questing route, shown (waiting) in the Quest route card
  r.stops = ordered
  r.dungeonRun = { name = run.name, pickups = pickups, held = held, minL = run.minL, maxL = run.maxL,
    entered = run.entered, d = d, prev = run.prev, chains = wanted, chainStops = #chainStops }
  return true
end
