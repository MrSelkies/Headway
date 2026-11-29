-- Quest Route: windows, map pins, slash commands and refresh timing.
-- Everything here displays information. The only things it changes are a map pin / arrow
-- when you click Pin, and its own saved settings.

local _, ns = ...
local QR = ns.QR

local main, compact, copyFrame
local mainChild, mainScroll, mainStatus
local mainRows, compactRows = {}, {}
local ticker, pending = nil, false

------------------------------------------------------------------------------------------
-- Map pins
------------------------------------------------------------------------------------------

local function Say(msg) print("|cff40ff40Quest Route:|r " .. msg) end

local function TryUserWaypoint(uiMap, x, y)
  if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then return false end
  if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(uiMap) then return false end
  local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(uiMap, x, y))
  if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
  end
  return ok
end

local function PinKey(pin)
  if not (pin and pin.uiMap and pin.zx) then return nil end
  return pin.uiMap .. ":" .. math.floor(pin.zx * 10 + 0.5) .. ":" .. math.floor(pin.zy * 10 + 0.5)
end

-- Is this the pin we set last, and is it still there? (You may have removed it on the map.)
function QR.IsPinActive(pin)
  local a = QR.activePin
  if not (a and PinKey(pin) == a.key) then return false end
  if a.via == "map" and C_Map and C_Map.HasUserWaypoint then
    local ok, has = pcall(C_Map.HasUserWaypoint)
    if ok and not has then QR.activePin = nil; return false end
  end
  return true
end

function QR.ClearWaypoint(silent)
  local a = QR.activePin
  if a and a.via == "tomtom" and TomTom and TomTom.RemoveWaypoint and QR.tomUid then
    pcall(TomTom.RemoveWaypoint, TomTom, QR.tomUid)
    QR.tomUid = nil
  end
  if C_Map and C_Map.ClearUserWaypoint and (not a or a.via == "map") then
    pcall(C_Map.ClearUserWaypoint)
  end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint and (not a or a.via == "map") then
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false)
  end
  QR.activePin = nil
  if not silent then Say("Pin removed.") end
  if QR.UpdatePinButtons then QR.UpdatePinButtons() end
end

local SetWaypointRaw
function QR.SetWaypoint(pin)
  if not (pin and pin.uiMap and pin.zx) then return end
  if QR.activePin then QR.ClearWaypoint(true) end
  local via = SetWaypointRaw(pin)
  if via then
    local cont, wx, wy = QR.ToWorld(pin.uiMap, pin.zx / 100, pin.zy / 100)
    QR.activePin = { key = PinKey(pin), via = via, world = wx and { cont = cont, x = wx, y = wy } or nil,
      ids = pin.ids, kind = pin.kind, label = pin.label }
  end
  if QR.UpdatePinButtons then QR.UpdatePinButtons() end
end

function QR.TogglePin(pin, button)
  if button == "RightButton" or QR.IsPinActive(pin) then
    QR.ClearWaypoint()
  else
    QR.SetWaypoint(pin)
  end
end

SetWaypointRaw = function(pin)
  local x, y = pin.zx / 100, pin.zy / 100
  local where = string.format("%s %.0f, %.0f", QR.MapName(pin.uiMap) or "?", pin.zx, pin.zy)

  if TomTom and TomTom.AddWaypoint then
    if QR.tomUid and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, QR.tomUid) end
    local ok, uid = pcall(TomTom.AddWaypoint, TomTom, pin.uiMap, x, y,
      { title = pin.label or "Quest Route", crazy = true, from = "Quest Route" })
    if ok then
      QR.tomUid = uid
      Say("TomTom arrow set: " .. where .. ". Click Unpin (or right-click Pin) to remove it.")
      return "tomtom"
    end
  end

  if TryUserWaypoint(pin.uiMap, x, y) then
    Say("Map pin set: " .. where .. ". Click Unpin (or right-click Pin) to remove it.")
    return "map"
  end

  -- Some maps (cities, for example) don't accept pins: try the parent zone instead.
  if C_Map and C_Map.GetMapInfo and C_Map.GetMapPosFromWorldPos and C_Map.GetWorldPosFromMapPos and CreateVector2D then
    local info = C_Map.GetMapInfo(pin.uiMap)
    local parent = info and info.parentMapID
    if parent and parent > 0 then
      local okW, cont, world = pcall(C_Map.GetWorldPosFromMapPos, pin.uiMap, CreateVector2D(x, y))
      if okW and cont and world then
        local okP, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, world, parent)
        if okP and pos and pos.x >= 0 and pos.x <= 1 and pos.y >= 0 and pos.y <= 1 and TryUserWaypoint(parent, pos.x, pos.y) then
          Say("Map pin set on " .. (QR.MapName(parent) or "the zone map") .. " for " .. where .. ".")
          return "map"
        end
      end
    end
  end

  Say("This map doesn't accept pins. Head to " .. where .. ".")
  return nil
