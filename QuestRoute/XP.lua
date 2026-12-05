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

local cache, cacheLevel = {}, nil
function QR.QuestXP(qid, level)
  if not qid then return nil end
  if cacheLevel ~= level then cache, cacheLevel = {}, level end
  if cache[qid] ~= nil then return cache[qid] or nil end
  local db = XPData()
  local row = db and db[qid]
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
  last = { level = level, xp = xp, max = UnitXPMax and UnitXPMax("player") or 1 }
  if not QR.sessionStart then QR.sessionStart = now end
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
