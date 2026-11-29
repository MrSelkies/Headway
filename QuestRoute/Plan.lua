-- Quest Route: skipping stops, the level-up marker, and stop details for tooltips.
-- Skipping only hides a stop from the plan for this session; nothing in the game changes.

local _, ns = ...
local QR = ns.QR

------------------------------------------------------------------------------------------
-- Skip a stop (this session only: cleared on logout or /reload)
------------------------------------------------------------------------------------------

QR.skipped = { quests = {}, kinds = {}, count = 0 }

local function Recount()
  local n = 0
  for _ in pairs(QR.skipped.quests) do n = n + 1 end
  for _ in pairs(QR.skipped.kinds) do n = n + 1 end
  QR.skipped.count = n
end

function QR.SkipStop(s)
  if not s then return end
  if s.kind then
    QR.skipped.kinds[s.kind] = true
  else
    for _, it in ipairs(s.items or {}) do
      if it.q and it.q.id then QR.skipped.quests[it.q.id] = it.q.title or true end
    end
  end
  Recount()
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

function QR.UnskipAll()
  QR.skipped.quests, QR.skipped.kinds = {}, {}
  Recount()
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

function QR.IsSkippedQuest(q) return q and q.id and QR.skipped.quests[q.id] ~= nil end
function QR.IsSkippedKind(kind) return kind and QR.skipped.kinds[kind] or false end

------------------------------------------------------------------------------------------
-- Level-up marker
------------------------------------------------------------------------------------------

-- XP needed for each level (Classic table). Your current level uses the game's own number.
QR.xpToLevel = {
  400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
  17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400,
  50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800,
  117500, 123200, 129100, 135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900,
  195000, 202300, 209800,
}
QR.maxLevel = 60
QR.dingTrainerReach = 1800 -- yards from the level-up stop: closer trainers get folded into the route

-- XP the route's turn-ins give at each stop.
function QR.TurninXP(s)
  local xp = 0
  for _, it in ipairs(s.items or {}) do
    local q = it.q
    if q and q.bucket == "turnin" and q.xp then xp = xp + q.xp end
  end
  return xp
end

-- Marks s.ding = new level on each stop where a turn-in takes you over. If you'll be due new
-- spells at that level, adds a trainer stop right after it when one is close.
-- Returns true if a stop was added (the caller re-plans travel).
function QR.MarkLevelUps(r, st, noFold)
  for _, s in ipairs(r.stops) do s.ding, s.dingTrainFar = nil, nil end
  if not (st.level and st.xpMax and st.xpMax > 0) or st.level >= QR.maxLevel then return false end
  local level, need = st.level, st.xpMax - (st.xp or 0)
  local firstDing, firstStop
  for i, s in ipairs(r.stops) do
    -- turn-ins here, plus quests you finish here (their XP comes when you hand them in)
    local gain = QR.TurninXP(s)
    for _, it in ipairs(s.items or {}) do
      local q = it.q
      if q and q.bucket == "active" and q.xp and not q.turninPlanned then gain = gain + q.xp end
    end
    while gain > 0 and level < QR.maxLevel do
      if gain >= need then
        gain = gain - need
        level = level + 1
        s.ding = level
        if not firstDing then firstDing, firstStop = level, i end
        need = QR.xpToLevel[level] or need
      else
        need = need - gain
        gain = 0
      end
    end
  end
  if not firstDing or noFold then return false end

  -- New spells at that level? Fold a nearby trainer in right after the level-up stop.
  if not (QR.Opt and QR.Opt("serviceStops")) or QR.IsSkippedKind("trainer") then return false end
  for _, s in ipairs(r.stops) do if s.kind == "trainer" then return false end end
  if not (QR.NeedsTraining and QR.NeedsTraining(firstDing)) or QR.NeedsTraining(st.level) then return false end
  local at = r.stops[firstStop]
  local p = QR.NearestTownsfolk and QR.NearestTownsfolk("Class Trainer", st, at)
  if p and p.distance and p.distance <= QR.dingTrainerReach then
    table.insert(r.stops, firstStop + 1, {
      kind = "trainer", cont = p.cont, x = p.x, y = p.y, uiMap = p.uiMap, zx = p.zx, zy = p.zy,
      label = p.name, why = "new spells at level " .. firstDing, items = {}, value = 2.0, n = 1, afterDing = true,
    })
    return true
  end
  at.dingTrainFar = true
  return false
end

------------------------------------------------------------------------------------------
-- Stop details for the hover tooltip
------------------------------------------------------------------------------------------

local function Mins(sec)
  if not sec then return "?" end
  if sec < 60 then return "<1 min" end
  return "~" .. QR.FormatTime(sec)
end

