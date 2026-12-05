-- Headway: steps (4.0). The route's places hold steps, and one of them is "Now".
--
-- Why: a stop is a planning idea (things close together), but you play one action at a time. A
-- stop of twelve quest lines with one pin in the middle of a crowd left you to work out who to
-- talk to first (Sam's Brill, 4 Dec 2026). So the place you're at becomes steps: a person to talk
-- to (everything you do with them: turn in, pick up, train), or a field objective (where its mobs
-- or objects are). Each step has its own exact spot, or says it has none.
--
-- "Now" works like GPS, not printed directions: it's the best next move from where you are, steps
-- finish in any order (the game says when, not the list), it doesn't flicker as you walk about,
-- and you can click any step to make it yours.

local _, ns = ...
local QR = ns.QR

QR.stepRules = {
  samePerson = 10,   -- yards: items this close share a step (one NPC stands in one spot)
  mergePlaces = 100, -- yards: a stop this close to the one before it is part of the same place
  placeName = 300,   -- yards: a subzone (Brill, Crossroads...) this close names the place
  commit = 25,       -- yards: standing this close to another step means you've gone for it
  stayNear = 40,     -- yards: ...unless you're still this close to the current one
}

local function Dist(a, b) return QR.Dist(a, b) end

-- The nearest of a set of points (no averaging: a person stands in one spot).
function QR.PickNearest(pts, from)
  local best, bd
  for _, p in ipairs(pts or {}) do
    if p.x then
      local d = (from and from.x) and Dist(from, p) or 0
      if d and (not bd or d < bd) then best, bd = p, d end
    end
  end
  if not best then return nil end
  return { cont = best.cont, x = best.x, y = best.y, uiMap = best.uiMap, area = best.area,
    zx = best.zx, zy = best.zy, label = best.label }
end

------------------------------------------------------------------------------------------
-- Places: neighbouring stops are one place, named after the subzone they're in
------------------------------------------------------------------------------------------

-- Turns "night web's hollow" into "Night Web's Hollow".
-- Place names come lower-case: capitalize each word, but keep small words lower-case after the
-- first ("Shrine of the Fallen Warrior", not "Shrine Of The Fallen Warrior").
local smallWords = { ["of"] = true, ["the"] = true, ["and"] = true, ["a"] = true, ["an"] = true,
  ["in"] = true, ["on"] = true, ["at"] = true, ["to"] = true, ["for"] = true }
local function TitleCase(s)
  local first = true
  return (s:gsub("(%S)(%S*)", function(a, b)
    local word = (a .. b):lower()
    if not first and smallWords[word] then return word end
    first = false
    return a:upper() .. b
  end))
end

-- The subzone a spot is in (nearest known subzone middle within reach), or nil.
function QR.PlaceName(s)
  if not (s and s.uiMap and s.zx and s.zy) then return nil end
  local zone = QR.MapName(s.uiMap)
  if not zone then return nil end
  local low = zone:lower()
  local best, bd
  local function Try(list)
    for name, p in pairs(list or {}) do
      local x, y = p[1], p[2]
      if type(x) == "number" and type(y) == "number" then
        local _, wx, wy = QR.ToWorld(s.uiMap, x / 100, y / 100)
        local d = wx and Dist(s, { cont = s.cont, x = wx, y = wy })
        if d and d <= QR.stepRules.placeName and (not bd or d < bd) then best, bd = name, d end
      end
    end
  end
  Try(QR.exploreSpots and QR.exploreSpots[low])
  Try(QR.subzonePositions and QR.subzonePositions[low])
  return best and TitleCase(best) or nil
end

-- A stop right next to the one before it (a trainer 20 yards from your turn-ins, the turn-in of
-- the quest you just did there) is part of the same place, not a stop of its own: Sam's Brill had
-- stops 2, 3 and 4 within 40 yards of stop 1. Services (trainer, repair...) join the place as
-- s.services. Returns true when anything moved.
function QR.MergeNearbyStops(r)
  local stops = r and r.stops
  if not stops or #stops < 2 then return false end
  local moved = false
  local i = 1
  while i < #stops do
    local a, b = stops[i], stops[i + 1]
    local d = (a.cont == b.cont) and Dist(a, b)
    local quest = function(s) return not s.kind or s.kind == "trainer" or s.kind == "repair" or s.kind == "vendor" end
    if d and d <= QR.stepRules.mergePlaces and quest(a) and quest(b) and not a.passBy == not b.passBy then
      if a.kind then -- a service stop takes the quests: it becomes a place with the service in it
        a.services = { { kind = a.kind, label = a.label, why = a.why, afterDing = a.afterDing,
          cont = a.cont, x = a.x, y = a.y, uiMap = a.uiMap, zx = a.zx, zy = a.zy } }
        a.kind = nil
      end
      if b.kind then
        a.services = a.services or {}
        table.insert(a.services, { kind = b.kind, label = b.label, why = b.why, afterDing = b.afterDing,
          cont = b.cont, x = b.x, y = b.y, uiMap = b.uiMap, zx = b.zx, zy = b.zy })
      end
      for _, it in ipairs(b.items or {}) do table.insert(a.items, it) end
      for _, sv in ipairs(b.services or {}) do a.services = a.services or {}; table.insert(a.services, sv) end
      a.value = (a.value or 0) + (b.value or 0)
      a.ding = b.ding or a.ding
      a.dingTrainFar = a.dingTrainFar or b.dingTrainFar
      a.n = (a.n or 1) + (b.n or 1)
      table.remove(stops, i + 1)
      moved = true
    else
      i = i + 1
    end
  end
  return moved
end

------------------------------------------------------------------------------------------
-- Steps inside a place
------------------------------------------------------------------------------------------

local function ServiceWord(kind)
  return (kind == "trainer" and "train") or (kind == "repair" and "repair") or (kind == "vendor" and "sell junk") or kind
end

-- What you do at a step, in order: "turn in Fields of Grief, pick up A New Plague".
function QR.StepActions(step)
  local turnins, pickups, work = {}, {}, {}
  -- (a "report to" objective done and turned in at this same person is one thing: turn it in)
  local endsHere = {}
  for _, it in ipairs(step.items or {}) do if it.q.projected and it.parent then endsHere[it.parent] = true end end
  for _, it in ipairs(step.items or {}) do
    local q = it.q
    if q.bucket == "pickup" then pickups[#pickups + 1] = q.title
    elseif q.bucket == "turnin" then turnins[#turnins + 1] = q.title
    elseif not endsHere[it] then work[#work + 1] = q end
  end
  local parts = {}
  for _, q in ipairs(work) do
    local left = QR.ObjectivesLeft and QR.ObjectivesLeft(q)
    parts[#parts + 1] = (q.title or "?") .. ((left and left ~= "") and (": " .. left) or "")
  end
  if #turnins > 0 then parts[#parts + 1] = "turn in " .. table.concat(turnins, ", ") end
  if #pickups > 0 then parts[#parts + 1] = "pick up " .. table.concat(pickups, ", ") end
  for _, sv in ipairs(step.services or {}) do parts[#parts + 1] = ServiceWord(sv.kind) .. (sv.why and (" (" .. sv.why .. ")") or "") end
  return table.concat(parts, "  -  ")
end

-- Work turned in at the same place it's done ("report to Shari", then turn in to Shari): the
-- turn-in says it all. Returns the set of such work items.
local function EndsHere(items)
  local inPlace, out = {}, {}
  for _, it in ipairs(items or {}) do inPlace[it] = true end
  for _, it in ipairs(items or {}) do if it.q.projected and it.parent and inPlace[it.parent] then out[it.parent] = true end end
  return out
end

-- A short summary of a place: "5 turn-ins, 6 pick-ups, trainer".
function QR.PlaceSummary(s)
  local t, p, w = 0, 0, 0
  local skip = EndsHere(s.items)
  for _, it in ipairs(s.items or {}) do
    if it.q.bucket == "turnin" then t = t + 1 elseif it.q.bucket == "pickup" then p = p + 1 elseif not skip[it] then w = w + 1 end
  end
  local parts = {}
  if t > 0 then parts[#parts + 1] = t .. " turn-in" .. (t == 1 and "" or "s") end
  if p > 0 then parts[#parts + 1] = p .. " pick-up" .. (p == 1 and "" or "s") end
  if w > 0 then parts[#parts + 1] = w .. " to do" end
  for _, sv in ipairs(s.services or {}) do parts[#parts + 1] = ServiceWord(sv.kind) end
  if s.kind then parts[#parts + 1] = ServiceWord(s.kind) end
  return table.concat(parts, ", ")
end

local function StepName(step)
  if step.kind == "service" then
    local sv = step.services[1]
    return sv.label or ((sv.kind == "trainer" and "Class trainer") or (sv.kind == "repair" and "Repair") or "Vendor")
  end
  if step.kind == "field" or step.kind == "unknown" then
    local q = step.items[1].q
    return q.title or "?"
  end
  for _, it in ipairs(step.items or {}) do
    if it.q.npc and it.q.bucket ~= "active" then return it.q.npc end
  end
  local sp = step.spot
  return (sp and sp.label) or (step.items[1] and step.items[1].q.npc) or "?"
end

local function SpotKey(sp) return sp and string.format("%s:%.0f:%.0f", tostring(sp.uiMap), (sp.zx or 0) * 10, (sp.zy or 0) * 10) or "?" end

-- The place's steps, in walking order from `from`. A stop's items become steps: everything at one
-- person's spot is one step (turn-ins, pick-ups, a "talk to" objective, a trainer standing there);
-- field work (mobs, objects over an area) is a step per quest, pinned at the nearest spot where
-- they actually are; work with no known spot is a step with no pin ("No location yet").
function QR.BuildSteps(s, from)
  if not s then return {} end
  local steps = {}
  local rule = QR.stepRules.samePerson
  local function PersonStep(sp)
    for _, st in ipairs(steps) do
      if st.kind == "person" or st.kind == "service" then
        if st.spot and sp and st.spot.cont == sp.cont and (Dist(st.spot, sp) or 1e9) <= rule then return st end
      end
    end
    local st = { kind = "person", spot = sp, items = {}, services = {} }
    steps[#steps + 1] = st
    return st
  end
  if s.kind then -- a service stop (trainer, repair, vendor, auction house, entrance, explore)
    local sv = { kind = s.kind, label = s.label, why = s.why, afterDing = s.afterDing,
      cont = s.cont, x = s.x, y = s.y, uiMap = s.uiMap, zx = s.zx, zy = s.zy }
    steps[1] = { kind = "service", spot = sv, items = {}, services = { sv } }
  end
  for _, it in ipairs(s.items or {}) do
    local q = it.q
    local sp = it.spot
    if not (sp and sp.x) then
      steps[#steps + 1] = { kind = "unknown", items = { it }, services = {} }
    elseif q.bucket == "active" and not q.complete and it.area and #it.area >= 2 then
      steps[#steps + 1] = { kind = "field", items = { it }, services = {}, area = it.area, spot = sp }
    else
      local st = PersonStep(sp)
      table.insert(st.items, it)
    end
  end
  for _, sv in ipairs(s.services or {}) do
    local st = PersonStep(sv)
    if st.kind == "person" and #st.items == 0 then st.kind = "service" end
    table.insert(st.services, sv)
  end
  -- walking order: nearest next, but a planned turn-in after its work, a pick-up before the work
  -- it's for, and a trainer after the level-up when the new spells come with it
  local holds = {}
  for _, st in ipairs(steps) do
    for _, it in ipairs(st.items) do holds[it] = st end
  end
  local function Ready(st, done)
    for _, it in ipairs(st.items) do
      local p = it.parent and holds[it.parent]
      if p and p ~= st and not done[p] then return false end
    end
    for _, sv in ipairs(st.services) do
      if sv.afterDing then
        for _, o in ipairs(steps) do
          if o ~= st and not done[o] and #o.items > 0 and o.kind ~= "unknown" then return false end
        end
      end
    end
    for _, o in ipairs(steps) do -- a pick-up that must come before field work
      if o ~= st and not done[o] then
        for _, it in ipairs(o.items) do
          if it.before and holds[it.before] == st then return false end
        end
      end
    end
    return true
  end
  local order, done = {}, {}
  local cur = from
  for _ = 1, #steps do
    local best, bd
    for _, st in ipairs(steps) do
      if not done[st] and Ready(st, done) then
        local where = st.spot
        if st.kind == "field" and cur and cur.x and QR.PickNearest then where = QR.PickNearest(st.area, cur) or st.spot end
        local d = (where and where.x and cur and cur.x and where.cont == cur.cont) and Dist(cur, where) or 1e6
        if st.kind == "unknown" then d = 1e7 end -- no spot: after everything you can walk to
        if not bd or d < bd then best, bd = st, d end
      end
    end
    if not best then -- (a loop in the holds: take the rest as they come)
      for _, st in ipairs(steps) do if not done[st] then best = st break end end
    end
    done[best] = true
    order[#order + 1] = best
    if best.spot and best.spot.x then cur = best.spot end
  end
  for _, st in ipairs(order) do
    st.name = StepName(st)
    st.key = st.kind .. ":" .. ((st.kind == "field" or st.kind == "unknown") and tostring(st.items[1].q.id) or SpotKey(st.spot))
    local skip, counted = EndsHere(st.items), {}
    for _, it in ipairs(st.items) do if not skip[it] then counted[#counted + 1] = it end end
    st.time = QR.StopWorkTime and QR.StopWorkTime({ items = counted, kind = (#counted == 0 and st.services[1] and st.services[1].kind) or nil }) or 0
  end
  return order
end

------------------------------------------------------------------------------------------
-- Now
------------------------------------------------------------------------------------------

QR.nowState = QR.nowState or {}

-- Make a step "Now" (a click on it): it stays Now until it's done or you choose another.
function QR.ChooseStep(key)
  QR.nowState.chosen = key
  QR.nowState.current = key
  if QR.RequestRefresh then QR.RequestRefresh() elseif QR.Refresh then QR.Refresh() end
end

-- Where to go for a step right now: a field step's nearest spot of its area; anyone else's own spot.
function QR.StepSpot(step, p)
  if not step then return nil end
  if step.kind == "field" and step.area and p and p.x then return QR.PickNearest(step.area, p) or step.spot end
  return step.spot
end

-- The step that's Now: the one you chose, while it's there; else the current one, unless you've
-- clearly gone for another (standing next to it and away from the current one); else the first.
function QR.PickNow(steps, p)
  local s = QR.nowState
  local byKey = {}
  for _, st in ipairs(steps or {}) do byKey[st.key] = st end
  if s.chosen and byKey[s.chosen] then s.current = s.chosen; return byKey[s.chosen] end
  s.chosen = nil
  local cur = s.current and byKey[s.current]
  if cur and p and p.x then
    local cs = QR.StepSpot(cur, p)
    local dc = cs and cs.x and cs.cont == p.cont and Dist(p, cs)
    if not dc or dc > QR.stepRules.stayNear then
      for _, st in ipairs(steps) do
        local sp = st ~= cur and QR.StepSpot(st, p)
        local d = sp and sp.x and sp.cont == p.cont and Dist(p, sp)
        if d and d <= QR.stepRules.commit then cur = st break end
      end
    end
  end
  cur = cur or (steps and steps[1])
  s.current = cur and cur.key or nil
  return cur
end