end

------------------------------------------------------------------------------------------
-- Auto-advance: once everything at the pinned stop is done (it drops off the route) and
-- you're there, the pin moves to the next stop.
------------------------------------------------------------------------------------------

local function StopStillThere(a, stops)
  for _, s in ipairs(stops) do
    if a.kind and s.kind == a.kind then return true end
    if a.ids then
      for _, it in ipairs(s.items or {}) do
        if it.q and a.ids[it.q.id] then return true end
      end
    end
  end
  return false
end

function QR.CheckAutoAdvance(result)
  if not QR.Opt("autoAdvance") then return end
  local a = QR.activePin
  if not (a and a.world and (a.ids or a.kind)) then return end
  local p = result.st.player
  if not (p and p.x) or p.cont ~= a.world.cont then return end
  if (QR.Dist(p, a.world) or 1e9) > 150 then return end
  if StopStillThere(a, result.route.stops) then return end
  for _, s in ipairs(result.route.stops) do
    if s.zx and s.uiMap and (QR.Dist(p, s) or 0) > 60 then
      local ids = {}
      for _, it in ipairs(s.items or {}) do if it.q and it.q.id then ids[it.q.id] = true end end
      QR.SetWaypoint({ uiMap = s.uiMap, zx = s.zx, zy = s.zy, label = s.label or QR.MapName(s.uiMap), ids = ids, kind = s.kind })
      return
    end
  end
  QR.ClearWaypoint(true)
end

------------------------------------------------------------------------------------------
-- Clicking a quest: quest log, or the map with Shift
------------------------------------------------------------------------------------------

local function QuestieModule(name)
  local loader = rawget(_G, "QuestieLoader")
  if not (loader and loader.ImportModule) then return nil end
  local ok, mod = pcall(loader.ImportModule, loader, name)
  return ok and mod or nil
end

local function OpenMapAt(uiMap)
  if not uiMap then return false end
  if C_Map and C_Map.OpenWorldMap then
    return pcall(C_Map.OpenWorldMap, uiMap)
  elseif WorldMapFrame then
    if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
    return pcall(WorldMapFrame.SetMapID, WorldMapFrame, uiMap)
  end
  return false
end

-- Debugging aid for quest clicks: /qr clickdebug
QR.clickDebug = false
local function Dbg(msg) if QR.clickDebug then Say("|cffaaaaaa[click]|r " .. msg) end end

function QR.ClickDebugInfo()
  local function has(x) return x and "yes" or "no" end
  Say("Click debug is " .. (QR.clickDebug and "ON" or "OFF") .. ". Your setup:")
  Say("  Questie: " .. has(rawget(_G, "QuestieLoader")) .. "   QuestLogFrame: " .. has(QuestLogFrame) ..
    "   QuestMapFrame: " .. has(QuestMapFrame) .. "   OpenToQuestDetails: " .. has(QuestMapFrame_OpenToQuestDetails))
  Say("  Quest log addons: QuestLogEx " .. has(QuestLogExFrame) .. ", ClassicQuestLog " .. has(ClassicQuestLog))
  local wm = WorldMapFrame
  Say("  World map maximized: " .. tostring(wm and wm.IsMaximized and wm:IsMaximized() or false) ..
    "   Controller mode: " .. tostring(InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() or false))
end

-- On the map-integrated quest log, opening a quest shows the map; the details panel can stay hidden
-- when the map is full screen or its quest panel is collapsed. Check, and open the details if needed.
local function EnsureQuestDetailsShown(questID)
  if not (QuestMapFrame and WorldMapFrame) then return end
  C_Timer.After(0.05, function()
    if InCombatLockdown and InCombatLockdown() then return end
    if not WorldMapFrame:IsShown() then return end
    local details = QuestMapFrame.DetailsFrame
    if details and details:IsVisible() then Dbg("quest details are showing") return end
    Dbg("map opened without the quest details: opening the quest panel")
    if WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized() and WorldMapFrame.Minimize then
      pcall(WorldMapFrame.Minimize, WorldMapFrame)
    end
    if not QuestMapFrame:IsShown() then
      if QuestMapFrame_Open then pcall(QuestMapFrame_Open, true)
      elseif QuestMapFrame_Show then pcall(QuestMapFrame_Show) end
    end
    if QuestMapFrame_ShowQuestDetails then pcall(QuestMapFrame_ShowQuestDetails, questID) end
    if details and not details:IsVisible() then
      Say("Opened your map, but couldn't show the quest's details panel. Type /qr clickdebug and send Sam the output.")
    end
  end)
