-- Headway: minimap button.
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
  if IsAltKeyDown and IsAltKeyDown() then
    QR.ToggleArrow()
  elseif button == "MiddleButton" then
    QR.ToggleMapLines()
  elseif button == "RightButton" then
    QR.ToggleCompact()
  elseif IsShiftKeyDown and IsShiftKeyDown() then
    QR.ShowCopy()
  else
    QR.ToggleMain()
  end
end

local function Version()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
  local ok, v = pcall(get, NAME, "Version")
  return ok and v or nil
end

local ICONS = "Interface\\AddOns\\QuestRoute\\Media\\Icons\\"
local function Icon(name, path) return "|T" .. (path or (ICONS .. name)) .. ":14:14:0:0|t " end

local KIND = { trainer = "Class trainer", repair = "Repair", vendor = "Sell junk", ah = "Auction house" }
local function StopName(s)
  if s.kind then return (KIND[s.kind] or s.kind) .. (s.label and (": " .. s.label) or "") end
  if s.label then return s.label end
  local it = s.items and s.items[1]
  local name = it and it.q and it.q.title or "Next stop"
  if s.items and #s.items > 1 then name = name .. " +" .. (#s.items - 1) end
  return name
end

local function Where(s)
  local z = QR.MapName(s.uiMap) or ""
  return (s.zx and s.zy) and string.format("%s %.0f, %.0f", z, s.zx, s.zy) or z
end

local function How(s)
  local t = s.travel
  if not t then return nil end
  local time = (t.time and t.time >= 60) and ("~" .. QR.FormatTime(t.time)) or "<1 min"
  if t.mode == "fly" then return "fly, " .. time end
  if t.mode == "hearth" or t.mode == "hearth+fly" then return "hearth, " .. time end
  return "walk, " .. time
end

-- Gold section titles, white text, grey details, blue click keys (like the game's own tooltips).
local GOLD, WHITE, GREY, BLUE, ORANGE, GREEN = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.62, 0.62, 0.62 }, { 0.3, 0.7, 1 },
  { 1, 0.6, 0.2 }, { 0.5, 0.85, 0.5 }
local function Section(tt, title) tt:AddLine(" "); tt:AddLine(title, GOLD[1], GOLD[2], GOLD[3]) end

