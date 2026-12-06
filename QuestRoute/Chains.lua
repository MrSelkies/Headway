-- Headway: quest chains. Shows what finishing a quest unlocks, and values a quest by the
-- follow-ups it opens: the next quest in its chain (Questie's nextQuestInChain) and quests that
-- list it as a prerequisite (preQuestSingle / preQuestGroup), for your race and class only.

local _, ns = ...
local QR = ns.QR

QR.chainRules = {
  depth = 3,        -- how many steps down the chain to count
  maxQuests = 8,    -- at most this many follow-ups counted
  bonus = 0.25,     -- share of the follow-ups' value added to a quest's own
  bonusCap = 1.5,
}

local unlocks          -- prerequisite quest -> { quests that need it }
local building = false
local cache = {}

local function band(a, b)
  if bit and bit.band then return bit.band(a, b) end
  local r, p = 0, 1
  while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + p end
    a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
  end
  return r
end

local raceBit, classBit
local function ForMe(qid)
  if not raceBit then
    -- (not "UnitRace and UnitRace(...)": an `and` keeps only the first value, and the ID is the third)
    local raceID, classID
    if UnitRace then raceID = select(3, UnitRace("player")) end
    if UnitClass then classID = select(3, UnitClass("player")) end
    raceBit = raceID and 2 ^ (raceID - 1) or false
    classBit = classID and 2 ^ (classID - 1) or false
  end
  local rr = QR.dbGet("Quest", qid, "requiredRaces")
  if raceBit and type(rr) == "number" and rr > 0 and band(rr, raceBit) == 0 then return false end
  local rc = QR.dbGet("Quest", qid, "requiredClasses")
  if classBit and type(rc) == "number" and rc > 0 and band(rc, classBit) == 0 then return false end
  return true
end

-- Can this character get the quest at all? Race and class requirements, and a quest giver
-- who isn't hostile: many Alliance quests (and Horde ones) are marked only by who hands them out.
local myFaction
function QR.QuestForMe(qid)
  if not ForMe(qid) then return false end
  if myFaction == nil then
    local f = UnitFactionGroup and UnitFactionGroup("player")
    myFaction = f == "Alliance" and "A" or f == "Horde" and "H" or false
  end
  if not myFaction then return true end
  local sb = QR.dbGet("Quest", qid, "startedBy")
  if type(sb) ~= "table" then return true end
  local npcs, objs, items = sb[1], sb[2], sb[3]
  if (objs and next(objs)) or (items and next(items)) then return true end -- objects and items: anyone
  if not (npcs and next(npcs)) then return true end
  for _, npc in pairs(npcs) do
    local fr = QR.dbGet("Npc", npc, "friendlyToFaction")
    if fr == myFaction then return true end -- (QuestieDB: nil means hostile to both)
    if fr == "AH" then
      -- Friendly to both, but standing only in the other faction's towns: not for you. Questie
      -- has In Search of Thaelrid (Dawnwatcher Shaedlass, Darnassus) with no race requirement,
      -- so a Horde druid was offered it for Blackfathom Deeps (Sam, 5 Dec).
      local spawns = QR.dbGet("Npc", npc, "spawns")
      local any, allEnemy = false, true
      if type(spawns) == "table" then
        for area in pairs(spawns) do
          any = true
          if not QR.IsEnemyZone(area) then allEnemy = false break end
        end
      end
      if not (any and allEnemy) then return true end
    end
  end
  return false
end

function QR.IsEnemyZone(area)
  local e = QR.zoneFaction and QR.zoneFaction[area]
  if not (e and myFaction) then
    if myFaction == nil and UnitFactionGroup then
      local f = UnitFactionGroup("player")
      myFaction = f == "Alliance" and "A" or f == "Horde" and "H" or false
    end
    if not (e and myFaction) then return false end
  end
  local mine = e[myFaction] or 0
  local other = e[myFaction == "A" and "H" or "A"] or 0
  return other >= 5 and other > 3 * mine
end

local function Done(qid)
  local q = rawget(_G, "Questie") and Questie.db and Questie.db.char and Questie.db.char.complete
  return q and q[qid] or false
end

-- Build the prerequisite index in small chunks so it never stalls the game.
function QR.BuildChainIndex(onDone)
  if unlocks or building then return end
  local lib = rawget(_G, "LibQuestieDB")
  if not (lib and lib.Quest and lib.Quest.GetAllIds) then return end
  local saved = QR.SavedIndex("questChains")
  if saved and saved.unlocks then
    unlocks, QR.zoneFaction, cache = saved.unlocks, saved.zoneFaction or {}, {}
    if onDone then onDone() end
    return
  end
  local ok, ids = pcall(lib.Quest.GetAllIds)
  if not ok or type(ids) ~= "table" then return end
  building = true
  local list = {}
  for _, id in pairs(ids) do list[#list + 1] = id end
  local idx, map, zoneFac = 1, {}, {}
  -- A few milliseconds a frame (QR.indexBudgetMs), so logging in doesn't stutter.
  local function step()
    local clock = debugprofilestop or function() return 0 end
    local t0 = clock()
    local stop = idx - 1
    while stop < #list and clock() - t0 < QR.indexBudgetMs do
      stop = stop + 1
      local id = list[stop]
      local z = QR.dbGetRaw("Quest", id, "zoneOrSort")
      if type(z) == "number" and z > 0 then
        local sb = QR.dbGetRaw("Quest", id, "startedBy")
        local npc = type(sb) == "table" and sb[1] and sb[1][1]
        local fr = npc and QR.dbGetRaw("Npc", npc, "friendlyToFaction")
        if fr == "A" or fr == "H" then
          local e = zoneFac[z] or { A = 0, H = 0 }
          zoneFac[z] = e
          e[fr] = e[fr] + 1
        end
      end
      for _, key in ipairs({ "preQuestSingle", "preQuestGroup" }) do
        local pre = QR.dbGetRaw("Quest", id, key)
        if type(pre) == "table" then
          for _, p in pairs(pre) do
            p = math.abs(p)
            map[p] = map[p] or {}
            table.insert(map[p], id)
          end
        end
      end
    end
    idx = stop + 1
    if idx <= #list then
      C_Timer.After(0, step)
    else
      unlocks, building = map, false
      QR.zoneFaction = zoneFac
      QR.SaveIndex("questChains", { unlocks = map, zoneFaction = zoneFac })
      cache = {}
      if onDone then onDone() end
    end
  end
  step()
end

local function FollowUps(qid)
  local out, seen = {}, {}
  local nxt = QR.dbGet("Quest", qid, "nextQuestInChain")
  if type(nxt) == "number" and nxt > 0 then out[#out + 1] = nxt; seen[nxt] = true end
  for _, id in ipairs((unlocks and unlocks[qid]) or {}) do
    if not seen[id] then out[#out + 1] = id; seen[id] = true end
  end
  local keep = {}
  for _, id in ipairs(out) do
    if not Done(id) and ForMe(id) and QR.dbGet("Quest", id, "name") then keep[#keep + 1] = id end
  end
  return keep
end

-- What finishing `qid` leads to: the first follow-up, and the XP of up to `maxQuests`
-- follow-ups within `depth` steps.
function QR.QuestChain(qid, level)
  if not qid then return nil end
  local key = qid .. ":" .. (level or 0)
  if cache[key] ~= nil then return cache[key] or nil end
  local rules = QR.chainRules
  local total, count, first, list = 0, 0, nil, {}
  local seen = { [qid] = true }
  local frontier = { qid }
  for _ = 1, rules.depth do
    local nextFrontier = {}
    for _, id in ipairs(frontier) do
      for _, f in ipairs(FollowUps(id)) do
        if not seen[f] and count < rules.maxQuests then
          seen[f] = true
          count = count + 1
          local xp = QR.QuestXP and QR.QuestXP(f, level) or 0
          total = total + (xp or 0)
          list[#list + 1] = { id = f, name = QR.dbGet("Quest", f, "name"), level = QR.dbGet("Quest", f, "questLevel"), xp = xp }
          if not first then
            first = { id = f, name = QR.dbGet("Quest", f, "name"), level = QR.dbGet("Quest", f, "questLevel"), xp = xp }
          end
          nextFrontier[#nextFrontier + 1] = f
        end
      end
    end
    frontier = nextFrontier
    if #frontier == 0 then break end
  end
  local res = count > 0 and { first = first, count = count, total = total, list = list } or false
  cache[key] = res
  return res or nil
end

function QR.ChainBonus(q, st)
  local ch = QR.QuestChain(q.id, st.level)
  q.chain = ch
  if not (ch and ch.total > 0 and st.xpMax and st.xpMax > 0) then return 0 end
  local rules = QR.chainRules
  return math.min(rules.bonusCap, rules.bonus * ch.total / (st.xpMax * 0.05))
end

function QR.ClearChainCache() cache = {} end

------------------------------------------------------------------------------------------
-- "Do this first" (Sam, 5 Dec): one quest you chose goes to the front of the route, through its
-- chain, until the chain ends or you stop it. Kept across logins (it's your plan, not a skip).
-- QuestRouteCharDB.first = { id, title, root, step, ask }; ask: the chain's next step is much
-- harder (group, or well above your level), so it waits until you say to keep it first.
------------------------------------------------------------------------------------------

local function FirstDB()
  QuestRouteCharDB = QuestRouteCharDB or {}
  return QuestRouteCharDB
end

local function FirstRefresh()
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

-- The quest that's first now (nil while the chain's next step waits for your yes).
function QR.FirstQuest()
  local f = FirstDB().first
  if f and not f.ask then return f end
end
function QR.FirstQuestId() local f = QR.FirstQuest(); return f and f.id end
function QR.FirstState() return FirstDB().first end

function QR.SetFirst(id, title)
  local db = FirstDB()
  if id then
    title = title or QR.dbGet("Quest", id, "name") or ("Quest " .. id)
    db.first = { id = id, title = title, root = title, step = 1 }
    if QR.Unskip then pcall(QR.Unskip, id) end
    if QR.Unhide then pcall(QR.Unhide, id) end
  else
    db.first = nil
  end
  db.firstDone = nil
  FirstRefresh()
end

function QR.KeepFirst()
  local f = FirstDB().first
  if f then f.ask = nil end
  FirstRefresh()
end

-- A quest handed in: if it was first, its chain's next step is first now (or the chain is done).
function QR.OnFirstTurnedIn(id)
  local db = FirstDB()
  local f = db.first
  if not (f and id and f.id == id) then return end
  local nxt = FollowUps(id)[1]
  if not nxt then
    db.first, db.firstDone = nil, { title = f.root or f.title, at = GetTime and GetTime() or 0 }
    FirstRefresh()
    return
  end
  local level = UnitLevel and UnitLevel("player") or 1
  local qLevel = QR.dbGet("Quest", nxt, "questLevel")
  local req = QR.dbGet("Quest", nxt, "requiredLevel")
  local elite = QR.QuestIsElite and QR.QuestIsElite(nxt)
  local hard = elite or (qLevel and qLevel >= level + 4) or (req and req > level)
  db.first = { id = nxt, title = QR.dbGet("Quest", nxt, "name") or ("Quest " .. nxt), root = f.root or f.title,
    step = (f.step or 1) + 1, ask = hard and true or nil, level = qLevel, elite = elite or nil }
  FirstRefresh()
end

-- "Call of Fire done", said once for a minute after the chain ends.
function QR.FirstDoneNote()
  local d = FirstDB().firstDone
  if not d then return nil end
  if GetTime and d.at and GetTime() - d.at > 60 then FirstDB().firstDone = nil; return nil end
  return d.title
end