end

function QR.OpenQuest(info, toMap)
  if not (info and info.id) then return end
  if InCombatLockdown and InCombatLockdown() then
    Say("Can't open that during combat.")
    return
  end
  -- Opening Blizzard panels from addon code in Forever's controller mode can crash the game.
  if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then
    Say("Opening the quest log or map from an addon is disabled in controller mode.")
    return
  end

  Dbg((toMap and "Shift-click (map)" or info.notInLog and "quest not in your log (map)" or "click (quest log)") .. " for quest " .. info.id)
  if toMap or info.notInLog then
    local tu = not info.notInLog and QuestieModule("TrackerUtils")
    if tu and tu.ShowQuestOnMap then
      local ok, shown = pcall(tu.ShowQuestOnMap, info.id)
      if ok and shown then return end
    end
    if info.where and OpenMapAt(info.where.uiMap) then return end
    Say("No map location for " .. (info.title or "that quest") .. ".")
    return
  end

  local tu, qdb = QuestieModule("TrackerUtils"), QuestieModule("QuestieDB")
  if tu and tu.ShowQuestLog and qdb and qdb.GetQuest then
    local okQ, quest = pcall(qdb.GetQuest, info.id)
    if okQ and quest and pcall(tu.ShowQuestLog, tu, quest) then
      Dbg("opened through Questie")
      if not (QuestLogExFrame or ClassicQuestLog or QuestLogFrame) then EnsureQuestDetailsShown(info.id) end
      return
    end
  end

  local logFrame = QuestLogExFrame or ClassicQuestLog or QuestLogFrame
  if QuestMapFrame_OpenToQuestDetails and not logFrame then
    Dbg("map-integrated quest log")
    pcall(QuestMapFrame_OpenToQuestDetails, info.id)
    EnsureQuestDetailsShown(info.id)
    return
  end
  Dbg("standalone quest log")
  local idx = (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(info.id))
    or (GetQuestLogIndexByID and GetQuestLogIndexByID(info.id))
  if idx and idx > 0 and logFrame then
    if not logFrame:IsShown() then ShowUIPanel(logFrame) end
    if QuestLog_SetSelection then pcall(QuestLog_SetSelection, idx)
    elseif SelectQuestLogEntry then pcall(SelectQuestLogEntry, idx) end
    if QuestLog_Update then pcall(QuestLog_Update) end
  else
    Say("Couldn't find " .. (info.title or "that quest") .. " in your quest log.")
  end
end

------------------------------------------------------------------------------------------
-- Row layout shared by both windows
------------------------------------------------------------------------------------------

local function GetRow(pool, parent, i, font)
  local row = pool[i]
  if not row then
    row = CreateFrame("Frame", nil, parent)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.text:SetPoint("TOPLEFT", 0, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetJustifyV("TOP")
    row.pin = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.pin:SetSize(48, 18)
    row.pin:SetPoint("TOPRIGHT", 0, 2)
    row.pin:SetText("Pin")
    row.pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.pin:SetScript("OnClick", function(self, button) QR.TogglePin(self.data, button) end)
    row.pin:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(QR.IsPinActive(self.data) and "Click: remove this pin" or "Click: pin this spot on your map")
      GameTooltip:AddLine("Right-click: remove any Quest Route pin", 0.8, 0.8, 0.8)
      GameTooltip:Show()
    end)
    row.pin:SetScript("OnLeave", function() GameTooltip:Hide() end)

    row.hl = row:CreateTexture(nil, "BACKGROUND")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, 0.08)
    row.hl:Hide()
    row:SetScript("OnMouseUp", function(self, button)
      if self.quest and button == "LeftButton" then QR.OpenQuest(self.quest, IsShiftKeyDown and IsShiftKeyDown()) end
    end)
    row:SetScript("OnEnter", function(self)
      if not self.quest then return end
      self.hl:Show()
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:AddLine(self.quest.title or "Quest")
      if self.quest.notInLog then
        GameTooltip:AddLine("Click: show where to pick it up on the map", 0.8, 0.8, 0.8)
      else
        GameTooltip:AddLine("Click: open in your quest log", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Shift-click: show it on the map", 0.8, 0.8, 0.8)
      end
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
      self.hl:Hide()
      GameTooltip:Hide()
    end)
    pool[i] = row
  end
  return row
end

local function Layout(pool, parent, rows, width, font)
  local y = 0
  for i, r in ipairs(rows) do
    local row = GetRow(pool, parent, i, font)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, -y)
    row:SetWidth(width)
    local fontObj = font and _G[font]
    if fontObj and row.text.SetFontObject then row.text:SetFontObject(fontObj) end
    row.text:SetWidth(r.pin and (width - 54) or width)
    row.text:SetText((r.text and r.text ~= "") and r.text or " ")
    local h = math.max(row.text:GetStringHeight() or 12, 12)
    if r.pin then
      row.pin.data = r.pin
      row.pin:SetText(QR.IsPinActive(r.pin) and "Unpin" or "Pin")
      row.pin:Show()
      h = math.max(h, 18)
    else
      row.pin.data = nil
      row.pin:Hide()
    end
    row.quest = r.quest
    row:EnableMouse(r.quest ~= nil)
    row:SetHeight(h)
    row:Show()
    y = y + h + 3
  end
  for i = #rows + 1, #pool do pool[i]:Hide() end
  return y
