-- Headway: travel. Learns where your hearth and flight paths are (by watching, never by
-- acting), then compares walking, flying and hearthing for each leg of the route.

local _, ns = ...
local QR = ns.QR
local Dist = QR.Dist
local floor = math.floor

QR.travel = {
  flightSpeed = 33,     -- yards/second on a flight path (rough average)
  flightDetour = 1.25,  -- flight paths aren't straight lines
  flightOverhead = 20,  -- seconds: talking to the flight master, take-off, landing
  hearthCast = 10,      -- seconds
  minSaving = 60,       -- seconds: only suggest flying/hearthing when it saves this much...
  minSavingPct = 0.2,   -- ...and this fraction of the walking time
  hearthItem = 6948,
  hearthCooldown = 3600, -- seconds; replaced by the real cooldown once it's seen
}

-- Flight paths are saved by name ("Crossroads, The Barrens" = { cont, x, y, ... }). Some saved
-- files have entries in another shape, such as [18] = { name = ..., mapID = ... }: those can't be
-- read and crashed the sort in KnownTaxi, so they're dropped once a session. A dropped path is
-- learned again the next time a flight map is open.
local taxiChecked
local function CleanTaxi(taxi)
  for k, v in pairs(taxi) do
    if type(k) ~= "string" or type(v) ~= "table" or type(v.x) ~= "number" or type(v.y) ~= "number" then
      taxi[k] = nil
    end
  end
end

local function CharDB()
  QuestRouteCharDB = QuestRouteCharDB or {}
  if type(QuestRouteCharDB.taxi) ~= "table" then QuestRouteCharDB.taxi = {} end
  if taxiChecked ~= QuestRouteCharDB.taxi then
    taxiChecked = QuestRouteCharDB.taxi
    CleanTaxi(taxiChecked)
  end
  QuestRouteCharDB.deaths = QuestRouteCharDB.deaths or {}
  return QuestRouteCharDB
end
QR.CharDB = CharDB

-- Running speed in yards/second. Riding unlocks at 40 and gets faster at 60 in Forever.
function QR.TravelSpeed(level)
  if level >= 60 then return 14 end
  if level >= 40 then return 11.2 end
  return 7
end

local function Snapshot()
  local p = QR.PlayerPosition()
  if p and p.x then
    return { cont = p.cont, x = p.x, y = p.y, uiMap = p.mapID, zx = p.zx, zy = p.zy }
  end
  return nil
end

------------------------------------------------------------------------------------------
-- Learning: hearth
------------------------------------------------------------------------------------------

local function Normalize(name)
  name = (name or ""):lower()
  name = name:gsub("^the ", "")
  return name
end

-- Called on HEARTHSTONE_BOUND and whenever you're standing in the town your hearth is set to.
function QR.LearnHearth(force)
  local bind = GetBindLocation and GetBindLocation()
  if not bind or bind == "" then return end
  local db = CharDB()
  local here = Snapshot()
  if not here then return end
  local zone = GetZoneText and GetZoneText() or ""
  local sub = GetSubZoneText and GetSubZoneText() or ""
  local mini = GetMinimapZoneText and GetMinimapZoneText() or ""
  local inTown = sub == bind or mini == bind or zone == bind
  if force or inTown then
    if force or not (db.hearth and db.hearth.name == bind and db.hearth.exact) then
      here.name, here.exact = bind, true
      db.hearth = here
    end
  end
end