-- Lines: { text, r, g, b } or a pair { left, right }.
function QR.StopDetails(s)
  local L = {}
  local function add(t, r, g, b) L[#L + 1] = { t, r or 0.85, g or 0.85, b or 0.85 } end
  local function pair(a, b) L[#L + 1] = { left = a, right = b } end

  if s.eta then pair("You get there in", Mins(s.eta)) end
  local t = s.travel
  if t then
    local how = t.mode == "fly" and ("fly " .. (t.from or "?") .. " > " .. (t.to or "?"))
      or t.mode == "hearth" and "hearth"
      or t.mode == "hearth+fly" and ("hearth, then fly to " .. (t.to or "?"))
      or "walk"
    pair("Getting there", how .. ", " .. Mins(t.time))
  end
  local work = QR.StopWorkTime and QR.StopWorkTime(s) or 0
  pair("Time here", Mins(work))

  local xp, later = QR.TurninXP(s), 0
  local turnins, pickups, objectives = 0, 0, 0
  for _, it in ipairs(s.items or {}) do
    local q = it.q or {}
    if q.bucket == "turnin" then turnins = turnins + 1
    elseif q.bucket == "pickup" then pickups = pickups + 1
    else objectives = objectives + 1; if not q.turninPlanned then later = later + (q.xp or 0) end end
  end
  if xp > 0 then
    pair("XP here", QR.FormatNumber(xp))
    local total = (t and t.time or 0) + work
    if total > 0 then pair("XP per minute", QR.FormatNumber(math.floor(xp / (total / 60) + 0.5))) end
  end
  if later > 0 then pair("XP once turned in", QR.FormatNumber(later)) end

  local parts = {}
  if turnins > 0 then parts[#parts + 1] = turnins .. " turn-in" .. (turnins == 1 and "" or "s") end
  if objectives > 0 then parts[#parts + 1] = objectives .. " to work on" end
  if pickups > 0 then parts[#parts + 1] = pickups .. " pick-up" .. (pickups == 1 and "" or "s") end
  if #parts > 0 then add(table.concat(parts, ", ")) end
  if s.kind then add(s.why or s.kind) end

  local chains = 0
  for _, it in ipairs(s.items or {}) do if it.q and it.q.chain and it.q.chain.first then chains = chains + 1 end end
  if chains > 0 then add(chains .. " of these lead" .. (chains == 1 and "s" or "") .. " to follow-up quests", 0.94, 0.77, 0.35) end
  if s.ding then add("You reach level " .. s.ding .. " around here", 0.45, 0.85, 0.45) end
  if s.byHearth then add("In your hearth city: you land right here", 0.45, 0.85, 0.45) end
  return L
end

------------------------------------------------------------------------------------------
-- Quest items you have to use: "Use: Brazier of Everfount" on the quest it belongs to.
-- Only reads your bags; you use the item yourself.
------------------------------------------------------------------------------------------

local bag = { byItem = {}, byQuest = {} }

local function ItemSpell(id)
  local fn = (C_Item and C_Item.GetItemSpell) or rawget(_G, "GetItemSpell")
  if not fn then return nil end
  local ok, spell = pcall(fn, id)
  return ok and spell or nil
end

function QR.ScanBags()
  bag = { byItem = {}, byQuest = {} }
  local slots = (C_Container and C_Container.GetContainerNumSlots) or rawget(_G, "GetContainerNumSlots")
  local itemID = (C_Container and C_Container.GetContainerItemID) or rawget(_G, "GetContainerItemID")
  local qinfo = (C_Container and C_Container.GetContainerItemQuestInfo) or rawget(_G, "GetContainerItemQuestInfo")
  if not (slots and itemID) then return end
  for b = 0, 4 do
    local okN, n = pcall(slots, b)
    for sl = 1, (okN and n or 0) do
      local okI, id = pcall(itemID, b, sl)
      if okI and id then
        bag.byItem[id] = true
        if qinfo then
          local okQ, a, qid = pcall(qinfo, b, sl)
          if okQ then
            if type(a) == "table" then qid = a.questID end
            if qid and ItemSpell(id) then bag.byQuest[qid] = id end
          end
        end
      end
    end
  end
end

-- The usable item in your bags for this quest, as { id, name, icon }, or nil.
function QR.QuestUseItem(q)
  if not (q and q.id) or q.complete then return nil end
  local id = bag.byQuest[q.id]
  if not id then
    local need = QR.dbGet and QR.dbGet("Quest", q.id, "requiredSourceItems")
    if type(need) == "table" then
      for _, it in pairs(need) do
        if bag.byItem[it] and ItemSpell(it) then id = it break end
      end
    end
  end
  if not id then return nil end
  local name = (GetItemInfo and GetItemInfo(id)) or (QR.dbGet and QR.dbGet("Item", id, "name")) or "quest item"
  local icon = (GetItemIcon and GetItemIcon(id)) or nil
  return { id = id, name = name, icon = icon }
end