end

function QR.UpdatePinButtons()
  for _, pool in ipairs({ mainRows, compactRows }) do
    for _, row in ipairs(pool) do
      if row.pin and row.pin.data and row:IsShown() then
        row.pin:SetText(QR.IsPinActive(row.pin.data) and "Unpin" or "Pin")
      end
    end
  end
end

------------------------------------------------------------------------------------------
-- Refresh
------------------------------------------------------------------------------------------

local function MainWidth()
  if not main then return 430 end
  return math.max(260, (main:GetWidth() or 500) - 70)
end

local function CompactFont()
  local f = QR.Opt and QR.Opt("fontSize") or "normal"
  return f == "large" and "GameFontHighlight" or "GameFontHighlightSmall"
end

local function AnyShown()
  return (main and main:IsShown()) or (compact and compact:IsShown()) or (QR.ArrowShown and QR.ArrowShown())
end

local function Refresh()
  if not AnyShown() then return end
  local ok, result = pcall(QR.Compute)
  if not ok then
    local err = { { text = "|cffff5555Quest Route error:|r " .. tostring(result) },
      { text = "Please copy this message when reporting the problem." } }
    if main and main:IsShown() then
      mainChild:SetHeight(Layout(mainRows, mainChild, err, MainWidth(), QR.FontObject()) + 10)
      mainStatus:SetText("Error")
    end
    if compact and compact:IsShown() then
      compact:SetHeight(Layout(compactRows, compact.body, err, 300, CompactFont()) + 50)
    end
    return
  end
  QR.last = result
  if QR.RouteDrawingChanged then QR.RouteDrawingChanged() end
  if QR.CheckAutoAdvance then pcall(QR.CheckAutoAdvance, result) end
  if QR.SaveCharacter then pcall(QR.SaveCharacter, false, result) end
  if main and main:IsShown() then
    mainChild:SetHeight(Layout(mainRows, mainChild, result.rows, MainWidth(), QR.FontObject()) + 10)
    mainStatus:SetText("Updated " .. date("%H:%M:%S"))
  end
  if compact and compact:IsShown() then
    local rows = QR.RenderCompact(result.st, result.route, result.travel, result.verdict, result.dungeons)
    local h = Layout(compactRows, compact.body, rows, 300, CompactFont())
    compact:SetHeight(h + 54)
  end
end
QR.Refresh = Refresh

local function RequestRefresh()
  if pending or not AnyShown() then return end
  pending = true
  C_Timer.After(0.75, function()
    pending = false
    Refresh()
  end)
end
QR.RequestRefresh = RequestRefresh

local tickerRate
local function UpdateTicker()
  local rate = (QR.Opt and QR.Opt("refresh")) or 5
  if ticker and (not AnyShown() or tickerRate ~= rate) then
    ticker:Cancel()
    ticker = nil
  end
  if AnyShown() and not ticker then
    ticker = C_Timer.NewTicker(rate, Refresh) -- distances change as you move
    tickerRate = rate
  end
end

function QR.OnOptionsChanged()
  if QR.RouteDrawingChanged then QR.RouteDrawingChanged() end
  if QR.UpdateArrowVisibility then QR.UpdateArrowVisibility() end
  UpdateTicker()
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  Refresh()
  if QR.RefreshAlts then QR.RefreshAlts() end
