-- Quest Route: minimap button.
-- Uses LibDataBroker + LibDBIcon when another addon (e.g. Questie) has loaded them, so minimap
-- button collectors and square minimaps handle it properly; otherwise draws its own button.

local _, ns = ...
local QR = ns.QR

local ICON = "Interface\\Icons\\INV_Misc_Map_01"
local NAME = "QuestRoute"

local function Settings()
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.minimap = QuestRouteDB.minimap or { hide = false, minimapPos = 200 }
  return QuestRouteDB.minimap
end

local function OnClick(button)
  if button == "MiddleButton" then
    QR.ToggleMapLines()
  elseif button == "RightButton" then
    QR.ToggleCompact()
  elseif IsShiftKeyDown and IsShiftKeyDown() then
    QR.ShowCopy()
  else
    QR.ToggleMain()
  end
end

local function NextStopLine()
  local last = QR.last
  if not (last and last.rows) then return nil end
  for _, row in ipairs(last.rows) do
    local t = QR.StripColors(row.text or "")
    if t:match("^1%. ") then return t:gsub("^1%. ", "") end
  end
  return nil
end

local function FillTooltip(tt)
  tt:AddLine("Quest Route")
  local nextStop = NextStopLine()
  if nextStop then tt:AddLine("Next: " .. nextStop, 1, 1, 1, true) end
  tt:AddLine(" ")
  tt:AddLine("Click: full window", 0.8, 0.8, 0.8)
  tt:AddLine("Right-click: compact tracker", 0.8, 0.8, 0.8)
  tt:AddLine("Shift-click: copy for Claude", 0.8, 0.8, 0.8)
  tt:AddLine("Middle-click: map lines " .. (QR.MapLinesOn and QR.MapLinesOn() and "off" or "on"), 0.8, 0.8, 0.8)
  tt:AddLine("Drag: move this button", 0.8, 0.8, 0.8)
end

------------------------------------------------------------------------------------------
-- Own button, used when LibDBIcon isn't available
------------------------------------------------------------------------------------------

local ownButton
local function PositionOwn()
  local s = Settings()
  local angle = math.rad(s.minimapPos or 200)
  local x, y = math.cos(angle), math.sin(angle)
  local radius = (Minimap:GetWidth() / 2) + 5
  local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
  if shape == "SQUARE" then
    -- Push the point out to the square's edge instead of the circle's.
    local m = math.max(math.abs(x), math.abs(y))
    if m > 0 then x, y = x / m, y / m end
    radius = (Minimap:GetWidth() / 2) + 2
  end
  ownButton:ClearAllPoints()
  ownButton:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end

local function CreateOwnButton()
  local b = CreateFrame("Button", "QuestRouteMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("TOPLEFT", 7, -5)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(17, 17)
  icon:SetTexture(ICON)
  icon:SetPoint("TOPLEFT", 7, -6)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  b:SetScript("OnClick", function(_, button) OnClick(button) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    FillTooltip(GameTooltip)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnDragStart", function(self)
    GameTooltip:Hide()
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      px, py = px / scale, py / scale
      local atan2 = math.atan2 or atan2
      Settings().minimapPos = math.deg(atan2(py - my, px - mx)) % 360
      PositionOwn()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

  ownButton = b
  PositionOwn()
  if Settings().hide then b:Hide() end
end

------------------------------------------------------------------------------------------
-- Setup and the /qr minimap toggle
------------------------------------------------------------------------------------------

local DBI
function QR.SetupMinimapButton()
  if DBI or ownButton then return end
  local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
  local icon = LibStub and LibStub("LibDBIcon-1.0", true)
  if LDB and icon then
    local ok = pcall(function()
      local obj = LDB:NewDataObject(NAME, {
        type = "launcher",
        text = "Quest Route",
        icon = ICON,
        OnClick = function(_, button) OnClick(button) end,
        OnTooltipShow = function(tt) FillTooltip(tt) end,
      })
      icon:Register(NAME, obj, Settings())
    end)
    if ok then DBI = icon return end
  end
  CreateOwnButton()
end

function QR.ToggleMinimapButton()
  local s = Settings()
  s.hide = not s.hide
  if DBI then
    if s.hide then DBI:Hide(NAME) else DBI:Show(NAME) end
  elseif ownButton then
    if s.hide then ownButton:Hide() else ownButton:Show() end
  end
  print("|cff40ff40Quest Route:|r minimap button " .. (s.hide and "hidden. Type /qr minimap to show it again." or "shown."))
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() QR.SetupMinimapButton() end)
