-- Headway: what to abandon. Suggests quests to drop to free quest log space and keep the
-- log simple. Suggestions only: abandoning is always done by you, in the quest log.
-- Completed quests are never suggested (turning them in is free XP).

local _, ns = ...
local QR = ns.QR

QR.abandonRules = {
  grindMin = 25,        -- objectives needing this many of something count as a grind...
  grindProgress = 0.3,  -- ...while you're below this share of the way through
  fullShare = 0.8,      -- the log counts as nearly full at this share of its capacity
  farAbove = 5,         -- levels above you before "drop it and come back later" applies
}

local function LogCapacity()
  if C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept then
    local ok, n = pcall(C_QuestLog.GetMaxNumQuestsCanAccept)
    if ok and type(n) == "number" and n > 0 then return n end
  end
  if type(MAX_QUESTS) == "number" and MAX_QUESTS > 0 then return MAX_QUESTS end
  if type(MAX_QUESTLOG_QUESTS) == "number" and MAX_QUESTLOG_QUESTS > 0 then return MAX_QUESTLOG_QUESTS end
  return 20
end

local function IsCompleted(qid)
  if not qid then return false end
  local qdb = rawget(_G, "Questie") and Questie.db and Questie.db.char and Questie.db.char.complete
  if qdb and qdb[qid] then return true end
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local ok, r = pcall(C_QuestLog.IsQuestFlaggedCompleted, qid)
    if ok and r then return true end
  end
  return false
end

-- The biggest "x/y" objective that's still far from done, e.g. "0/60 Bristleback Quilboar Tusk".
local function Grind(q)
  local rules = QR.abandonRules
  for _, o in ipairs(q.objectives) do
    if not o.finished then
      local have, need = o.have, o.need
      if not need then
        have, need = (o.text or ""):match("(%d+)%s*/%s*(%d+)")
        have, need = tonumber(have), tonumber(need)
      end
      if need and need >= rules.grindMin and (have or 0) / need < rules.grindProgress then
        return o.text
      end
    end
  end
  return nil
end

QR.GrindText = Grind

function QR.AbandonAnalysis(st, route, dungeons)
  local rules = QR.abandonRules
  local entries, byQuest = {}, {}
  local function suggest(q, tier, reason)
    if not q or q.complete then return end
    -- a quest you hid from the route is one you're keeping on purpose
    if QR.IsHiddenQuest and QR.IsHiddenQuest(q) then return end
    local e = byQuest[q]
    if not e then
      e = { q = q, tier = tier, reasons = {} }
      byQuest[q] = e
      entries[#entries + 1] = e
    elseif tier == "abandon" then
      e.tier = "abandon"
    end
    e.reasons[#e.reasons + 1] = reason
  end

  local count, inLog = 0, {}
  for _, q in ipairs(st.quests) do
    count = count + 1
    if q.id then inLog[q.id] = true end
  end
  local capacity = LogCapacity()
  local nearlyFull = count >= capacity * rules.fullShare

  -- Clear wins
  for _, q in ipairs(st.quests) do
    if not q.complete then
      if q.color == "gray" then
        suggest(q, "abandon", "gray: almost no XP left in it")
      end
      local target = q.id and QR.dbGet("Quest", q.id, "breadcrumbForQuestId")
      if type(target) == "number" and target > 0 and (inLog[target] or IsCompleted(target)) then
        local name = QR.dbGet("Quest", target, "name") or "the quest it leads to"
        suggest(q, "abandon", "it only points you to " .. name .. ", which you " ..
          (inLog[target] and "already have" or "have already done"))
      end
    end
  end
  for _, d in ipairs(dungeons or {}) do
    if d.level == "outgrown" then
      for _, q in ipairs(d.log) do suggest(q, "abandon", "for " .. d.name .. ", which you've outgrown") end
    elseif d.level == "low" then
      for _, q in ipairs(d.log) do suggest(q, "consider", d.name .. " isn't worth a group right now") end
    end
  end

  -- Judgement calls
  local onRoute = {}
  for _, s in ipairs(route.stops or {}) do
    for _, it in ipairs(s.items or {}) do if it.q then onRoute[it.q] = true end end
  end
  for _, q in ipairs(st.quests) do
    if not q.complete and q.color ~= "gray" then
      local grind = Grind(q)
      -- A grind the route sends you to is one it thinks is worth it: only suggest dropping it
      -- when you're short of room.
      if grind and (not onRoute[q] or nearlyFull) then
        suggest(q, "consider", "long grind: " .. grind .. (onRoute[q] and " (it's on your route: drop it only if you need the room)" or ""))
      end
      if q.level and q.level - st.level >= rules.farAbove then
        suggest(q, "consider", (q.level - st.level) .. " levels above you: drop it and pick it up again later")
      end
    end
  end
  for _, s in ipairs(route.outOfWay or {}) do
    for _, it in ipairs(s.items or {}) do
      suggest(it.q, "consider", "out of the way for a small reward")
    end
  end
  for _, s in ipairs(route.elsewhere or {}) do
    for _, it in ipairs(s.items or {}) do
      suggest(it.q, "consider", "on another continent")
    end
  end
  local grouped = IsInGroup and IsInGroup() or false
  for _, q in ipairs((route.buckets or {}).group or {}) do
    if not grouped and (q.color == "orange" or q.color == "red") then
      suggest(q, "consider", "elite and above your level: only worth it with a group")
    end
  end

  -- Will the route's pick-ups fit? Walk the route: each stop's turn-ins free a slot first,
  -- then its pick-ups take one.
  local used, peak, peakStop, pickups = count, count, nil, 0
  for i, s in ipairs(route.stops or {}) do
    for _, it in ipairs(s.items or {}) do
      if it.q and it.q.bucket == "turnin" then used = used - 1 end
    end
    for _, it in ipairs(s.items or {}) do
      if it.q and it.q.bucket == "pickup" then
        used = used + 1
        pickups = pickups + 1
        if used > capacity and used > peak then peak, peakStop = used, i end
      end
    end
  end
  local overflow
  if peakStop then
    overflow = { need = peak - capacity, stop = peakStop, pickups = pickups }
  end

  table.sort(entries, function(a, b)
    if a.tier ~= b.tier then return a.tier == "abandon" end
    return (a.q.level or 0) < (b.q.level or 0)
  end)
  return { entries = entries, count = count, capacity = capacity, nearlyFull = nearlyFull or overflow ~= nil,
    overflow = overflow }
end