end

------------------------------------------------------------------------------------------
-- Frames
------------------------------------------------------------------------------------------

local BACKDROP = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32,
  insets = { left = 8, right = 8, top = 8, bottom = 8 },
}

local function MakeFrame(name, w, h, key, defaultPoint)
  local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(w, h)
  f:SetFrameStrata("MEDIUM")
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    QuestRouteDB = QuestRouteDB or {}
    local point, _, relPoint, x, y = self:GetPoint(1)
    QuestRouteDB[key] = { point, relPoint, x, y }
  end)
  local pos = QuestRouteDB and QuestRouteDB[key]
  if pos then
    f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else
    f:SetPoint(defaultPoint[1], UIParent, defaultPoint[1], defaultPoint[2], defaultPoint[3])
  end
  if f.SetBackdrop then f:SetBackdrop(BACKDROP) end
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  return f
end

local function Button(parent, label, w, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  b:SetText(label)
  b:SetScript("OnClick", onClick)
  return b
end

local ShowCopy -- defined below

local function BuildMain()
  main = MakeFrame("QuestRouteFrame", 500, 540, "pos", { "RIGHT", -80, 0 })
  local title = main:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -14)
  title:SetText("Quest Route")

  local refresh = Button(main, "Refresh", 76, function() QR.ClearCache(); Refresh() end)
  refresh:SetPoint("BOTTOMLEFT", 14, 12)
  local compactBtn = Button(main, "Compact", 76, function() main:Hide(); QR.ShowCompact() end)
  compactBtn:SetPoint("LEFT", refresh, "RIGHT", 4, 0)
  local copyBtn = Button(main, "Copy for Claude", 116, function() ShowCopy() end)
  copyBtn:SetPoint("LEFT", compactBtn, "RIGHT", 4, 0)
  local altsBtn = Button(main, "Alts", 50, function() QR.ShowAlts() end)
  altsBtn:SetPoint("LEFT", copyBtn, "RIGHT", 4, 0)
  local optBtn = Button(main, "Options", 70, function() QR.ShowOptions() end)
  optBtn:SetPoint("LEFT", altsBtn, "RIGHT", 4, 0)
  mainStatus = main:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  mainStatus:SetPoint("TOPLEFT", 18, -18)
  local budgetBtn
  budgetBtn = Button(main, QR.BudgetLabel(), 100, function()
    QR.CycleBudget()
    budgetBtn:SetText(QR.BudgetLabel())
    Refresh()
  end)
  budgetBtn:SetPoint("TOPRIGHT", -34, -12)
  QR.budgetButton = budgetBtn

  mainScroll = CreateFrame("ScrollFrame", "QuestRouteScroll", main, "UIPanelScrollFrameTemplate")
  mainScroll:SetPoint("TOPLEFT", 16, -36)
  mainScroll:SetPoint("BOTTOMRIGHT", -34, 42)
  mainChild = CreateFrame("Frame", nil, mainScroll)
  mainChild:SetSize(MainWidth() + 6, 10)
  mainScroll:SetScrollChild(mainChild)

  -- Resizing: drag the grip in the bottom-right corner.
  local size = QuestRouteDB and QuestRouteDB.size
  if size then main:SetSize(size[1], size[2]) end
  main:SetResizable(true)
  if main.SetResizeBounds then
    main:SetResizeBounds(460, 300, 1200, 1200)
  else
    if main.SetMinResize then main:SetMinResize(460, 300) end
    if main.SetMaxResize then main:SetMaxResize(1200, 1200) end
  end
  local grip = CreateFrame("Button", nil, main)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -8, 8)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" then main:StartSizing("BOTTOMRIGHT") end
  end)
  grip:SetScript("OnMouseUp", function()
    main:StopMovingOrSizing()
    QuestRouteDB = QuestRouteDB or {}
    QuestRouteDB.size = { main:GetWidth(), main:GetHeight() }
    local point, _, relPoint, x, y = main:GetPoint(1)
    QuestRouteDB.pos = { point, relPoint, x, y }
  end)
  -- Re-wrap the text as the window changes size, using the last result (no recalculation).
  main:SetScript("OnSizeChanged", function()
    mainChild:SetWidth(MainWidth() + 6)
    if QR.last and QR.last.rows and main:IsShown() then
      mainChild:SetHeight(Layout(mainRows, mainChild, QR.last.rows, MainWidth(), QR.FontObject()) + 10)
    end
  end)

  -- Escape doesn't close the main window: it's a tracker you keep open while playing.
  main:SetScript("OnShow", function()
    QuestRouteDB = QuestRouteDB or {}
    QuestRouteDB.mode = "full"
    Refresh(); UpdateTicker()
  end)
  main:SetScript("OnHide", function() UpdateTicker() end)
  main:Hide()