local innCache = {} -- { bind = name, pos = where its innkeeper stands }
function QR.HearthLocation()
  local bind = GetBindLocation and GetBindLocation()
  if not bind or bind == "" then return nil end
  local db = CharDB()
  if db.hearth and db.hearth.name == bind then return db.hearth end
  local want = Normalize(bind)
  -- Next: the innkeeper of the town your hearth names, from Questie's innkeepers, found by the
  -- place they stand in ("The Sepulcher") or, in a city, its map ("Undercity"). That's where the
  -- hearth lands. Before this, a hearth set in a town you hadn't stood in since wasn't on the plan
  -- at all ("location not learned yet"; Sam, 4 Dec, bound at the Sepulcher).
  if innCache.bind ~= bind then
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local inns = QR.TownsfolkList and QR.TownsfolkList("Innkeeper", { faction = faction }) or {}
    -- (remembered only once Questie's list is there: right after login it can still be empty)
    innCache.bind, innCache.pos = #inns > 0 and bind or nil, nil
    for _, inn in ipairs(inns) do
      local place = QR.PlaceName and QR.PlaceName(inn)
      local map = QR.MapName and QR.MapName(inn.uiMap)
      if (place and Normalize(place) == want) or (map and Normalize(map) == want) then
        innCache.pos = { cont = inn.cont, x = inn.x, y = inn.y, uiMap = inn.uiMap, zx = inn.zx, zy = inn.zy,
          name = bind, inn = true }
        break
      end
    end
  end
  if innCache.pos then return innCache.pos end
  -- Fallback: a known flight path named after the same town ("Crossroads, The Barrens").
  for name, pos in pairs(db.taxi) do
    local town = type(name) == "string" and Normalize(name:match("^([^,]+)") or name)
    if town == want then
      local guess = { cont = pos.cont, x = pos.x, y = pos.y, uiMap = pos.uiMap, zx = pos.zx, zy = pos.zy }
      guess.name, guess.approx = bind, true
      return guess
    end
  end
  return nil
end

function QR.HearthStatus()
  local id = QR.travel.hearthItem
  local count = 1
  if C_Item and C_Item.GetItemCount then
    count = C_Item.GetItemCount(id) or 0
  elseif GetItemCount then
    count = GetItemCount(id) or 0
  end
  if count == 0 then return { have = false } end
  local start, duration
  if C_Container and C_Container.GetItemCooldown then
    start, duration = C_Container.GetItemCooldown(id)
  elseif GetItemCooldown then
    start, duration = GetItemCooldown(id)
  end
  local remaining = 0
  if start and duration and duration > 1.5 and GetTime then
    remaining = math.max(0, start + duration - GetTime())
    if duration >= 300 then CharDB().hearthCooldown = duration end
  end
  return { have = true, remaining = remaining, ready = remaining <= 0 }
end

------------------------------------------------------------------------------------------
-- Learning: flight paths
------------------------------------------------------------------------------------------

local function RecordTaxi(name, pos, exact)
  if not (name and pos and pos.x) then return end
  local db = CharDB()
  local old = db.taxi[name]
  if old and old.exact and not exact then return end
  db.taxi[name] = { cont = pos.cont, x = pos.x, y = pos.y, uiMap = pos.uiMap, zx = pos.zx, zy = pos.zy, exact = exact or nil }
  QR.knownTaxiCache = nil
end

-- TAXIMAP_OPENED: you're standing at a flight master, so the flight map lists what you know.
function QR.LearnTaxiMap()
  local here = Snapshot()
  local mapID = GetTaxiMapID and GetTaxiMapID()
  local learned = false
  if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and mapID then
    local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
    if ok and type(nodes) == "table" then
      local unreachable = Enum and Enum.FlightPathState and Enum.FlightPathState.Unreachable or 2
      local current = Enum and Enum.FlightPathState and Enum.FlightPathState.Current or 0
      for _, node in ipairs(nodes) do
        if node.name and node.state ~= unreachable then
          if node.state == current and here then
            RecordTaxi(node.name, here, true)
          elseif node.position then
            local cont, wx, wy = QR.ToWorld(mapID, node.position.x, node.position.y)
            RecordTaxi(node.name, { cont = cont, x = wx, y = wy }, false)
          end
          learned = true
        end
      end
    end
  end
  if NumTaxiNodes and TaxiNodeName and TaxiNodeGetType then
    for i = 1, (NumTaxiNodes() or 0) do
      local name, kind = TaxiNodeName(i), TaxiNodeGetType(i)
      if kind == "CURRENT" and here then
        RecordTaxi(name, here, true)
      elseif kind ~= "NONE" and not learned and mapID and TaxiNodePosition then
        local x, y = TaxiNodePosition(i)
        if x and y then
          local cont, wx, wy = QR.ToWorld(mapID, x, y)
          RecordTaxi(name, { cont = cont, x = wx, y = wy }, false)
        end
      end
    end
  end
end

-- Remember where a flight is going, so the landing spot can be recorded exactly.
QR.pendingTaxi = nil
function QR.OnTakeTaxiNode(index)
  if TaxiNodeName then QR.pendingTaxi = TaxiNodeName(index) end
end
function QR.OnLanded()
  if QR.pendingTaxi and not (UnitOnTaxi and UnitOnTaxi("player")) then
    local here = Snapshot()
    if here then RecordTaxi(QR.pendingTaxi, here, true) end
    QR.pendingTaxi = nil
  end
end

-- Built once and reused while the saved flight paths are the same (same table, same count): one
-- refresh asks for it hundreds of times. Callers only read the list.
function QR.KnownTaxi()
  local src = CharDB().taxi
  local n = 0
  for _ in pairs(src) do n = n + 1 end
  local c = QR.knownTaxiCache
  if c and c.src == src and c.n == n then return c.list end
  local list = {}
  for name, pos in pairs(src) do
    list[#list + 1] = { name = tostring(name), cont = pos.cont, x = pos.x, y = pos.y, uiMap = pos.uiMap, zx = pos.zx, zy = pos.zy, exact = pos.exact }
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  QR.knownTaxiCache = { src = src, n = n, list = list }
  return list
end

------------------------------------------------------------------------------------------
-- Deaths (one of the signals for the gear verdict)
------------------------------------------------------------------------------------------

function QR.RecordDeath()
  local db = CharDB()
  local now = time and time() or 0
  db.deaths[#db.deaths + 1] = now
  while #db.deaths > 20 do table.remove(db.deaths, 1) end
end

function QR.RecentDeaths(seconds)
  local now = time and time() or 0
  local n = 0
  for _, t in ipairs(CharDB().deaths) do
    if now - t <= seconds then n = n + 1 end
  end
  return n
end

------------------------------------------------------------------------------------------
-- Advice per leg
------------------------------------------------------------------------------------------

-- The few flight masters closest to a point (on foot), nearest first.
-- The k flight masters closest on foot. The walking estimate is slow (zone crossings) and never
-- shorter than a straight line, so only the closest few by straight line get the full estimate.
local function Closest(list, p, k)
  k = k or 3
  local near = {}
  for _, n in ipairs(list) do
    if n.cont == p.cont and n.x and p.x then
      local dx, dy = n.x - p.x, n.y - p.y
      near[#near + 1] = { n = n, s = dx * dx + dy * dy }
    end
  end
  table.sort(near, function(x, y) return x.s < y.s end)
  local c = {}
  for i = 1, math.min(#near, k * 2) do
    local d = Dist(near[i].n, p)
    if d then c[#c + 1] = { n = near[i].n, d = d } end
  end
  table.sort(c, function(x, y) return x.d < y.d end)
  for i = #c, k + 1, -1 do c[i] = nil end
  return c
end

local FlightTime
-- Best walk + fly + walk between two points: tries the closest few flight masters at each end,
-- so a slightly farther one with a much shorter walk at the other end can win.
local function BestFlight(taxi, a, b, speed)
  local best
  local A, B = Closest(taxi, a), Closest(taxi, b)
  for _, fa in ipairs(A) do
    for _, fb in ipairs(B) do
      local ft = fa.n ~= fb.n and FlightTime(fa.n, fb.n)
      if ft then
        local t = fa.d / speed + ft + fb.d / speed
        if not best or t < best.t then best = { t = t, from = fa.n, to = fb.n, da = fa.d, db = fb.d } end
      end
    end
  end
  return best
end

------------------------------------------------------------------------------------------
-- The real flight network (MapData.lua, from OpenMap: the game's own flight paths). A flight
-- only goes through flight masters you know, along the actual paths, so its time comes from the
-- real distance flown, and when the flight masters you know don't connect there's no flight.
------------------------------------------------------------------------------------------

local adj         -- adj[node] = { { node, yards }, ... }
local netId = {}  -- known flight path name -> network node id (false: not found)
local netBad      -- the network's positions don't match the game's here: fall back to estimates
local function Adjacency()
  if adj or not QR.flightPaths then return adj end
  adj = {}
  for _, p in ipairs(QR.flightPaths) do
    adj[p[1]] = adj[p[1]] or {}
    table.insert(adj[p[1]], { p[2], p[3] })
  end
  return adj
end

local myFac
local function NodeFor(n)
  if netBad or not (QR.flightNodes and n and n.name) then return nil end
  if netId[n.name] ~= nil then return netId[n.name] or nil end
  if myFac == nil then
    local f = UnitFactionGroup and UnitFactionGroup("player")
    myFac = (f == "Alliance" and 1) or (f == "Horde" and 2) or 0
  end
  local low, best, bd = n.name:lower(), nil, nil
  for id, fn in pairs(QR.flightNodes) do
    local usable = fn[5] == 0 or fn[5] == myFac or myFac == 0
    if usable then
      local d = (n.x and fn[2] == n.cont) and math.sqrt((fn[3] - n.x) ^ 2 + (fn[4] - n.y) ^ 2) or nil
      if fn[1]:lower() == low then
        -- named the same: the one with your faction, nearest to where it was seen
        if not best or (d and (not bd or d < bd)) then best, bd = id, d end
      end
    end
  end
  if not best and n.x then
    for id, fn in pairs(QR.flightNodes) do
      if (fn[5] == 0 or fn[5] == myFac) and fn[2] == n.cont then
        local d = math.sqrt((fn[3] - n.x) ^ 2 + (fn[4] - n.y) ^ 2)
        if d < 250 and (not bd or d < bd) then best, bd = id, d end
      end
    end
  end
  -- a flight master you stood at, far from where the network has it: the coordinates disagree
  if best and n.exact and bd and bd > 400 then netBad = true; return nil end
  netId[n.name] = best or false
  return best
end
QR.FlightNodeFor = NodeFor

-- Yards flown from one flight master to another through the ones you know, or nil (no way).
local routeCache, routeKnown = {}, nil
local function NetworkYards(fromId, toId, known)
  local A = Adjacency()
  if not A then return nil end
  local key = fromId .. ">" .. toId
  if routeCache[key] ~= nil then return routeCache[key] or nil end
  local dist, done = { [fromId] = 0 }, {}
  while true do
    local u, du
    for n, d in pairs(dist) do if not done[n] and (not du or d < du) then u, du = n, d end end
    if not u then break end
    if u == toId then break end
    done[u] = true
    for _, e in ipairs(A[u] or {}) do
      local v, w = e[1], e[2]
      if known[v] and not done[v] and (not dist[v] or du + w < dist[v]) then dist[v] = du + w end
    end
  end
  routeCache[key] = dist[toId] or false
  return dist[toId]
end

local knownCount = -1
local function KnownIds(taxi)
  local known = {}
  for _, n in ipairs(taxi or QR.KnownTaxi()) do
    local id = NodeFor(n)
    if id then known[id] = true end
  end
  return known
end

function FlightTime(a, b)
  local ia, ib = NodeFor(a), NodeFor(b)
  if ia and ib then
    local taxi = QR.KnownTaxi()
    if #taxi ~= knownCount then knownCount = #taxi; routeCache = {}; routeKnown = KnownIds(taxi) end
    local yards = NetworkYards(ia, ib, routeKnown)
    if not yards then return nil end -- the flight masters you know don't connect these
    return yards / QR.travel.flightSpeed + QR.travel.flightOverhead
  end
  local d = QR.StraightDist(a, b) or 0 -- flights go over city walls
  return d * QR.travel.flightDetour / QR.travel.flightSpeed + QR.travel.flightOverhead
end
QR.FlightTime = function(a, b) return FlightTime(a, b) end

function QR.FormatTime(sec)
  sec = sec or 0
  if sec < 60 then return "<1 min" end
  local m = floor(sec / 60 + 0.5)
  if m < 60 then return string.format("%d min", m) end
  local h, mm = floor(m / 60), m % 60
  return mm > 0 and string.format("%d h %d min", h, mm) or string.format("%d h", h)
end


local function WorthIt(walk, t)
  local saving = walk - t
  return saving >= QR.travel.minSaving and saving >= walk * QR.travel.minSavingPct
end

-- Rough time spent at a stop, so the plan knows when your hearth will be back.
local function ObjectiveLeft(o)
  local have, need = o.have, o.need
  if not need then
    local h, n = (o.text or ""):match("(%d+)%s*/%s*(%d+)")
    have, need = tonumber(h), tonumber(n)
  end
  need = need or 1
  return math.max(0, need - (have or 0)), need
end

function QR.StopWorkTime(s)
  if s.kind == "ah" then return 180 end
  if s.kind then return 45 end
  local total = 0
  for _, it in ipairs(s.items or {}) do
    local q = it.q or {}
    if q.bucket == "turnin" or q.pickup or q.complete then
      total = total + 20
    else
      local t = 45
      for _, o in ipairs(q.objectives or {}) do
        if not o.finished then
          local left, need = ObjectiveLeft(o)
          t = t + (need > 1 and left * 25 or 90)
        end
      end
      total = total + t
    end
  end
  return total
end

-- Fills stop.leg and stop.travel for every stop on the route, in order.
-- The hearth is planned across the whole route: it can be used more than once when the route
-- runs longer than its cooldown, and it waits for the leg where it saves the most.
-- opts (for "what if" plans): hearth = a different hearth spot; hearthAfter = only use it after this stop.
function QR.AdviseLegs(stops, st, opts)
  local speed = QR.TravelSpeed(st.level)
  local taxi = QR.KnownTaxi()
  local hearth = (opts and opts.hearth) or QR.HearthLocation()
  local hearthAfter = opts and opts.hearthAfter or 0
  local hs = QR.HearthStatus()
  local cooldown = (CharDB().hearthCooldown or QR.travel.hearthCooldown)
  local cur = (st.player and st.player.x) and st.player or nil

  local clock = 0          -- estimated seconds from now when each leg starts
  local candidates = {}    -- legs where the hearth would help
  for idx, s in ipairs(stops) do
    QR.MaybeYield()
    s.leg, s.travel = nil, nil
    if cur and cur.x and s.x then
      local d = Dist(cur, s)
      s.leg = d
      local walk = d / speed
      local best = { mode = "walk", time = walk }

      if cur.cont == s.cont and #taxi >= 2 then
        local f = BestFlight(taxi, cur, s, speed)
        if f and f.t < best.time and WorthIt(walk, f.t) then
          best = { mode = "fly", time = f.t, from = f.from.name, to = f.to.name, after = f.db }
        end
      end
      best.walkTime = walk
      s.travel = best

      if hearth and hs.have and hearth.cont == s.cont and idx > hearthAfter then
        local dh = Dist(hearth, s)
        local opt = { mode = "hearth", time = QR.travel.hearthCast + dh / speed, after = dh, walkTime = walk }
        if #taxi >= 2 then
          local f = BestFlight(taxi, hearth, s, speed)
          if f and QR.travel.hearthCast + f.t < opt.time then
            opt = { mode = "hearth+fly", time = QR.travel.hearthCast + f.t, from = f.from.name, to = f.to.name, after = f.db, walkTime = walk }
          end
        end
        if opt.time < best.time and WorthIt(best.time, opt.time) then
          candidates[#candidates + 1] = { stop = s, at = clock, saving = best.time - opt.time, opt = opt }
        end
      end
      clock = clock + best.time
    end
    s.eta = clock
    clock = clock + QR.StopWorkTime(s)
    if s.x then cur = s end
  end

  -- Pick the set of legs that saves the most in total, with a full cooldown between uses.
  -- (Each use also brings the following legs forward by the time it saves.)
  local n = #candidates
  local best, take = {}, {}
  best[n + 1] = 0
  for i = n, 1, -1 do
    local c = candidates[i]
    local skip = best[i + 1]
    local use = -1
    if c.at >= (hs.remaining or 0) then
      local j = i + 1
      while j <= n and candidates[j].at - c.saving < c.at + cooldown do j = j + 1 end
      use = c.saving + best[j]
      c.next = j
    end
    if use > skip then best[i], take[i] = use, true else best[i], take[i] = skip, false end
  end
  local uses, i = 0, 1
  while i <= n do
    if take[i] then
      candidates[i].stop.travel = candidates[i].opt
      uses = uses + 1
      i = candidates[i].next
    else
      i = i + 1
    end
  end

  -- Total time and arrival times with the hearth legs actually chosen.
  local total = 0
  for _, s in ipairs(stops) do
    if s.travel then total = total + (s.travel.time or 0) end
    s.eta = total
    total = total + QR.StopWorkTime(s)
  end
  return { hearth = hearth, hearthStatus = hs, taxiCount = #taxi, speed = speed, bind = st.bind,
    hearthUses = uses, routeTime = total }
end

-- When the route hearths, stops in your hearth city cost almost nothing: you land right there.
-- Moves "out of the way" stops near your hearth into the route, just before the leg that
-- hearths, so you hearth to the city, do them, then carry on. Returns true if anything moved.
QR.hearthFoldRadius = 450 -- yards from where your hearth lands you
function QR.FoldHearthStops(r, tinfo)
  local hearth = tinfo and tinfo.hearth
  if not (hearth and hearth.x and r.outOfWay and #r.outOfWay > 0) then return false end
  local at
  for i, s in ipairs(r.stops) do
    local m = s.travel and s.travel.mode
    if m == "hearth" or m == "hearth+fly" then at = i break end
  end
  if not at then return false end
  local hcity = QR.CityOf and QR.CityOf(hearth)
  local moved = {}
  for i = #r.outOfWay, 1, -1 do
    local s = r.outOfWay[i]
    local near = s.cont == hearth.cont and ((hcity and QR.CityOf(s) == hcity) or (Dist(hearth, s) or 1e9) <= QR.hearthFoldRadius)
    if near then
      table.remove(r.outOfWay, i)
      s.byHearth = true
      moved[#moved + 1] = s
    end
  end
  if #moved == 0 then return false end
  -- nearest to the hearth spot first
  table.sort(moved, function(x, y) return (Dist(hearth, x) or 0) < (Dist(hearth, y) or 0) end)
  for k, s in ipairs(moved) do table.insert(r.stops, at + k - 1, s) end
  return true
end

------------------------------------------------------------------------------------------
-- Hearth suggestion: your hearth is set away from where you're questing (another zone, or far
-- across this one: Valley of Trials while questing from Razor Hill), and an inn is much closer
-- to your quests. A suggestion only (Sam, 5 Dec): it adds no stop and changes nothing on the
-- route; the stop that passes the inn gets a note. Gone once your hearth is near your quests.
------------------------------------------------------------------------------------------

QR.hearthTipRules = {
  passBy = 250,      -- yards: an inn this close to a stop counts as "on the way"
  sameInn = 400,     -- yards: a hearth this close to the inn is already set there
  closer = 2,        -- in the same zone: your hearth is on average this many times farther from
  minGain = 300,     -- your quests than the inn, and at least this many yards farther
}

local function ZoneOf(uiMap) return uiMap and (QR.ZoneMapOf and QR.ZoneMapOf(uiMap) or uiMap) or nil end

function QR.HearthTip(r, st, tinfo)
  r.hearthTip = nil
  for _, s in ipairs(r.stops) do s.hearthTip = nil end
  local hs = tinfo.hearthStatus or {}
  if not hs.have or #r.stops < 3 then return end
  local rules = QR.hearthTipRules
  -- The zone you're questing in: the zone plan's, else the zone most of the route's stops are in.
  local zone = st.plan and st.plan.uiMap
  if not zone then
    local count, best = {}, 0
    for _, s in ipairs(r.stops) do
      local z = ZoneOf(s.uiMap)
      if z then count[z] = (count[z] or 0) + 1; if count[z] > best then zone, best = z, count[z] end end
    end
  end
  zone = ZoneOf(zone)
  if not zone then return end
  local cur = tinfo.hearth
  if not cur then return end -- where your hearth is isn't known yet: no basis to suggest anything
  -- The zone's inn closest to the route's stops in that zone.
  local here = {}
  for _, s in ipairs(r.stops) do if s.x and ZoneOf(s.uiMap) == zone then here[#here + 1] = s end end
  if #here == 0 then return end
  local function Avg(p)
    local sum = 0
    for _, s in ipairs(here) do
      sum = sum + ((s.cont == p.cont and (Dist(s, p) or (QR.StraightDist and QR.StraightDist(s, p)))) or 1e5)
    end
    return sum / #here
  end
  local inns = QR.TownsfolkList and QR.TownsfolkList("Innkeeper", st) or {}
  local pick, pickD
  for _, inn in ipairs(inns) do
    if ZoneOf(inn.uiMap) == zone then
      local d = Avg(inn)
      if not pickD or d < pickD then pick, pickD = inn, d end
    end
  end
  if not pick then return end
  if cur.cont == pick.cont and (Dist(cur, pick) or 1e9) <= rules.sameInn then return end
  if ZoneOf(cur.uiMap) == zone then
    local hd = Avg(cur)
    if not (hd >= rules.closer * pickD and hd - pickD >= rules.minGain) then return end
  end
  local tip = { inn = pick, zone = QR.MapName and QR.MapName(zone) or nil, town = QR.PlaceName and QR.PlaceName(pick) or nil }
  for k, s in ipairs(r.stops) do
    if s.cont == pick.cont and s.x then
      local d = Dist(s, pick)
      if d and d <= rules.passBy and (not tip.distance or d < tip.distance) then tip.stop, tip.distance = k, d end
    end
  end
  r.hearthTip = tip
  if tip.stop then r.stops[tip.stop].hearthTip = tip end
end

------------------------------------------------------------------------------------------
-- Flight paths you don't have yet, close to a stop on the route
------------------------------------------------------------------------------------------

QR.flightTipRules = { near = 450, knownWithin = 300 }

function QR.FlightPathTips(r, st)
  for _, s in ipairs(r.stops) do s.fpTip = nil end
  local taxi = QR.KnownTaxi()
  if #taxi == 0 then return end -- we don't know which ones you have until you open a flight map
  local fms = QR.TownsfolkList and QR.TownsfolkList("Flight Master", st) or {}
  for _, fm in ipairs(fms) do
    local known = false
    for _, n in ipairs(taxi) do
      if n.cont == fm.cont and (QR.StraightDist(n, fm) or 1e9) < QR.flightTipRules.knownWithin then known = true break end
    end
    if not known then
      local bestS, bestD
      for _, s in ipairs(r.stops) do
        if s.cont == fm.cont and s.x then
          local d = Dist(s, fm)
          if d and d <= QR.flightTipRules.near and (not bestD or d < bestD) then bestS, bestD = s, d end
        end
      end
      if bestS and (not bestS.fpTip or bestD < bestS.fpTip.distance) then
        bestS.fpTip = { name = fm.name, zone = QR.MapName(fm.uiMap), distance = bestD, fm = fm }
      end
    end
  end
end
