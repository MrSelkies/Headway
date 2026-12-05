-- Headway: XP. Real quest XP from Questie's data, and your leveling pace this session.

local _, ns = ...
local QR = ns.QR
local floor = math.floor

------------------------------------------------------------------------------------------
-- Quest XP (same formula Questie uses, without temporary buffs)
------------------------------------------------------------------------------------------

local xpDB
local function XPData()
  if xpDB ~= nil then return xpDB or nil end
  local L = rawget(_G, "LibQuestieDB")
  if L and L.Support and L.Support.Get then
    local ok, support = pcall(L.Support.Get, "QuestXP")
    if ok and type(support) == "table" and type(support.db) == "table" then
      xpDB = support.db
      return xpDB
    end
  end
  xpDB = false
  return nil
end

local function Adjust(xp, qLevel, charLevel)
  local mult = 2 * (qLevel - charLevel) + 20
  if mult < 1 then mult = 1 elseif mult > 10 then mult = 10 end
  xp = xp * mult / 10
  if xp <= 100 then xp = 5 * floor((xp + 2) / 5)
  elseif xp <= 500 then xp = 10 * floor((xp + 5) / 10)
  elseif xp <= 1000 then xp = 25 * floor((xp + 12) / 25)
  else xp = 50 * floor((xp + 25) / 50) end
  return floor(xp)
end

-- The game's own XP figure for a quest in your log, at your level now (exact, Forever's numbers).
local function LogRewardXP(qid)
  local f = rawget(_G, "GetQuestLogRewardXP")
  if not f then return nil end
  local ok, x = pcall(f, qid)
  return ok and type(x) == "number" and x > 0 and x or nil
end

local cache, cacheLevel = {}, nil
function QR.QuestXP(qid, level)
  if not qid then return nil end
  if cacheLevel ~= level then cache, cacheLevel = {}, level end
  if cache[qid] ~= nil then return cache[qid] or nil end
  -- In order of trust: the game's figure for a quest in your log (at your level now), Forever's
  -- dungeon quest XP (DungeonXP.lua: dungeon quests give about twice their Classic XP), then
  -- Questie's data (Forever traces where it has them, else Classic).
  if UnitLevel and level == UnitLevel("player") then
    local x = LogRewardXP(qid)
    if x then cache[qid] = x; return x end
  end
  local db = XPData()
  local row = (QR.dungeonQuestXP and QR.dungeonQuestXP[qid]) or (db and db[qid])
  local value = false
  if row and row[1] and row[2] and row[1] > 0 and row[2] > 0 then
    local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    value = level >= maxLevel and 0 or Adjust(row[2], row[1], level)
  end
  cache[qid] = value
  return value or nil
end

