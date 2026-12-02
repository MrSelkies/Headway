-- Stand-ins for the world map canvas, line drawing, and minimap geometry.
C_Map.GetMapPosFromWorldPos = function(cont, v, map)
  local m = MAPS[map]; if not m or m.cont ~= cont then return nil end
  return map, { x = (v.x - m.ox) / m.w, y = (v.y - m.oy) / m.h }
end
LINES, MARKS = {}, {}
local function lineObj()
  local l = { shown = true }
  function l:SetThickness(t) self.t = t end
  function l:SetColorTexture(r, g, b, a) self.c = { r, g, b, a } end
  -- an end hangs from an anchor (its position is the anchor's) or sits at an offset
  function l:SetStartPoint(_, rel, x, y) self.x0, self.y0 = (rel and rel.px or 0) + (x or 0), (rel and rel.py or 0) + (y or 0) end
  function l:SetEndPoint(_, rel, x, y) self.x1, self.y1 = (rel and rel.px or 0) + (x or 0), (rel and rel.py or 0) + (y or 0) end
  function l:Show() self.shown = true end
  function l:Hide() self.shown = false end
  LINES[#LINES + 1] = l
  return l
end
CANVAS = CreateFrame("Frame", "MockCanvas")
rawset(CANVAS, "GetWidth", function() return 1000 end)
rawset(CANVAS, "GetHeight", function() return 700 end)
rawset(CANVAS, "GetFrameLevel", function() return 1 end)
MAP_ID, MAP_SHOWN = 1413, true
WorldMapFrame = {
  GetCanvas = function() return CANVAS end, GetMapID = function() return MAP_ID end,
  IsShown = function() return MAP_SHOWN end, HookScript = function() end, OnMapChanged = function() end,
}
WorldMapFrame.ScrollContainer = CreateFrame("Frame", "MockMapView")
rawset(WorldMapFrame.ScrollContainer, "GetCanvasScale", function() return 1 end)
local cf = CreateFrame
CreateFrame = function(kind, name, parent, ...)
  local f = cf(kind, name, parent, ...)
  rawset(f, "CreateLine", function() return lineObj() end)
  if name == "QuestRouteMapOverlay" then
    rawset(f, "GetWidth", function() return 1000 end); rawset(f, "GetHeight", function() return 700 end)
  end
  if name == "QuestRouteMapOverlay" then
    rawset(f, "CreateTexture", function()
      local t = {}
      for _, k in ipairs({ "Hide", "Show", "SetSize", "ClearAllPoints" }) do t[k] = function() end end
      function t:SetPoint(_, _, _, x, y) self.px, self.py = x, y end
      return t
    end)
    local lvl = 1
    rawset(f, "GetParent", function() return CANVAS end)
    rawset(f, "SetFrameLevel", function(_, l) lvl = l end)
    rawset(f, "GetFrameLevel", function() return lvl end)
    OVERLAY = f
  end
  if name == "QuestRouteMinimapTrail" then
    rawset(f, "CreateTexture", function()
      local t = { shown = true }
      function t:SetTexture() end
      function t:SetSize(w) self.size = w end
      function t:ClearAllPoints() end
      function t:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
      function t:SetVertexColor() end
      function t:Show() self.shown = true end
      function t:Hide() self.shown = false end
      DOTS[#DOTS + 1] = t
      return t
    end)
  end
  local pts = {}
  rawset(f, "SetPoint", function(self, a, rel, b, x, y) self.px, self.py = x, y end)
  rawset(f, "ClearAllPoints", function() end)
  return f
end
DOTS = {}
Minimap = CreateFrame("Minimap", "Minimap")
rawset(Minimap, "GetWidth", function() return 140 end)
rawset(Minimap, "GetZoom", function() return 0 end)
rawset(Minimap, "IsVisible", function() return true end)
rawset(Minimap, "GetFrameLevel", function() return 1 end)
rawset(Minimap, "GetCenter", function() return 500, 500 end)
rawset(Minimap, "GetEffectiveScale", function() return 1 end)
function IsIndoors() return false end
ROTATE = "0"
function GetCVar(k) if k == "rotateMinimap" then return ROTATE end end
function GetMinimapShape() return "ROUND" end
FACING = 0
function GetPlayerFacing() return FACING end
function UnitOnTaxi() return false end
function GetCursorPosition() return 600, 500 end
