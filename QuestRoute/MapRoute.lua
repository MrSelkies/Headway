-- Headway: draws the planned route on the world map (numbered stops joined in order;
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
  local cur = (p and p.x) and { cont = p.cont, x = p.x, y = p.y, uiMap = p.mapID, zx = p.zx, zy = p.zy } or nil
  local hearth = r.travel and r.travel.hearth
  local legs, stops = {}, {}
  -- a walk goes through the exit of any enclosed valley or city it leaves or enters
  local function walk(a, b, i)
    local via = QR.ViaPoints and QR.ViaPoints(a, b) or {}
    local prev = a
    for _, v in ipairs(via) do
      local wp = { cont = v.cont, x = v.x, y = v.y }
      legs[#legs + 1] = { a = prev, b = wp, mode = "walk", stop = i }
      prev = wp
    end
    legs[#legs + 1] = { a = prev, b = b, mode = "walk", stop = i }
  end
  for i, s in ipairs(r.route.stops) do
    if maxStops and i > maxStops then break end
    if s.x then
      stops[#stops + 1] = { cont = s.cont, x = s.x, y = s.y, uiMap = s.uiMap, zx = s.zx, zy = s.zy, index = i, kind = s.kind, ref = s }
      local t = s.travel or {}
      local mode = t.mode or "walk"
      local from = cur
      if (mode == "hearth" or mode == "hearth+fly") and hearth and hearth.x then
        from = { cont = hearth.cont, x = hearth.x, y = hearth.y, uiMap = hearth.uiMap, zx = hearth.zx, zy = hearth.zy, hearth = true }
        stops[#stops].hearthFrom = from
      end
      if (mode == "fly" or mode == "hearth+fly") and from then
        local fa, fb = TaxiByName(t.from), TaxiByName(t.to)
        if fa and fb then
          walk(from, fa, i)
          legs[#legs + 1] = { a = fa, b = fb, mode = "fly", stop = i }
          from = fb
        end
      end
      if from and from.cont == s.cont then
        walk(from, s, i)
      end
      cur = s
    end
  end
  return legs, stops
end

-- The step numbers are drawn embossed: a dark drop shadow below right, a dark rim, a light edge
-- above left and the face on top, so they look raised and stand out from any map. Several font
-- strings of the same text; their own font objects, so a size change never stacks on a reused one.
local fontRim, fontRimFirst, fontFace, fontFaceFirst
local function NumberFonts()
  if fontRim or not CreateFont then return fontRim end
  local face = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
  fontRim = CreateFont("QuestRouteStepRim"); fontRim:SetFont(face, 15, "OUTLINE, THICKFONT")
  fontRimFirst = CreateFont("QuestRouteStepRimFirst"); fontRimFirst:SetFont(face, 19, "OUTLINE, THICKFONT")
  fontFace = CreateFont("QuestRouteStepFace"); fontFace:SetFont(face, 15, "")
  fontFaceFirst = CreateFont("QuestRouteStepFaceFirst"); fontFaceFirst:SetFont(face, 19, "")
  return fontRim
end

local LABEL_PARTS = { "sh", "rim", "hl", "face" } -- back to front
local LABEL_OFFSET = { sh = { 1.4, -1.4 }, rim = { 0, 0 }, hl = { -0.9, 0.9 }, face = { 0, 0 } }

local function MakeLabel(parent)
  local L = {}
  for _, k in ipairs(LABEL_PARTS) do L[k] = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall") end
  return L
end

local function LabelPoint(L, rel, x, y)
  for _, k in ipairs(LABEL_PARTS) do
    L[k]:ClearAllPoints()
    L[k]:SetPoint("CENTER", rel, "CENTER", x + LABEL_OFFSET[k][1], y + LABEL_OFFSET[k][2])
  end
end

-- Text, size and colours of an embossed number: face colour r, g, b; the light edge is the same hue, paler.
local function LabelLook(L, text, isFirst, r, g, b, alpha, scale)
  if NumberFonts() then
    L.sh:SetFontObject(isFirst and fontRimFirst or fontRim)
    L.rim:SetFontObject(isFirst and fontRimFirst or fontRim)
    L.hl:SetFontObject(isFirst and fontFaceFirst or fontFace)
    L.face:SetFontObject(isFirst and fontFaceFirst or fontFace)
  end
  for _, k in ipairs(LABEL_PARTS) do
    L[k]:SetText(text)
    if scale then L[k]:SetScale(scale) end
    L[k]:SetAlpha(alpha or 1)
    L[k]:Show()
  end
  L.sh:SetTextColor(0, 0, 0, 0.75)
  L.rim:SetTextColor(0.1, 0.07, 0.02, 1)
  L.hl:SetTextColor(r + (1 - r) * 0.7, g + (1 - g) * 0.7, b + (1 - b) * 0.7, 1)
  L.face:SetTextColor(r, g, b, 1)
end

local function LabelHide(L)
  for _, k in ipairs(LABEL_PARTS) do L[k]:Hide() end
end

-- Width of a number's text at font size 15, in pixels: numbers that share a spot sit side by side.
local function NumberWidth(num) return #tostring(num) * 9 + 5 end

-- Each quest is its own numbered step. A stop that holds several quests (they share a spot) gets
-- one number per quest, fanned out side by side; any other stop gets one. Returns the first
-- number of each route stop and how many numbers it holds, by the stop's place in the route.
local MAX_FAN = 8
local function StepNumbers(list)
  local first, count, n = {}, {}, 0
  for i, st in ipairs(list or {}) do
    local c = max(1, min(MAX_FAN, #(st.items or {})))
    first[i], count[i] = n + 1, c
    n = n + c
  end
  return first, count
end

------------------------------------------------------------------------------------------
-- World map overlay
------------------------------------------------------------------------------------------

local overlay, lines, marks, lineN, markN = nil, {}, {}, 0, 0
local lastScale

local function Stitched()
  local api = rawget(_G, "OpenMapAPI")
  if not (api and api.IsStitched) then return nil end
  local ok, on = pcall(api.IsStitched)
  return ok and on and api or nil
end

-- A point's position on the map being shown (0..1 is the shown map's rectangle). With OpenMap's
-- stitched map, go zone position -> OpenMap's world -> the map under its view, using its own API.
local function ToMap(mapID, p)
  local api = Stitched()
  if api and p.uiMap and p.zx then
    local ok, u, v = pcall(api.WorldFromMap, p.uiMap, p.zx / 100, p.zy / 100)
    if ok and u then
      local ok2, x, y = pcall(api.MapFromWorld, mapID, u, v)
      if ok2 and x then return x, y end
    end
  end
  if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, p.cont, CreateVector2D(p.x, p.y), mapID)
  if ok and pos and pos.x then return pos.x, pos.y end
end

-- Clip a segment to the 0..1 square (Liang-Barsky); returns nil when it's entirely outside.
local clipLo, clipHi = 0, 1
local ClipUnit
local function Clip(x0, y0, x1, y1)
  x0, y0, x1, y1 = (x0 - clipLo) / (clipHi - clipLo), (y0 - clipLo) / (clipHi - clipLo), (x1 - clipLo) / (clipHi - clipLo), (y1 - clipLo) / (clipHi - clipLo)
  local cx0, cy0, cx1, cy1 = ClipUnit(x0, y0, x1, y1)
  if not cx0 then return nil end
  local k = clipHi - clipLo
  return cx0 * k + clipLo, cy0 * k + clipLo, cx1 * k + clipLo, cy1 * k + clipLo
end

ClipUnit = function(x0, y0, x1, y1)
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
    -- hover for details; clicks pass through to the map
    if m.SetMouseMotionEnabled then m:SetMouseMotionEnabled(true); m:SetMouseClickEnabled(false) else m:EnableMouse(true) end
    m:SetScript("OnEnter", function(self) if QR.MapMarkEnter then pcall(QR.MapMarkEnter, self) end end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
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

local SetupWorldMap
local DrawMapRouteInner
function QR.DrawMapRoute()
  local t0 = debugprofilestop and debugprofilestop()
  local ok, err = pcall(DrawMapRouteInner)
  if t0 and QR.perf then QR.perf.mapMs = debugprofilestop() - t0 end
  if not ok then error(err, 0) end
end
DrawMapRouteInner = function()
  if not overlay and SetupWorldMap then pcall(SetupWorldMap) end
  if not overlay then return end
  for i = 1, lineN do lines[i]:Hide() end
  for i = 1, markN do marks[i]:Hide() end
  lineN, markN = 0, 0
  if not (QR.Opt("showMapRoute") and WorldMapFrame and WorldMapFrame:IsShown()) then return end
  local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
  if not mapID then return end
  local w, h = overlay:GetWidth(), overlay:GetHeight()
  if not (w and w > 0 and h and h > 0) then return end

  local api = Stitched()
  if api then clipLo, clipHi = -3, 4 else clipLo, clipHi = 0, 1 end
  local okTop, top = pcall(function() return api and api.ArtTopLevel and api.ArtTopLevel() end)
  local wantLevel = math.max((overlay:GetParent():GetFrameLevel() or 1) + 20, ((okTop and top) or 0) + 10)
  if overlay:GetFrameLevel() < wantLevel then overlay:SetFrameLevel(wantLevel) end

  local scale = CanvasScale()
  lastScale = scale
  local thick = 5 / scale
  local gr, gg, gb = RGB(Pal("gold", "ffd100"))
  local br, bg, bb = RGB("56b4e9") -- flights and hearth: blue in every palette

  local legs, stops = QR.RouteLegs(12)
  -- The lines joining the stops are a guide to the order, so they are an option; the numbers stay.
  if not QR.Opt("showRouteLines") then legs = {} end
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
          Segment(cx0, cy0, cx1, cy1, w, h, thick, gr, gg, gb, 1)
        end
      end
    end
  end

  -- Numbered steps, one per quest (and an H where the hearth lands)
  local first, count = StepNumbers(QR.last and QR.last.route and QR.last.route.stops)
  local function Place(m, px, py, label, isFirst, r, g, b)
    m.ring:Hide(); m.dot:Hide(); m.text:Hide()
    m:SetSize(14 / scale, 18 / scale)
    m:ClearAllPoints()
    m:SetPoint("CENTER", overlay, "TOPLEFT", px, -py)
    m.lab = m.lab or MakeLabel(m)
    LabelPoint(m.lab, m, 0, 0)
    LabelLook(m.lab, label, isFirst, r, g, b, 1, 1 / scale)
  end
  for _, s in ipairs(stops) do
    local x, y = ToMap(mapID, s)
    if x and x >= clipLo and x <= clipHi and y >= clipLo and y <= clipHi then
      local c = count[s.index] or 1
      local f = first[s.index] or s.index
      local items = s.ref and s.ref.items
      -- numbers of one spot sit side by side, centred on it
      local total = 0
      for k = 1, c do total = total + NumberWidth(f + k - 1) end
      local at = -total / 2
      for k = 1, c do
        local num = f + k - 1
        local wk = NumberWidth(num)
        local m = GetMark()
        Place(m, x * w + (at + wk / 2) / scale, y * h, num, num == 1, num == 1 and gr or 1, num == 1 and gg or 1, num == 1 and gb or 1)
        at = at + wk
        m.stop, m.index = s.ref, num
        m.only = (c > 1 and items) and items[k] or nil
      end
    end
    if s.hearthFrom then
      local hx, hy = ToMap(mapID, s.hearthFrom)
      if hx and hx >= clipLo and hx <= clipHi and hy >= clipLo and hy <= clipHi then
        local m = GetMark()
        Place(m, hx * w, hy * h, "H", false, br, bg, bb)
        m.stop, m.index, m.only = nil, nil, nil
      end
    end
  end
end

SetupWorldMap = function()
  if overlay or not WorldMapFrame then return end
  local canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
  if not canvas then return end
  overlay = CreateFrame("Frame", "QuestRouteMapOverlay", canvas)
  overlay:SetAllPoints(canvas)
  overlay:SetFrameLevel((canvas:GetFrameLevel() or 1) + 20)
  -- Above the map's own icons and other addons' pins (they share the map's strata), so the numbers can be read.
  overlay:SetFrameStrata("FULLSCREEN_DIALOG")
  if hooksecurefunc then
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() QR.DrawMapRoute() end) end
  end
  WorldMapFrame:HookScript("OnShow", function() QR.DrawMapRoute() end)
  -- OpenMap: redraw when its stitched view moves or switches on and off
  local api = rawget(_G, "OpenMapAPI")
  if api and api.RegisterCallback then
    local owner = {}
    pcall(api.RegisterCallback, owner, "OpenMap_ViewChanged", function() QR.DrawMapRoute() end)
    pcall(api.RegisterCallback, owner, "OpenMap_StitchedChanged", function() QR.DrawMapRoute() end)
  end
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
    d = trail:CreateTexture(nil, "OVERLAY", nil, 2)
    d:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    d.edge = trail:CreateTexture(nil, "OVERLAY", nil, 1)
    d.edge:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    d.edge:SetVertexColor(0, 0, 0, 0.85)
    d.edge:SetPoint("CENTER", d, "CENTER")
    dots[dotN] = d
  end
  d:Show(); d.edge:Show()
  return d
end

-- Numbered stops on the minimap: 1 is the next stop. A stop beyond the minimap's reach sits on its
-- edge, toward the stop, a little dimmer.
local stopMarks = {}
local function GetStopMark(i)
  local m = stopMarks[i]
  if not m then
    m = { lab = MakeLabel(trail) }
    stopMarks[i] = m
  end
  return m
end

local function HideStopMarks()
  for _, m in ipairs(stopMarks) do LabelHide(m.lab) end
end

local MAX_MINIMAP_NUMBERS = 8

local function DrawStopNumbers(p, screen, inside, radius, square)
  local route = QR.last and QR.last.route
  local list = route and route.stops
  if not list then return end
  local gr, gg, gb = RGB(Pal("gold", "ffd100"))
  local first, count = StepNumbers(list)
  local shown = 0
  for i, s in ipairs(list) do
    if shown >= MAX_MINIMAP_NUMBERS then break end
    if s.x and s.cont == p.cont then
      local x, y = screen(s)
      local far = not inside(x, y)
      if far then
        local k = square and max(abs(x), abs(y)) or sqrt(x * x + y * y)
        if k > 0 then x, y = x * radius / k, y * radius / k end
      end
      local c = count[i]
      local total = 0
      for j = 1, c do total = total + NumberWidth(first[i] + j - 1) end
      local at = -total / 2
      for j = 1, c do
        if shown >= MAX_MINIMAP_NUMBERS then break end
        shown = shown + 1
        local num = first[i] + j - 1
        local wk = NumberWidth(num)
        local m = GetStopMark(shown)
        LabelPoint(m.lab, Minimap, x + at + wk / 2, y)
        if num == 1 then LabelLook(m.lab, num, true, gr, gg, gb, far and 0.7 or 1)
        else LabelLook(m.lab, num, false, 0.95, 0.96, 1, far and 0.7 or 1) end
        at = at + wk
      end
    end
  end
end

local function UpdateTrail()
  for i = 1, dotN do dots[i]:Hide(); dots[i].edge:Hide() end
  dotN = 0
  HideStopMarks()
  local wantTrail, wantStops = QR.Opt("showMinimapTrail"), QR.Opt("showMinimapStops")
  if not ((wantTrail or wantStops) and Minimap and Minimap:IsVisible()) then return end
  if QR.ContextHides and QR.ContextHides("trail") then return end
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

  if wantStops then DrawStopNumbers(p, screen, inside, radius, square) end
  if not wantTrail then return end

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
          local s = leg.stop == 1 and 7 or 5
          d:SetSize(s, s)
          d.edge:SetSize(s + 3, s + 3)
          d:ClearAllPoints()
          d:SetPoint("CENTER", Minimap, "CENTER", x, y)
          d:SetVertexColor(1, 0.84, 0.2, leg.stop == 1 and 1 or 0.8)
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
  if not overlay then
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self, _, name)
      if name == "Blizzard_WorldMap" or name == "OpenMap" then
        pcall(SetupWorldMap)
        if overlay then self:UnregisterAllEvents() end
      end
    end)
  end
end

function QR.RouteDrawingChanged()
  if QR.DrawMapRoute then pcall(QR.DrawMapRoute) end
end
