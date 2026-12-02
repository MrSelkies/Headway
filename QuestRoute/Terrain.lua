-- Headway: walking over real ground. TerrainData.lua holds a walking grid for each continent,
-- built from the game's own terrain: cells of about 33 yards, each one walkable or not, swim or
-- sea, and open or blocked towards its east and south neighbours (cliffs and steep slopes block).
-- This finds walking routes on that grid (A*), in the background a few milliseconds a frame, so
-- legs go around mountains and the arrow follows the way you can actually walk.
--
-- What the grid can't see: buildings, bridges, tunnels and lifts are game objects, not terrain.
-- Where no walking route exists on the grid (Thandol Span, the Great Lift, Ironforge's tunnel),
-- Headway falls back to its zone connections, the same as before.
--
-- Row format: runs of a symbol character (64 + bits: 1 walkable, 2 swim, 4 sea, 8 open east,
-- 16 open south, 32 in the continent's main walkable area) and the run length in base 31, least significant digit first, as characters
-- 33..63. Row r, column c is the cell whose north-west corner is at world X = ORIGIN - r * cell,
-- Y = ORIGIN - c * cell.

local _, ns = ...
local QR = ns.QR
local floor, sqrt, abs, max, min = math.floor, math.sqrt, math.abs, math.max, math.min

QR.terrain = {
  budgetMs = 3,         -- background work per frame
  maxNodes = 150000,    -- give up on a search this big (the two ends aren't connected on the grid)
  snapCells = 3,        -- how far to look for walkable ground around an end (cells)
  reachCells = 20,      -- a target the main ground doesn't reach (inside walls, on a ledge): route
                        -- to the nearest reachable ground within this many cells instead
  swimCost = 1.5,       -- swimming is slower than running
  seaCost = 2.5,        -- and open sea is a last resort
  cacheMax = 400,       -- routes kept
  queueMax = 40,        -- routes waiting to be worked out
  refreshDelay = 1.5,   -- seconds after new routes arrive before the plan is redone
  refreshEvery = 10,    -- and at most this often (walking changes the first leg all the time)
  suspect = 1.8,        -- a ground route this much longer than Headway's estimate is missing a
                        -- bridge, tunnel or lift the grid can't see: keep the estimate instead
}
local cfg = QR.terrain
local ORIGIN = 32 * 1600 / 3
local SQRT2 = sqrt(2)

local function Has(sym, bit) return floor(sym / bit) % 2 == 1 end

------------------------------------------------------------------------------------------
-- Reading the grid
------------------------------------------------------------------------------------------
local rowCache = {}

local function Row(cont, r)
  local g = QR.terrainGrid and QR.terrainGrid[cont]
  if not g then return nil end
  local cache = rowCache[cont]
  if not cache then cache = {}; rowCache[cont] = cache end
  local row = cache[r]
  if row == nil then
    local s = g.rows[r]
    if not s then
      row = false
    else
      local starts, syms = {}, {}
      local pos, i, len = 0, 1, #s
      while i <= len do
        local sym = s:byte(i) - 64
        i = i + 1
        local L, mul = 0, 1
        while i <= len do
          local b = s:byte(i)
          if b >= 64 then break end
          L = L + (b - 33) * mul
          mul = mul * 31
          i = i + 1
        end
        starts[#starts + 1] = pos
        syms[#syms + 1] = sym
        pos = pos + L
      end
      row = { starts = starts, syms = syms }
    end
    cache[r] = row
  end
  return row
end

local function Cell(cont, r, c)
  if c < 0 then return 0 end
  local row = Row(cont, r)
  if not row then return 0 end
  local st = row.starts
  local lo, hi = 1, #st
  while lo < hi do
    local mid = floor((lo + hi + 1) / 2)
    if st[mid] <= c then lo = mid else hi = mid - 1 end
  end
  return row.syms[lo] or 0
end
QR.TerrainCell = Cell

local function Size(cont)
  local g = QR.terrainGrid and QR.terrainGrid[cont]
  return g and g.cell, g and g.n
end

local function ToCell(cont, x, y)
  local size = Size(cont)
  if not size then return nil end
  return floor((ORIGIN - x) / size), floor((ORIGIN - y) / size)
end

local function Centre(cont, r, c)
  local size = Size(cont)
  return { cont = cont, x = ORIGIN - (r + 0.5) * size, y = ORIGIN - (c + 0.5) * size }
end

local function Cost(sym)
  if Has(sym, 4) then return cfg.seaCost end
  if Has(sym, 2) then return cfg.swimCost end
  return 1
end

-- The square of four cells with (r, c) at its top left is open all round, so its diagonal
-- can be walked without cutting a corner of a cliff.
local function SquareOpen(cont, r, c)
  local a = Cell(cont, r, c)
  if not (Has(a, 8) and Has(a, 16)) then return false end
  return Has(Cell(cont, r, c + 1), 16) and Has(Cell(cont, r + 1, c), 8)
end

-- Neighbours of (r, c): fills out with r2, c2, step cost; returns how many.
local NB = {}
local function Neighbours(cont, r, c, sym)
  local k = 0
  local cost = Cost(sym)
  local function add(r2, c2, s2, len)
    k = k + 1
    local e = NB[k] or {}
    NB[k] = e
    e[1], e[2], e[3] = r2, c2, len * (cost + Cost(s2)) / 2
  end
  local e, w = Cell(cont, r, c + 1), Cell(cont, r, c - 1)
  local s, n = Cell(cont, r + 1, c), Cell(cont, r - 1, c)
  if Has(sym, 8) then add(r, c + 1, e, 1) end
  if Has(w, 8) then add(r, c - 1, w, 1) end
  if Has(sym, 16) then add(r + 1, c, s, 1) end
  if Has(n, 16) then add(r - 1, c, n, 1) end
  if SquareOpen(cont, r, c) then add(r + 1, c + 1, Cell(cont, r + 1, c + 1), SQRT2) end
  if SquareOpen(cont, r, c - 1) then add(r + 1, c - 1, Cell(cont, r + 1, c - 1), SQRT2) end
  if SquareOpen(cont, r - 1, c) then add(r - 1, c + 1, Cell(cont, r - 1, c + 1), SQRT2) end
  if SquareOpen(cont, r - 1, c - 1) then add(r - 1, c - 1, Cell(cont, r - 1, c - 1), SQRT2) end
  return k
end

-- Nearest cell of the main walkable area to (r, c), within reachCells.
local function Reach(cont, r, c)
  for rad = 0, cfg.reachCells do
    local best, br, bc
    for dr = -rad, rad do
      for dc = -rad, rad do
        if max(abs(dr), abs(dc)) == rad then
          local s2 = Cell(cont, r + dr, c + dc)
          if Has(s2, 32) and not Has(s2, 4) then
            local d = dr * dr + dc * dc
            if not best or d < best then best, br, bc = d, r + dr, c + dc end
          end
        end
      end
    end
    if best then return br, bc end
  end
  return nil
end

-- Nearest walkable dry cell to (r, c), within a few cells.
local function Snap(cont, r, c)
  local sym = Cell(cont, r, c)
  if Has(sym, 1) and not Has(sym, 4) then return r, c end
  for rad = 1, cfg.snapCells do
    local best, br, bc
    for dr = -rad, rad do
      for dc = -rad, rad do
        if max(abs(dr), abs(dc)) == rad then
          local s2 = Cell(cont, r + dr, c + dc)
          if Has(s2, 1) and not Has(s2, 4) then
            local d = dr * dr + dc * dc
            if not best or d < best then best, br, bc = d, r + dr, c + dc end
          end
        end
      end
    end
    if best then return br, bc end
  end
  return nil
end

------------------------------------------------------------------------------------------
-- Line of sight on the grid: a straight walk from cell to cell that never crosses a blocked
-- edge or goes out to sea. Used to turn the cell-by-cell path into a few waypoints.
------------------------------------------------------------------------------------------
local function Step(cont, r, c, dr, dc)
  if dr == 1 then return Has(Cell(cont, r, c), 16) end
  if dr == -1 then return Has(Cell(cont, r - 1, c), 16) end
  if dc == 1 then return Has(Cell(cont, r, c), 8) end
  return Has(Cell(cont, r, c - 1), 8)
end

local function Clear(cont, r0, c0, r1, c1)
  local dr, dc = r1 - r0, c1 - c0
  local sr, sc = dr > 0 and 1 or -1, dc > 0 and 1 or -1
  local nr, nc = abs(dr), abs(dc)
  local r, c, ir, ic = r0, c0, 0, 0
  while ir < nr or ic < nc do
    -- move along whichever axis the line crosses next
    if ic >= nc or (ir < nr and (ir + 0.5) * nc < (ic + 0.5) * nr) then
      if not Step(cont, r, c, sr, 0) then return false end
      r, ir = r + sr, ir + 1
    else
      if not Step(cont, r, c, 0, sc) then return false end
      c, ic = c + sc, ic + 1
    end
    if Has(Cell(cont, r, c), 4) then return false end
  end
  return true
end

local function Simplify(cont, cells)
  local out, i, n = {}, 1, #cells
  while i < n do
    local j = min(n, i + 60)
    while j > i + 1 and not Clear(cont, cells[i][1], cells[i][2], cells[j][1], cells[j][2]) do j = j - 1 end
    out[#out + 1] = cells[j]
    i = j
  end
  return out
end

------------------------------------------------------------------------------------------
-- A*
------------------------------------------------------------------------------------------
local function HeapPush(h, node, f)
  local i = #h + 1
  h[i] = { node, f }
  while i > 1 do
    local p = floor(i / 2)
    if h[p][2] <= h[i][2] then break end
    h[p], h[i] = h[i], h[p]
    i = p
  end
end

local function HeapPop(h)
  local top = h[1]
  local last = h[#h]
  h[#h] = nil
  local n = #h
  if n > 0 then
    h[1] = last
    local i = 1
    while true do
      local l, r, s = 2 * i, 2 * i + 1, i
      if l <= n and h[l][2] < h[s][2] then s = l end
      if r <= n and h[r][2] < h[s][2] then s = r end
      if s == i then break end
      h[s], h[i] = h[i], h[s]
      i = s
    end
  end
  return top[1]
end

-- The search itself. `pause` is called every so often and may yield (background) or not.
-- Returns { yards, via } or false when the grid has no walking route between the two.
local function Search(cont, a, b, pause)
  local g = QR.terrainGrid and QR.terrainGrid[cont]
  if not g then return false end
  local W = g.n
  local r0, c0 = ToCell(cont, a.x, a.y)
  local r1, c1 = ToCell(cont, b.x, b.y)
  local tr, tc = r1, c1
  r0, c0 = Snap(cont, r0, c0)
  r1, c1 = Snap(cont, r1, c1)
  if not r0 then return false end
  -- From the main ground to a spot it doesn't reach (Zul'Gurub's walls, a ledge, a building the
  -- grid can't see into): go to the nearest reachable ground, and walk the rest straight.
  local reached
  if Has(Cell(cont, r0, c0), 32) and not (r1 and Has(Cell(cont, r1, c1), 32)) then
    r1, c1 = Reach(cont, tr, tc)
    reached = true
  end
  if not r1 then return false end
  local goal = r1 * W + c1
  local function H(r, c)
    local dr, dc = abs(r - r1), abs(c - c1)
    return (dr + dc) + (SQRT2 - 2) * min(dr, dc)
  end
  local gs, from, closed = {}, {}, {}
  local start = r0 * W + c0
  gs[start] = 0
  local heap = {}
  HeapPush(heap, start, H(r0, c0))
  local expanded = 0
  while heap[1] do
    local node = HeapPop(heap)
    if node == goal then break end
    if not closed[node] then
      closed[node] = true
      expanded = expanded + 1
      if expanded > cfg.maxNodes then return false end
      if expanded % 200 == 0 and pause then pause() end
      local r = floor(node / W)
      local c = node - r * W
      local base = gs[node]
      local k = Neighbours(cont, r, c, Cell(cont, r, c))
      for i = 1, k do
        local e = NB[i]
        local nn = e[1] * W + e[2]
        if not closed[nn] then
          local ng = base + e[3]
          local old = gs[nn]
          if not old or ng < old then
            gs[nn] = ng
            from[nn] = node
            HeapPush(heap, nn, ng + H(e[1], e[2]))
          end
        end
      end
    end
  end
  if not gs[goal] then return false end
  local cells, node = {}, goal
  while node do
    local r = floor(node / W)
    table.insert(cells, 1, { r, node - r * W })
    node = from[node]
  end
  local size = g.cell
  local via = {}
  for _, cl in ipairs(Simplify(cont, cells)) do via[#via + 1] = Centre(cont, cl[1], cl[2]) end
  if not reached then via[#via] = nil end -- the last waypoint is the destination itself
  local ra, rb = Centre(cont, r0, c0), Centre(cont, r1, c1)
  local ends = sqrt((a.x - ra.x) ^ 2 + (a.y - ra.y) ^ 2) + sqrt((b.x - rb.x) ^ 2 + (b.y - rb.y) ^ 2)
  return { yards = gs[goal] * size + ends, via = via }
end

------------------------------------------------------------------------------------------
-- Cache and background queue
------------------------------------------------------------------------------------------
local cache, cacheCount = {}, 0
local queue, queued = {}, {}
local job

local function Key(a, b)
  if not (a and b and a.x and b.x and a.cont == b.cont and QR.terrainGrid and QR.terrainGrid[a.cont]) then return nil end
  local r0, c0 = ToCell(a.cont, a.x, a.y)
  local r1, c1 = ToCell(b.cont, b.x, b.y)
  return a.cont .. ":" .. r0 .. "," .. c0 .. ">" .. r1 .. "," .. c1
end

local function Store(key, res)
  if cacheCount >= cfg.cacheMax then cache, cacheCount = {}, 0 end
  if cache[key] == nil then cacheCount = cacheCount + 1 end
  cache[key] = res
end

local runner
local refreshPending
local lastLanded = -math.huge
local function Landed()
  if refreshPending or not QR.Refresh then return end
  local now = GetTime and GetTime() or 0
  local wait = max(cfg.refreshDelay, lastLanded + cfg.refreshEvery - now)
  refreshPending = true
  local function go() refreshPending = false; lastLanded = GetTime and GetTime() or 0; QR.Refresh() end
  if C_Timer and C_Timer.After then C_Timer.After(wait, go) else go() end
end

local frameStart = 0
local function Pause()
  if debugprofilestop and debugprofilestop() - frameStart > cfg.budgetMs then coroutine.yield() end
end

local function Run()
  frameStart = debugprofilestop and debugprofilestop() or 0
  while true do
    if not job then
      -- newest first: the latest refresh asked for the legs that matter now
      local nxt = table.remove(queue)
      if not nxt then runner:Hide() return end
      job = { key = nxt.key, co = coroutine.create(function() return Search(nxt.a.cont, nxt.a, nxt.b, Pause) end) }
    end
    local ok, res = coroutine.resume(job.co)
    if coroutine.status(job.co) == "dead" then
      queued[job.key] = nil
      Store(job.key, ok and res or false)
      job = nil
      if ok and res then Landed() end
    else
      return -- out of time this frame
    end
    if debugprofilestop and debugprofilestop() - frameStart > cfg.budgetMs then return end
  end
end

QR.__terrainRunner = function() Run() end -- tests drive the queue by hand

local function Queue(key, a, b)
  if queued[key] then return end
  -- a long backlog is mostly legs from older plans: drop the oldest
  while #queue >= cfg.queueMax do
    local old = table.remove(queue, 1)
    queued[old.key] = nil
  end
  queued[key] = true
  queue[#queue + 1] = { key = key, a = { cont = a.cont, x = a.x, y = a.y }, b = { cont = b.cont, x = b.x, y = b.y } }
  if not runner and CreateFrame then
    runner = CreateFrame("Frame")
    runner:SetScript("OnUpdate", Run)
  end
  if runner then runner:Show() end
end

-- The walking route from a to b: { yards, via } when known, false when the grid has no
-- route, nil when it isn't worked out yet (then it's queued unless `noQueue`).
function QR.TerrainRoute(a, b, noQueue)
  local key = Key(a, b)
  if not key then return false end
  local res = cache[key]
  if res ~= nil then return res end
  if not noQueue then Queue(key, a, b) end
  return nil
end

-- Right now, without the background queue (tests, and tiny searches).
function QR.TerrainRouteNow(a, b)
  local key = Key(a, b)
  if not key then return false end
  if cache[key] == nil then Store(key, Search(a.cont, a, b, nil)) end
  return cache[key]
end

function QR.TerrainQueueLength() return #queue + (job and 1 or 0) end

-- For the export: is the grid loaded, and how many routes are worked out or waiting.
function QR.TerrainStatus()
  local found, none = 0, 0
  for _, v in pairs(cache) do if v then found = found + 1 else none = none + 1 end end
  return { loaded = QR.terrainGrid and QR.terrainGrid[0] and QR.terrainGrid[1] and true or false,
    found = found, none = none, waiting = #queue + (job and 1 or 0) }
end

-- A ground route much longer than the usual estimate most likely goes the long way round a
-- bridge, tunnel or lift that isn't terrain (the Great Lift, Thandol Span).
local function Usable(t, a, b)
  if not t then return false end
  -- the estimate is a straight line between zones we know no crossings for: the ground knows better
  if QR.DistIsGuess and QR.DistIsGuess(a, b) then return true end
  local est = QR.Dist(a, b)
  return not (est and t.yards > est * cfg.suspect)
end

-- The ground route from a to b if it's known and believable (queues it otherwise).
function QR.GroundRoute(a, b, noQueue)
  local t = QR.TerrainRoute(a, b, noQueue)
  if Usable(t, a, b) then return t end
  return nil
end

-- Walking distance for a leg: over real ground when that's known, else the usual estimate.
-- Queues the route so it's known next time.
function QR.WalkDist(a, b, noQueue)
  local t = QR.GroundRoute(a, b, noQueue)
  if t then return t.yards end
  return QR.Dist(a, b)
end

-- Walking waypoints (cities and valleys keep their exits when the grid has no route).
local oldVia = QR.ViaPoints
QR.ViaPoints = function(a, b)
  local t = QR.GroundRoute(a, b, true)
  if t then
    local out = {}
    for i, v in ipairs(t.via) do out[i] = { cont = v.cont, x = v.x, y = v.y, ground = true } end
    return out
  end
  return oldVia(a, b)
end