end

local function BuildCompact()
  compact = MakeFrame("QuestRouteCompact", 330, 160, "compactPos", { "TOPRIGHT", -220, -220 })
  local title = compact:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  title:SetPoint("TOPLEFT", 14, -12)
  title:SetText("Quest Route: next stops")
  compact.body = CreateFrame("Frame", nil, compact)
  compact.body:SetPoint("TOPLEFT", 12, -28)
  compact.body:SetSize(306, 10)
  local full = Button(compact, "Full list", 70, function() compact:Hide(); QR.ShowMain() end)
  full:SetPoint("BOTTOMLEFT", 12, 10)
  local copyBtn = Button(compact, "Copy for Claude", 110, function() ShowCopy() end)
  copyBtn:SetPoint("LEFT", full, "RIGHT", 4, 0)
  compact:SetScript("OnShow", function()
    QuestRouteDB = QuestRouteDB or {}
    QuestRouteDB.mode = "compact"
    Refresh(); UpdateTicker()
  end)
  compact:SetScript("OnHide", function() UpdateTicker() end)
  compact:Hide()
end

local function BuildCopy()
  copyFrame = MakeFrame("QuestRouteCopy", 620, 460, "copyPos", { "CENTER", 0, 0 })
  copyFrame:SetFrameStrata("DIALOG")
  local title = copyFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -14)
  title:SetText("Copy for Claude: Ctrl+C (already selected), then paste into chat. Esc to close.")
  local sf = CreateFrame("ScrollFrame", "QuestRouteCopyScroll", copyFrame, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 16, -36)
  sf:SetPoint("BOTTOMRIGHT", -34, 16)
  local eb = CreateFrame("EditBox", nil, sf)
  eb:SetMultiLine(true)
  eb:SetAutoFocus(false)
  eb:SetFontObject(ChatFontNormal)
  eb:SetWidth(560)
  eb:SetScript("OnEscapePressed", function() copyFrame:Hide() end)
  sf:SetScrollChild(eb)
  copyFrame.eb = eb
  tinsert(UISpecialFrames, "QuestRouteCopy")
  copyFrame:Hide()
end


local altsFrame, altsChild, altsRows = nil, nil, {}
function QR.RefreshAlts()
  if not (altsFrame and altsFrame:IsShown()) then return end
  altsChild:SetHeight(Layout(altsRows, altsChild, QR.AltRows(), 380, QR.FontObject()) + 10)
end

function QR.ShowAlts()
  if QR.SaveCharacter then pcall(QR.SaveCharacter, true) end
  if not altsFrame then
    altsFrame = MakeFrame("QuestRouteAlts", 440, 420, "altsPos", { "CENTER", 0, 0 })
    local title = altsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -14)
    title:SetText("Quest Route: your characters")
    local sf = CreateFrame("ScrollFrame", "QuestRouteAltsScroll", altsFrame, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 16, -36)
    sf:SetPoint("BOTTOMRIGHT", -34, 16)
    altsChild = CreateFrame("Frame", nil, sf)
    altsChild:SetSize(386, 10)
    sf:SetScrollChild(altsChild)
    tinsert(UISpecialFrames, "QuestRouteAlts")
    altsFrame:SetScript("OnShow", function() QR.RefreshAlts() end)
    altsFrame:Hide()
  end
  if altsFrame:IsShown() then altsFrame:Hide() else altsFrame:Show() end
end

ShowCopy = function()
  if not copyFrame then BuildCopy() end
  local ok, result = pcall(QR.Compute)
  local text
  if ok then
    local ok2, t = pcall(QR.ExportText, result.st, result.route, result.travel, result.verdict, result.rows)
    text = ok2 and t or ("Quest Route export error: " .. tostring(t))
  else
    text = "Quest Route error: " .. tostring(result)
  end
  copyFrame.eb:SetText(text)
  copyFrame:Show()
  copyFrame.eb:SetFocus()
  copyFrame.eb:HighlightText()
end
QR.ShowCopy = ShowCopy

function QR.ShowMain()
  if not main then BuildMain() end
  if compact then compact:Hide() end
  main:Show()
end