-- A quest's XP for you at `level`, or an estimate when Questie has no figure for it: about 1/11
-- of a level of its own level (Classic's quests run about 10-12 to a level), scaled the way the game scales quest XP by level difference.
function QR.QuestXPOr(qid, level, qLevel)
  local x = QR.QuestXP(qid, level)
  if x then return x end
  qLevel = qLevel or (qid and QR.dbGet and QR.dbGet("Quest", qid, "questLevel"))
  if not (qLevel and qLevel > 0) then return 0 end
  local need = (QR.xpToLevel and QR.xpToLevel[qLevel]) or qLevel * 1000
  return Adjust(need / 11, qLevel, level)
end

function QR.FormatNumber(n)
  n = floor(n + 0.5)
  local s = tostring(n)
  while true do
    local k
    s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    if k == 0 then break end
  end
  return s
end

------------------------------------------------------------------------------------------
-- Pace: XP gained per hour over the last hour of play
------------------------------------------------------------------------------------------

local last -- { level, xp }
local samples = {} -- { time, gained }

function QR.OnXPUpdate()
  local level = UnitLevel and UnitLevel("player") or 1
  local xp = UnitXP and UnitXP("player") or 0
  local now = GetTime and GetTime() or 0
  if last then
    local gained
    if level == last.level then
      gained = xp - last.xp
    elseif level == last.level + 1 then
      gained = (last.max - last.xp) + xp
    end
    if gained and gained > 0 then
      samples[#samples + 1] = { now, gained }
      QR.sessionXP = (QR.sessionXP or 0) + gained
    end
  end
  if last and QR.NoteDungeonXP then QR.NoteDungeonXP(level == last.level and (xp - last.xp) or (level == last.level + 1 and ((last.max - last.xp) + xp)) or 0, last.max) end
  last = { level = level, xp = xp, max = UnitXPMax and UnitXPMax("player") or 1 }
  if not QR.sessionStart then QR.sessionStart = now end
end

------------------------------------------------------------------------------------------
-- Kill XP in dungeons, measured: XP gained inside a dungeon, less its quest turn-ins, is what
-- killing its mobs gave you. Kept per dungeon (account-wide), the best visit, as a share of a
-- level at the level you were. Forever changed dungeon kill XP twice; measuring beats guessing.
------------------------------------------------------------------------------------------

local turnedInXP = 0
local visit -- { name, xp, max, level }
function QR.OnQuestTurnedInXP(xpReward) turnedInXP = turnedInXP + (tonumber(xpReward) or 0) end

local function CurrentDungeon()
  if not GetInstanceInfo then return nil end
  local ok, name, kind = pcall(GetInstanceInfo)
  if ok and kind == "party" and name then return name end
  return nil
end

function QR.NoteDungeonXP(gained, max)
  local name = CurrentDungeon()
  if not name then visit, turnedInXP = nil, 0; return end
  local level = UnitLevel and UnitLevel("player") or 1
  if not visit or visit.name ~= name then visit = { name = name, xp = 0, level = level } end
  local kills = (gained or 0) - turnedInXP
  turnedInXP = 0
  if kills <= 0 then return end
  visit.xp = visit.xp + kills
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.dungeonKillXP = QuestRouteDB.dungeonKillXP or {}
  local levels = visit.xp / math.max(max or 1, 1)
  local had = QuestRouteDB.dungeonKillXP[name]
  if not had or levels > had.levels or math.abs(level - (had.level or level)) > 3 then
    QuestRouteDB.dungeonKillXP[name] = { levels = levels, level = visit.level }
  end
end

-- Kill XP of a dungeon run (by name), as levels, when measured near your level: your own
-- measurement first, then what players have measured (DungeonKillXP.lua), the nearest level.
function QR.DungeonKillLevels(name, level)
  local m = QuestRouteDB and QuestRouteDB.dungeonKillXP and QuestRouteDB.dungeonKillXP[name]
  if m and math.abs((m.level or 0) - level) <= 3 and m.levels and m.levels > 0.02 then return m.levels end
  local best, gap
  for _, e in ipairs(QR.dungeonKillXPShipped and QR.dungeonKillXPShipped[name] or {}) do
    local g = math.abs(e[1] - level)
    if g <= 3 and e[2] and e[2] > 0.02 and (not gap or g < gap) then best, gap = e[2], g end
  end
  return best
end

-- Your measurements as one line to send in (/hw killxp), for DungeonKillXP.lua.
function QR.KillXPLine()
  local parts = {}
  local names = {}
  for name in pairs(QuestRouteDB and QuestRouteDB.dungeonKillXP or {}) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local m = QuestRouteDB.dungeonKillXP[name]
    if m.levels and m.levels > 0.02 then parts[#parts + 1] = string.format("%s @%d %.2f", name, m.level or 0, m.levels) end
  end
  if #parts == 0 then return "Headway kill xp: nothing measured yet (run a dungeon with Headway on, then try again)" end
  return "Headway kill xp: " .. table.concat(parts, " | ")
end

function QR.Pace()
  local now = GetTime and GetTime() or 0
  local window = 3600
  while samples[1] and now - samples[1][1] > window do table.remove(samples, 1) end
  if not QR.sessionStart then return nil end
  local span = math.min(window, now - QR.sessionStart)
  if span < 300 then return nil end -- need five minutes of play first
  local total = 0
  for _, s in ipairs(samples) do total = total + s[2] end
  if total <= 0 then return nil end
  local perHour = total / span * 3600
  local xpMax = UnitXPMax and UnitXPMax("player") or 0
  local xp = UnitXP and UnitXP("player") or 0
  local toLevel = (xpMax - xp) / perHour * 3600
  return { perHour = perHour, toLevel = toLevel }
end
