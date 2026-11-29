-- Quest Route: time-budget mode. "I have 45 minutes": keeps the stops that give the most XP for
-- the time they take, in route order, until the plan fits. The rest is listed for next time.

local _, ns = ...
local QR = ns.QR

QR.budgetSteps = { 0, 30, 45, 60, 90, 120 } -- minutes; 0 = no budget

local function StopXP(s)
  local xp = 0
  for _, it in ipairs(s.items or {}) do
    local q = it.q or {}
    if q.xp and q.xp > 0 and not q.projected then -- a planned turn-in's XP is counted where you do the quest
      -- a pick-up only pays off later, so it counts for less now
      xp = xp + (q.bucket == "pickup" and q.xp * 0.3 or q.xp)
    end
  end
  return xp
end
QR.StopXP = StopXP

local function Removable(s)
  if s.kind then return false end -- trainer, repair, vendor and AH stops stay
  for _, it in ipairs(s.items or {}) do
    if not it.q.projected then return true end
  end
  return false -- only planned turn-ins: they go when the quest work they belong to goes
end

-- Trims r.stops to fit `minutes`. Returns the travel info for the trimmed route.
function QR.ApplyBudget(r, st, tinfo, minutes)
  if not minutes or minutes <= 0 then r.budget = nil; r.cut = nil; return tinfo end
  local budget = minutes * 60
  local speed = QR.TravelSpeed(st.level)
  local start = (st.player and st.player.x) and st.player or nil
  local cut = {}
  local guard = #r.stops
  while (tinfo.routeTime or 0) > budget and guard > 0 do
    guard = guard - 1
    local stops = r.stops
    local worst, worstRatio
    for i, s in ipairs(stops) do
      if Removable(s) then
        local prev = stops[i - 1] or start
        local nxt = stops[i + 1]
        local d1 = (prev and QR.Dist(prev, s)) or 0
        local d2 = (nxt and QR.Dist(s, nxt)) or 0
        local d3 = (prev and nxt and QR.Dist(prev, nxt)) or 0
        local saved = math.max(1, (d1 + d2 - d3) / speed) + (QR.StopWorkTime and QR.StopWorkTime(s) or 60)
        local ratio = StopXP(s) / saved
        if not worstRatio or ratio < worstRatio then worst, worstRatio = i, ratio end
      end
    end
    if not worst then break end
    cut[#cut + 1] = table.remove(stops, worst)
    if QR.PruneOrphanTurnins then QR.PruneOrphanTurnins(stops) end
    tinfo = QR.AdviseLegs(stops, st)
  end
  local xp = 0
  for _, s in ipairs(r.stops) do xp = xp + StopXP(s) end
  r.cut = cut
  r.budget = { minutes = minutes, stops = #r.stops, xp = xp, time = tinfo.routeTime or 0, cutCount = #cut }
  return tinfo
end

function QR.CycleBudget()
  local cur = QR.Opt("budget") or 0
  local steps = QR.budgetSteps
  local nextV = steps[1]
  for i, v in ipairs(steps) do
    if v == cur then nextV = steps[i % #steps + 1] break end
  end
  QR.SetOpt("budget", nextV)
  return nextV
end

function QR.BudgetLabel()
  local b = QR.Opt("budget") or 0
  return b > 0 and ("Time: " .. b .. " min") or "Time: any"
end