function QR.ShowCompact()
  if not compact then BuildCompact() end
  if main then main:Hide() end
  compact:Show()
end

function QR.ToggleMain()
  if main and main:IsShown() then main:Hide() else QR.ShowMain() end
end

function QR.ToggleCompact()
  if compact and compact:IsShown() then compact:Hide() else QR.ShowCompact() end
end

local function HideAll()
  if main then main:Hide() end
  if compact then compact:Hide() end
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.mode = nil
end

------------------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------------------

SLASH_QUESTROUTE1 = "/qr"
SLASH_QUESTROUTE2 = "/questroute"
SlashCmdList.QUESTROUTE = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "reset" then
    QuestRouteDB = QuestRouteDB or {}
    QuestRouteDB.pos, QuestRouteDB.compactPos, QuestRouteDB.copyPos, QuestRouteDB.size = nil, nil, nil, nil
    Say("Window positions reset. They'll move back after /reload.")
  elseif msg == "refresh" then
    QR.ClearCache()
    if not AnyShown() then QR.ShowMain() else Refresh() end
  elseif msg == "compact" or msg == "mini" then
    QR.ShowCompact()
  elseif msg == "full" then
    QR.ShowMain()
  elseif msg == "copy" or msg == "export" then
    ShowCopy()
  elseif msg:match("^budget") then
    local arg = msg:match("^budget%s+(%S+)")
    local n = tonumber(arg or "")
    if arg == "off" or n == 0 then QR.SetOpt("budget", 0)
    elseif n and n > 0 then QR.SetOpt("budget", math.floor(n))
    else Say("Usage: /qr budget 45  (minutes)  or  /qr budget off") return end
    if QR.budgetButton then QR.budgetButton:SetText(QR.BudgetLabel()) end
    Say((QR.Opt("budget") or 0) > 0 and ("Planning for " .. QR.Opt("budget") .. " minutes.") or "No time limit.")
    Refresh()
  elseif msg == "mark" or msg == "mark turnin" then
    QR.MarkCommand(msg == "mark turnin" and "turnin" or nil)
  elseif msg == "maproute" or msg == "map" then
    QR.SetOpt("showMapRoute", not QR.Opt("showMapRoute"))
    Say("Route on the world map " .. (QR.Opt("showMapRoute") and "on." or "off."))
    QR.RouteDrawingChanged()
  elseif msg == "trail" then
    QR.SetOpt("showMinimapTrail", not QR.Opt("showMinimapTrail"))
    Say("Minimap trail " .. (QR.Opt("showMinimapTrail") and "on." or "off."))
  elseif msg == "arrow" then
    QR.ToggleArrow()
    UpdateTicker()
    Refresh()
  elseif msg == "clickdebug" then
    QR.clickDebug = not QR.clickDebug
    QR.ClickDebugInfo()
    if QR.clickDebug then Say("Now click a quest in the Quest Route window; each step will print here.") end
  elseif msg == "alts" then
    QR.ShowAlts()
  elseif msg == "options" or msg == "config" or msg == "settings" then
    QR.ShowOptions()
  elseif msg == "minimap" then
    if QR.ToggleMinimapButton then QR.ToggleMinimapButton() end
  elseif msg == "help" then
    Say("/qr (toggle)  /qr compact  /qr full  /qr copy  /qr alts  /qr options  /qr budget 45  /qr mark  /qr arrow  /qr maproute  /qr trail  /qr minimap  /qr refresh  /qr reset")
  else
    if AnyShown() then HideAll() else QR.ShowMain() end
  end
end

------------------------------------------------------------------------------------------
-- Keybindings (Esc > Options > Keybindings > AddOns > Quest Route)
------------------------------------------------------------------------------------------

BINDING_HEADER_QUESTROUTE = "Quest Route"
BINDING_NAME_QUESTROUTE_TOGGLE = "Toggle full window"
BINDING_NAME_QUESTROUTE_COMPACT = "Toggle compact tracker"
BINDING_NAME_QUESTROUTE_COPY = "Copy for Claude"
BINDING_NAME_QUESTROUTE_PINNEXT = "Pin the next stop"
BINDING_NAME_QUESTROUTE_ARROW = "Show or hide the arrow"

function QR.PinNext()
  local stops = QR.last and QR.last.route and QR.last.route.stops
  local s = stops and stops[1]
  if not (s and s.uiMap and s.zx) then Say("No stop to pin yet. Open the window once first.") return end
  local ids = {}
  for _, it in ipairs(s.items or {}) do if it.q and it.q.id then ids[it.q.id] = true end end
  QR.SetWaypoint({ uiMap = s.uiMap, zx = s.zx, zy = s.zy, label = s.label or QR.MapName(s.uiMap), ids = ids, kind = s.kind })