local function FillTooltip(tooltip)
  -- some button collectors hand over a simpler tooltip without two columns: fall back to one
  local tt = tooltip
  if not tooltip.AddDoubleLine then
    tt = setmetatable({ AddDoubleLine = function(_, a, b, r, g, bl)
      tooltip:AddLine((a or "") .. ((b and b ~= "") and ("   |cff9e9e9e" .. b .. "|r") or ""), r, g, bl)
    end }, { __index = function(_, k) local f = tooltip[k]; return f and function(_, ...) return f(tooltip, ...) end end })
  end
  local v = Version()
  tt:AddDoubleLine("Headway", v and ("v" .. v) or "", GOLD[1], GOLD[2], GOLD[3], GREY[1], GREY[2], GREY[3])
  local last = QR.last
  local r = last and last.route
  local stops = r and r.stops or {}

  local paused = QR.InstancePaused and QR.InstancePaused()
  if paused then
    tt:AddLine(Icon("clock") .. "Route paused in " .. paused, GREY[1], GREY[2], GREY[3])
  end

  -- what's next
  local s1 = stops[1]
  if s1 then
    Section(tt, "Next stop")
    tt:AddDoubleLine(Icon("dot") .. StopName(s1), How(s1) or "", WHITE[1], WHITE[2], WHITE[3], GREY[1], GREY[2], GREY[3])
    tt:AddLine("    " .. Where(s1), GREY[1], GREY[2], GREY[3])
  elseif last then
    Section(tt, "Next stop")
    tt:AddLine("Nothing routable right now", GREY[1], GREY[2], GREY[3])
  end

  -- the plan
  if #stops > 0 then
    Section(tt, "Today's route")
    local xp = 0
    for _, s in ipairs(stops) do
      for _, it in ipairs(s.items or {}) do
        if it.q.bucket ~= "pickup" and not it.q.projected and it.q.xp then xp = xp + it.q.xp end
      end
    end
    local t = last.travel and last.travel.routeTime or 0
    local st = last.st or {}
    local levels = (st.xpMax and st.xpMax > 0 and xp > 0) and string.format("+%.1f levels", xp / st.xpMax) or ""
    tt:AddDoubleLine(#stops .. " stops" .. (t > 0 and ("  -  ~" .. QR.FormatTime(t)) or ""), levels,
      WHITE[1], WHITE[2], WHITE[3], GREEN[1], GREEN[2], GREEN[3])
    for k, s in ipairs(stops) do
      if s.ding then
        tt:AddLine(Icon("trend") .. "Level " .. s.ding .. " at stop " .. k .. (s.eta and (" (~" .. QR.FormatTime(s.eta) .. ")") or ""),
          GREY[1], GREY[2], GREY[3])
        break
      end
    end
    local style = ({ efficient = "Standard", chill = "Chill", group = "Group" })[(QR.Opt and QR.Opt("routeStyle")) or "efficient"] or "Standard"
    local budget = QR.Opt and QR.Opt("budget") or 0
    tt:AddLine(style .. (budget > 0 and ("  -  " .. budget .. " min budget") or ""), GREY[1], GREY[2], GREY[3])
  end

  -- anything urgent
  local pri = {}
  if last and last.verdict and last.verdict.level == "high" then pri[#pri + 1] = "Gear first" end
  for _, d in ipairs(last and last.dungeons or {}) do
    if d.level == "high" then pri[#pri + 1] = d.name .. ": worth a group" end
  end
  for _, b in ipairs(QR.GSBagUpgrades and QR.GSBagUpgrades() or {}) do pri[#pri + 1] = "Equip " .. b.name end
  local talentText = QR.TalentReminder and QR.TalentReminder()
  if talentText then pri[#pri + 1] = talentText end
  if #pri > 0 then
    Section(tt, "High priority")
    for i = 1, math.min(3, #pri) do tt:AddLine(Icon("alert") .. pri[i], ORANGE[1], ORANGE[2], ORANGE[3]) end
  end

  -- this session
  local sum = QR.SessionSummary and QR.SessionSummary()
  if sum and sum.xp > 0 then
    Section(tt, "This session")
    tt:AddDoubleLine("+" .. QR.FormatNumber(sum.xp) .. " xp" .. (sum.stops > 0 and ("  -  " .. sum.stops .. " stops") or ""),
      QR.FormatTime(sum.time), WHITE[1], WHITE[2], WHITE[3], GREY[1], GREY[2], GREY[3])
  end

  -- what the clicks do
  tt:AddLine(" ")
  local lines = QR.MapLinesOn and QR.MapLinesOn()
  local keys = {
    { "Left-click", "Open Headway" },
    { "Right-click", "Compact tracker" },
    { "Middle-click", lines and "Hide map lines" or "Show map lines" },
    { "Shift-click", "Copy for Claude" },
    { "Alt-click", (QR.Opt and QR.Opt("showArrow")) and "Hide quest arrow" or "Show quest arrow" },
    { "Drag", "Move this button" },
  }
  for _, k in ipairs(keys) do
    tt:AddDoubleLine(k[1], k[2], BLUE[1], BLUE[2], BLUE[3], WHITE[1], WHITE[2], WHITE[3])
  end
end
QR.FillMinimapTooltip = FillTooltip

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
-- Setup and the /hw minimap toggle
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
        text = "Headway",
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
  print("|cff40ff40Headway:|r minimap button " .. (s.hide and "hidden. Type /hw minimap to show it again." or "shown."))
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() QR.SetupMinimapButton() end)
