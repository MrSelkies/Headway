-- Quest Route: draws the planned route on the world map (numbered stops joined in order;
-- walking legs solid, flights dashed) and a dotted breadcrumb trail on the minimap toward
-- the next stops. Purely visual and read-only.
--
-- Lines are straight from stop to stop: addons can't see terrain or the game's pathing.

local _, ns = ...
local QR = ns.QR

local sqrt, floor, min, max, abs = math.sqrt, math.floor, math.min, math.max, math.abs

local function RGB(hex)
  return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end
local function Pal(key, fallback) local p = QR.Palette and QR.Palette() or {}; return p[key] or fallback end

------------------------------------------------------------------------------------------
-- Route geometry in world yards: a list of legs { a, b, mode, stopIndex }
------------------------------------------------------------------------------------------

local function TaxiByName(name)
  if not name then return nil end
  for _, n in ipairs(QR.KnownTaxi()) do
    if n.name == name then return n end
  end
end

function QR.RouteLegs(maxStops)
  local r = QR.last
  if not (r and r.route and r.route.stops) then return {}, {} end
  local p = r.st and r.st.player
  local cur = (p and p.x) and { cont = p.cont, x = p.x, y = p.y } or nil
  local hearth = r.travel and r.travel.hearth
  local legs, stops = {}, {}
  for i, s in ipairs(r.route.stops) do
    if maxStops and i > maxStops then break end
    if s.x then
      stops[#stops + 1] = { cont = s.cont, x = s.x, y = s.y, index = i, kind = s.kind }
      local t = s.travel or {}
      local mode = t.mode or "walk"
      local from = cur
      if (mode == "hearth" or mode == "hearth+fly") and hearth and hearth.x then
        from = { cont = hearth.cont, x = hearth.x, y = hearth.y, hearth = true }
        stops[#stops].hearthFrom = from
      end
      if (mode == "fly" or mode == "hearth+fly") and from then
        local fa, fb = TaxiByName(t.from), TaxiByName(t.to)
        if fa and fb then
          legs[#legs + 1] = { a = from, b = fa, mode = "walk", stop = i }
          legs[#legs + 1] = { a = fa, b = fb, mode = "fly", stop = i }
          from = fb
        end
      end
      if from and from.cont == s.cont then
        legs[#legs + 1] = { a = from, b = s, mode = "walk", stop = i }
      end
      cur = s
    end
  end
  return legs, stops
end

------------------------------------------------------------------------------------------
-- World map overlay
------------------------------------------------------------------------------------------

local overlay, lines, marks, lineN, markN = nil, {}, {}, 0, 0
local lastScale

local function ToMap(mapID, p)
  if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, p.cont, CreateVector2D(p.x, p.y), mapID)
  if ok and pos and pos.x then return pos.x, pos.y end
end

-- Clip a segment to the 0..1 square (Liang-Barsky); returns nil when it's entirely outside.
local function Clip(x0, y0, x1, y1)
  local t0, t1 = 0, 1
  local dx, dy = x1 - x0, y1 - y0
  for _, e in ipairs({ { -dx, x0 }, { dx, 1 - x0 }, { -dy, y0 }, { dy, 1 - y0 } }) do
    local pp, q = e[1], e[2]
    if pp == 0 then
      if q < 0 then return nil end
    else
      local t = q / pp
      if pp < 0 then if t > t1 then return nil elseif t > t0 then t0 = t end
      else if t < t0 then return nil elseif t < t1 then t1 = t end end
    end
  end
  return x0 + t0 * dx, y0 + t0 * dy, x0 + t1 * dx, y0 + t1 * dy
end

local function GetLine()
  lineN = lineN + 1
  local l = lines[lineN]
  if not l then l = overlay:CreateLine(nil, "OVERLAY"); lines[lineN] = l end
  l:Show()
  return l
end

local function GetMark()
  markN = markN + 1
  local m = marks[markN]
  if not m then
    m = CreateFrame("Frame", nil, overlay)
    m.ring = m:CreateTexture(nil, "OVERLAY")
    m.ring:SetAllPoints()
    m.ring:SetTexture("Interface\\Common\\Indicator-Gray")
    m.dot = m:CreateTexture(nil, "OVERLAY", nil, 1)
    m.dot:SetPoint("CENTER")
    m.dot:SetColorTexture(1, 1, 1, 1)
    m.text = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    m.text:SetPoint("CENTER", 0, 0)
    marks[markN] = m
  end
  m:Show()
  return m
end

local function CanvasScale()
  local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
  return (sc and sc.GetCanvasScale and sc:GetCanvasScale()) or 1
end

local function Segment(x0, y0, x1, y1, w, h, thick, r, g, b, a)
  local l = GetLine()
  l:SetThickness(thick)
  l:SetColorTexture(r, g, b, a)
  l:SetStartPoint("TOPLEFT", overlay, x0 * w, -y0 * h)
  l:SetEndPoint("TOPLEFT", overlay, x1 * w, -y1 * h)
end

function QR.DrawMapRoute()
  if not overlay then return end
  for i = 1, lineN do lines[i]:Hide() end
  for i = 1, markN do marks[i]:Hide() end
  lineN, markN = 0, 0
  if not (QR.Opt("showMapRoute") and WorldMapFrame and WorldMapFrame:IsShown()) then return end
  local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
  if not mapID then return end
  local w, h = overlay:GetWidth(), overlay:GetHeight()
  if not (w and w > 0 and h and h > 0) then return end

  local scale = CanvasScale()
  lastScale = scale
  local thick = 4 / scale
  local gr, gg, gb = RGB(Pal("gold", "ffd100"))
  local br, bg, bb = RGB("56b4e9") -- flights and hearth: blue in every palette

  local legs, stops = QR.RouteLegs(12)
  for _, leg in ipairs(legs) do
    local x0, y0 = ToMap(mapID, leg.a)
    local x1, y1 = ToMap(mapID, leg.b)
    if x0 and x1 then
      local cx0, cy0, cx1, cy1 = Clip(x0, y0, x1, y1)
      if cx0 then
        if leg.mode == "fly" then
          -- dashed: short pieces along the segment
          local len = sqrt(((cx1 - cx0) * w) ^ 2 + ((cy1 - cy0) * h) ^ 2)
          local dash = 14 / scale
          local n = max(1, floor(len / (dash * 2)))
          for k = 0, n - 1 do
            local t0, t1 = (2 * k) / (2 * n), (2 * k + 1) / (2 * n)
            Segment(cx0 + (cx1 - cx0) * t0, cy0 + (cy1 - cy0) * t0, cx0 + (cx1 - cx0) * t1, cy0 + (cy1 - cy0) * t1,
              w, h, thick, br, bg, bb, 0.95)
          end
        else
          Segment(cx0, cy0, cx1, cy1, w, h, thick + 3 / scale, 0, 0, 0, 0.55) -- dark edge for contrast
          Segment(cx0, cy0, cx1, cy1, w, h, thick, gr, gg, gb, leg.stop == 1 and 1 or 0.85)
        end
      end
    end
  end

  -- Numbered stop markers (and an H where the hearth lands)
  local size = 22 / scale
  for _, s in ipairs(stops) do
    local x, y = ToMap(mapID, s)
    if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
      local m = GetMark()
      m:SetSize(size, size)
      m:ClearAllPoints()
      m:SetPoint("CENTER", overlay, "TOPLEFT", x * w, -y * h)
      m.dot:SetSize(size * 0.78, size * 0.78)
      if s.index == 1 then m.dot:SetColorTexture(gr, gg, gb, 1) else m.dot:SetColorTexture(0.1, 0.12, 0.18, 0.92) end
      m.text:SetText(s.index)
      m.text:SetTextColor(s.index == 1 and 0.05 or gr, s.index == 1 and 0.05 or gg, s.index == 1 and 0.05 or gb)
      m.text:SetScale(1 / scale)
    end
    if s.hearthFrom then
      local hx, hy = ToMap(mapID, s.hearthFrom)
      if hx and hx >= 0 and hx <= 1 and hy >= 0 and hy <= 1 then
        local m = GetMark()
        m:SetSize(size, size)
        m:ClearAllPoints()
        m:SetPoint("CENTER", overlay, "TOPLEFT", hx * w, -hy * h)
        m.dot:SetSize(size * 0.78, size * 0.78)
        m.dot:SetColorTexture(br, bg, bb, 1)
        m.text:SetText("H")
        m.text:SetTextColor(0.05, 0.05, 0.05)
        m.text:SetScale(1 / scale)
      end
    end
  end
end

local function SetupWorldMap()
  if overlay or not WorldMapFrame then return end
  local canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
  if not canvas then return end
  overlay = CreateFrame("Frame", "QuestRouteMapOverlay", canvas)
  overlay:SetAllPoints(canvas)
  overlay:SetFrameLevel((canvas:GetFrameLevel() or 1) + 20)
  if hooksecurefunc then
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() QR.DrawMapRoute() end) end
  end
  WorldMapFrame:HookScript("OnShow", function() QR.DrawMapRoute() end)
  -- Keep line thickness steady while zooming the map.
  local acc = 0
  overlay:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 0.2 then return end
    acc = 0
    if abs(CanvasScale() - (lastScale or 0)) > 0.01 then QR.DrawMapRoute() end
  end)
end

------------------------------------------------------------------------------------------
-- Minimap breadcrumb trail toward the next stops
------------------------------------------------------------------------------------------

-- Minimap diameter in yards by zoom level (outdoors / indoors).
local MINIMAP_YARDS = {
  outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
  indoor = { [0] = 300, 240, 180, 120, 80, 50 },
}

local trail, dots, dotN = nil, {}, 0
local function GetDot()
  dotN = dotN + 1
  local d = dots[dotN]
  if not d then
    d = trail:CreateTexture(nil, "OVERLAY")
    d:SetTexture("Interface\\Common\\Indicator-Gray")
    dots[dotN] = d
  end
  d:Show()
  return d
end

local function UpdateTrail()
  for i = 1, dotN do dots[i]:Hide() end
  dotN = 0
  if not (QR.Opt("showMinimapTrail") and Minimap and Minimap:IsVisible()) then return end
  local p = QR.PlayerPosition()
  if not (p and p.x and p.mapID) then return end
  if UnitOnTaxi and UnitOnTaxi("player") then return end
  local b = QR.MapBasis and QR.MapBasis(p.mapID)
  if not b then return end

  local zoom = Minimap:GetZoom() or 0
  local indoor = IsIndoors and IsIndoors()
  local yards = (indoor and MINIMAP_YARDS.indoor or MINIMAP_YARDS.outdoor)[zoom] or 466
  local size = Minimap:GetWidth() or 140
  local pxPerYard = size / yards
  local radius = size / 2 - 6
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
  local facing = rotate and GetPlayerFacing and GetPlayerFacing() or 0
  local cf, sf = math.cos(facing), math.sin(facing)

  local function screen(q)
    local dx, dy = q.x - p.x, q.y - p.y
    local n = dx * b.nx + dy * b.ny
    local e = dx * b.ex + dy * b.ey
    if rotate then e, n = e * cf + n * sf, -e * sf + n * cf end
    return e * pxPerYard, n * pxPerYard
  end
  local function inside(x, y)
    if square then return abs(x) <= radius and abs(y) <= radius end
    return x * x + y * y <= radius * radius
  end

  local gr, gg, gb = RGB(Pal("gold", "ffd100"))
  local legs = QR.RouteLegs(3)
  local spacing = 9 -- pixels between dots
  for _, leg in ipairs(legs) do
    if leg.mode == "walk" and leg.a.cont == p.cont and leg.b.cont == p.cont then
      local ax, ay = screen(leg.a)
      local bx, by = screen(leg.b)
      local len = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
      local n = floor(len / spacing)
      for k = 1, n do
        local t = k / n
        local x, y = ax + (bx - ax) * t, ay + (by - ay) * t
        if inside(x, y) and (x * x + y * y) > 36 then
          local d = GetDot()
          local s = leg.stop == 1 and 6 or 4
          d:SetSize(s, s)
          d:ClearAllPoints()
          d:SetPoint("CENTER", Minimap, "CENTER", x, y)
          d:SetVertexColor(gr, gg, gb, leg.stop == 1 and 1 or 0.6)
        end
        if dotN >= 160 then return end
      end
    end
  end
end

local function SetupTrail()
  if trail or not Minimap then return end
  trail = CreateFrame("Frame", "QuestRouteMinimapTrail", Minimap)
  trail:SetAllPoints(Minimap)
  trail:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 5)
  local acc = 0
  trail:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 0.1 then return end
    acc = 0
    UpdateTrail()
  end)
end

function QR.SetupRouteDrawing()
  pcall(SetupWorldMap)
  pcall(SetupTrail)
end

function QR.RouteDrawingChanged()
  if QR.DrawMapRoute then pcall(QR.DrawMapRoute) end
end