end

------------------------------------------------------------------------------------------
-- Events: refresh triggers, plus learning flight paths, hearth and deaths
------------------------------------------------------------------------------------------

if hooksecurefunc and TakeTaxiNode then
  hooksecurefunc("TakeTaxiNode", function(index) QR.OnTakeTaxiNode(index) end)
end

local events = CreateFrame("Frame")
for _, e in ipairs({
  "PLAYER_LOGIN", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "PLAYER_EQUIPMENT_CHANGED",
  "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "TAXIMAP_OPENED",
  "HEARTHSTONE_BOUND", "PLAYER_DEAD", "PLAYER_CONTROL_GAINED", "GROUP_ROSTER_UPDATE", "GUILD_ROSTER_UPDATE",
  "CHAT_MSG_ADDON", "TRAINER_SHOW", "QUEST_TURNED_IN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "UPDATE_INVENTORY_DURABILITY", "BAG_UPDATE",
}) do
  events:RegisterEvent(e)
end
events:SetScript("OnEvent", function(_, event, ...)
  if event == "CHAT_MSG_ADDON" then
    pcall(QR.OnAddonMessage, ...)
    return
  elseif event == "PLAYER_LOGIN" then
    QuestRouteDB = QuestRouteDB or {}
    QR.CharDB()
    pcall(QR.ApplyOptions)
    pcall(QR.PartyInit)
    pcall(QR.OnXPUpdate)
    if Questie and Questie.API and Questie.API.RegisterOnReady then
      pcall(Questie.API.RegisterOnReady, function()
        QR.ClearCache()
        if QR.ClearPickupCache then QR.ClearPickupCache() end
        if QR.BuildDungeonIndex then pcall(QR.BuildDungeonIndex, RequestRefresh) end
        if QR.BuildRewardIndex then pcall(QR.BuildRewardIndex, RequestRefresh) end
        if QR.BuildChainIndex then pcall(QR.BuildChainIndex, function() QR.ClearCache(); if QR.ClearZoneCache then QR.ClearZoneCache() end; RequestRefresh() end) end
        RequestRefresh()
        pcall(QR.PartyRequest)
      end)
    end
    C_Timer.After(5, function() pcall(QR.SaveCharacter, true) end)
    -- Watch for walking in and out of capitals, to learn where their gates are.
    C_Timer.NewTicker(2, function() pcall(QR.TrackCityExits) end)
    C_Timer.After(3, function() pcall(QR.LearnHearth, false) end)
    -- The arrow keeps the route fresh even with both windows closed.
    pcall(QR.UpdateArrowVisibility)
    pcall(QR.SetupRouteDrawing)
    UpdateTicker()
    C_Timer.After(2, Refresh)
    if QuestRouteDB.mode == "compact" then QR.ShowCompact()
    elseif QuestRouteDB.mode == "full" then QR.ShowMain() end
    return
  elseif event == "TAXIMAP_OPENED" then
    pcall(QR.LearnTaxiMap)
  elseif event == "HEARTHSTONE_BOUND" then
    C_Timer.After(1, function() pcall(QR.LearnHearth, true); RequestRefresh() end)
    return
  elseif event == "PLAYER_DEAD" then
    pcall(QR.RecordDeath)
  elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
    C_Timer.After(0.2, function() pcall(QR.OnXPUpdate) end)
  elseif event == "TRAINER_SHOW" then
    pcall(QR.OnTrainerShow)
  elseif event == "QUEST_TURNED_IN" then
    pcall(QR.OnQuestTurnedIn, ...)
  elseif event == "PLAYER_LOGOUT" then
    if not QR.last then pcall(function() QR.last = QR.Compute() end) end
    pcall(QR.SaveCharacter, true)
    return
  elseif event == "QUEST_LOG_UPDATE" then
    pcall(QR.PartyBroadcast)
    pcall(QR.OnQuestProgress)
  elseif event == "GROUP_ROSTER_UPDATE" then
    pcall(QR.PartyPrune)
    pcall(QR.PartyBroadcast, true)
  elseif event == "PLAYER_CONTROL_GAINED" then
    C_Timer.After(1, function() pcall(QR.OnLanded); RequestRefresh() end)
    return
  elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA" then
    pcall(QR.LearnHearth, false)
  end
  RequestRefresh()
end)
