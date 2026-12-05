-- Headway: learning quest locations from play. Some quests have no map data in Questie (they
-- are counted under What else as "no location yet"). When such a quest's progress goes up, the spot you're standing on is
-- remembered for it; when you turn one in, that spot is remembered as its turn-in. /hw mark saves
-- your spot by hand for the quest selected in your quest log. Learned spots are shared by all your
-- characters, and are only used where Questie has nothing.

local _, ns = ...
local QR = ns.QR

local MERGE_YARDS = 120
local MAX_POINTS = 8

local function Store()
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.learned = QuestRouteDB.learned or {}
  return QuestRouteDB.learned
end

local function Here()
  if IsInInstance and IsInInstance() then return nil end
  local p = QR.PlayerPosition and QR.PlayerPosition()
  if not (p and p.x and p.mapID and p.zx) then return nil end
  return { cont = p.cont, x = p.x, y = p.y, uiMap = p.mapID, zx = p.zx, zy = p.zy }
end

local function Dist(a, b)
  if a.cont ~= b.cont then return math.huge end
  local dx, dy = a.x - b.x, a.y - b.y
  return math.sqrt(dx * dx + dy * dy)
end

-- Add a spot to a list, merging it into a nearby one (a running average) when there is one.
local function AddPoint(list, p)
  for _, e in ipairs(list) do
    if Dist(e, p) <= MERGE_YARDS then
      local n = math.min(e.n or 1, 9)
      e.x, e.y = (e.x * n + p.x) / (n + 1), (e.y * n + p.y) / (n + 1)
      if e.uiMap == p.uiMap then e.zx, e.zy = (e.zx * n + p.zx) / (n + 1), (e.zy * n + p.zy) / (n + 1) end
      e.n = n + 1
      return
    end
  end
  if #list >= MAX_POINTS then
    table.sort(list, function(a, b) return (a.n or 1) > (b.n or 1) end)
    table.remove(list)
  end
  p.n = 1
  list[#list + 1] = p
end

function QR.LearnSpot(questID, turnin, manual)
  local here = Here()
  if not (questID and here) then return false end
  local db = Store()
  local e = db[questID] or {}
  db[questID] = e
  if turnin then
    e.turnin = here
  else
    e.points = e.points or {}
    AddPoint(e.points, here)
  end
  if manual then e.manual = true end
  if QR.locCache then QR.locCache[questID] = nil end
  return true
end

-- Learned spots for a quest as route points: objective spots while it's in progress,
-- the turn-in spot once it's complete.
function QR.LearnedPoints(questID, complete)
  local e = questID and QuestRouteDB and QuestRouteDB.learned and QuestRouteDB.learned[questID]
  if not e then return nil end
  local src = complete and (e.turnin and { e.turnin }) or (not complete and e.points)
  if not src or #src == 0 then return nil end
  local out = {}
  for _, p in ipairs(src) do
    out[#out + 1] = { cont = p.cont, x = p.x, y = p.y, uiMap = p.uiMap, zx = p.zx, zy = p.zy, label = "learned spot", learned = true }
  end
  return out
end

function QR.LearnedCount(questID)
  local e = questID and QuestRouteDB and QuestRouteDB.learned and QuestRouteDB.learned[questID]
  if not e then return 0 end
  return #(e.points or {}) + (e.turnin and 1 or 0)
end

-- Watch quest progress: a quest whose objective count went up gets your spot remembered,
-- if Questie has no locations for it.
local last = {}
local function Score(q)
  local s = 0
  for _, o in ipairs(q.objectives or {}) do
    local have = o.have
    if not have then have = tonumber((o.text or ""):match("(%d+)%s*/%s*%d+")) end
    s = s + (have or 0) + (o.finished and 1 or 0)
  end
  return s
end

function QR.OnQuestProgress()
  if not QR.ReadQuestLog then return end
  local ok, quests = pcall(QR.ReadQuestLog)
  if not ok or not quests then return end
  local seen = {}
  for _, q in ipairs(quests) do
    if q.id then
      seen[q.id] = true
      local sc = Score(q)
      local prev = last[q.id]
      if prev and sc > prev and not q.complete then
        local okP, pts, _, learnedOnly = pcall(QR.QuestPoints, q)
        if okP and (not pts or #pts == 0 or learnedOnly) then QR.LearnSpot(q.id, false) end
      end
      last[q.id] = sc
    end
  end
  for id in pairs(last) do if not seen[id] then last[id] = nil end end
end

-- Turned in: remember the spot if Questie doesn't know where this quest is handed in.
function QR.OnQuestTurnedIn(questID)
  if not questID then return end
  local fb = QR.dbGet and QR.dbGet("Quest", questID, "finishedBy")
  local known = type(fb) == "table" and ((fb[1] and next(fb[1])) or (fb[2] and next(fb[2])))
  if not known then QR.LearnSpot(questID, true) end
end

-- /hw mark [turnin]: save your spot for the quest selected in your quest log.
local function SelectedQuest()
  if C_QuestLog and C_QuestLog.GetSelectedQuest then
    local id = C_QuestLog.GetSelectedQuest()
    if id and id > 0 then return id end
  end
  if GetQuestLogSelection and GetQuestLogTitle then
    local idx = GetQuestLogSelection()
    if idx and idx > 0 then
      local title, _, _, isHeader, _, _, _, id = GetQuestLogTitle(idx)
      if not isHeader and id and id > 0 then return id, title end
    end
  end
end

function QR.MarkCommand(arg)
  local say = function(m) print("|cff40ff40Headway:|r " .. m) end
  local id = SelectedQuest()
  if not id then say("Select the quest in your quest log first, then type /hw mark (or /hw mark turnin).") return end
  local turnin = arg == "turnin"
  if QR.LearnSpot(id, turnin, true) then
    local name = QR.dbGet and QR.dbGet("Quest", id, "name") or ("quest " .. id)
    say("Saved this spot as " .. (turnin and "the turn-in" or "an objective spot") .. " for " .. name .. ".")
    if QR.ClearCache then QR.ClearCache() end
    if QR.RequestRefresh then QR.RequestRefresh() end
  else
    say("Can't read your position here (instances hide it).")
  end
end

------------------------------------------------------------------------------------------
-- Where NPCs really stand (4.0): a check every time you talk to one
------------------------------------------------------------------------------------------

-- When a quest window or a gossip window opens, you're standing next to that NPC. If Questie puts
-- them more than 30 yards from here (or nowhere), Headway keeps where you are for them, and pins
-- that from then on (QR.AddNpcPoints). A step's pin is either exact or says it has no spot; this is
-- how the exact ones stay exact when Questie's data is off. Shared by all your characters.
QR.npcSpotOff = 30

local function NpcStore()
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.npcSpots = QuestRouteDB.npcSpots or {}
  return QuestRouteDB.npcSpots
end

function QR.LearnedNpcSpot(npcId)
  local e = npcId and NpcStore()[npcId]
  if e and e.uiMap and e.zx then return e end
  return nil
end

-- The NPC you're talking to: its id from its GUID ("Creature-0-...-<id>-...").
local function TalkingTo()
  if not UnitGUID then return nil end
  local guid = UnitGUID("npc")
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind ~= "Creature" then return nil end
  return tonumber(id)
end

function QR.CheckNpcSpot(npcId, here)
  npcId = npcId or TalkingTo()
  here = here or Here()
  if not (npcId and here) then return false end
  local spawns = QR.dbGet and QR.dbGet("Npc", npcId, "spawns")
  local pts = {}
  if QR.AddSpawnPoints and type(spawns) == "table" then QR.AddSpawnPoints(pts, spawns, "?") end
  if QR.Finalize then pts = QR.Finalize(pts) end
  local best
  for _, p in ipairs(pts) do
    if p.x and p.cont == here.cont then
      local d = Dist(p, here)
      if not best or d < best then best = d end
    end
  end
  local db = NpcStore()
  if best and best <= QR.npcSpotOff then
    if db[npcId] then db[npcId] = nil; QR.locCache = {} end -- Questie has it right (again)
    return false
  end
  local old = db[npcId]
  if old and old.cont == here.cont and Dist(old, here) <= 10 then return false end
  db[npcId] = { uiMap = here.uiMap, zx = here.zx, zy = here.zy, cont = here.cont, x = here.x, y = here.y,
    off = best and math.floor(best) or nil, at = time and time() or 0 }
  QR.locCache = {} -- (positions are cached per quest)
  return true
end

do
  local f = CreateFrame and CreateFrame("Frame")
  if f then
    for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_GREETING", "GOSSIP_SHOW" }) do
      pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function() pcall(QR.CheckNpcSpot) end)
  end
end
