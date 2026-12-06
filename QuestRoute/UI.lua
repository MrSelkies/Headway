-- Headway: windows, map pins, slash commands and refresh timing.
-- Everything here displays information. The only things it changes are a map pin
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

local function Say(msg) print("|cff40ff40Headway:|r " .. msg) end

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

-- The map pin itself outlives a /reload, but QR.activePin doesn't: without a note of where
-- Headway's own pin was, the pin left over from before the reload looked like one of yours, and
-- auto-pin stopped for good (Sam, 5 Dec). The note is the pin as the game holds it.
local function GamePin()
  if not (C_Map and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint) then return nil end
  local ok, has = pcall(C_Map.HasUserWaypoint)
  if not (ok and has) then return nil end
  local ok2, p = pcall(C_Map.GetUserWaypoint)
  local pos = ok2 and p and (p.position or p)
  if not (p and p.uiMapID and pos and pos.x) then return nil end
  return { uiMap = p.uiMapID, x = pos.x, y = pos.y }
end

local function NotePin(auto)
  local db = QR.CharDB and QR.CharDB()
  if not db then return end
  local g = auto ~= nil and GamePin() or nil
  db.lastPin = g and { uiMap = g.uiMap, x = g.x, y = g.y, auto = auto or nil } or nil
end

-- The map pin is the one Headway set by itself before a reload.
local function LeftoverAutoPin()
  local db = QR.CharDB and QR.CharDB()
  local n, g = db and db.lastPin, GamePin()
  return n and n.auto and g and n.uiMap == g.uiMap and math.abs(n.x - g.x) < 0.0005 and math.abs(n.y - g.y) < 0.0005
end

function QR.ClearWaypoint(silent)
  local a = QR.activePin
  if C_Map and C_Map.ClearUserWaypoint and (not a or a.via == "map") then
    pcall(C_Map.ClearUserWaypoint)
  end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint and (not a or a.via == "map") then
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false)
  end
  QR.activePin = nil
  NotePin(nil)
  if not silent then Say("Pin removed.") end
  if QR.UpdatePinButtons then QR.UpdatePinButtons() end
end

local SetWaypointRaw
-- quiet: no chat line (pins Headway sets by itself). auto: Headway set it, so it may move it.
function QR.SetWaypoint(pin, quiet, auto)
  if not (pin and pin.uiMap and pin.zx) then return end
  if QR.activePin then QR.ClearWaypoint(true) end
  local via = SetWaypointRaw(pin, quiet)
  if via then
    local cont, wx, wy = QR.ToWorld(pin.uiMap, pin.zx / 100, pin.zy / 100)
    QR.activePin = { key = PinKey(pin), via = via, world = wx and { cont = cont, x = wx, y = wy } or nil,
      ids = pin.ids, kind = pin.kind, label = pin.label, taxiAt = pin.taxiAt, auto = auto }
    if via == "map" then NotePin(auto and true or false) end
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

-- Pins are the game's own map pin, nothing else. (Headway used to send them to TomTom when a global
-- TomTom existed; Shortest Path Forever defines one when TomTom isn't installed, so pins started its
-- journeys and said "TomTom arrow set" to players without TomTom. TomTom was never part of Headway:
-- removed, Sam 4 Dec. Shortest Path Forever still plans a journey to the game's map pin by itself,
-- with its "Route to your map pin" setting.)
SetWaypointRaw = function(pin, quiet)
  local Say = quiet and function() end or Say
  local x, y = pin.zx / 100, pin.zy / 100
  local where = string.format("%s %.0f, %.0f", QR.MapName(pin.uiMap) or "?", pin.zx, pin.zy)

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
  -- the vendor pin from the Bags line stays until your bags have room again
  -- the flight master pin stays until you've learned a new flight path there
  if a.kind == "flightMaster" then
    local known = QR.KnownTaxi and #(QR.KnownTaxi() or {}) or 0
    return known <= (a.taxiAt or 0)
  end
  if a.kind == "sellJunk" then
    local free = QR.FreeBagSlots and QR.FreeBagSlots()
    return free ~= nil and free <= (QR.serviceRules.bagsWarnAt or 5)
  end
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

-- Which stop this is, steady while its centre shifts a little as objectives get done.
local function StopKey(s)
  local ids = {}
  for _, it in ipairs(s.items or {}) do if it.q and it.q.id then ids[#ids + 1] = it.q.id end end
  table.sort(ids)
  if #ids > 0 then return (s.kind or "") .. ":" .. table.concat(ids, ",") end
  return (s.kind or "") .. "@" .. s.uiMap .. ":" .. math.floor(s.zx + 0.5) .. ":" .. math.floor(s.zy + 0.5)
end

local function StopPin(s)
  local ids = {}
  for _, it in ipairs(s.items or {}) do if it.q and it.q.id then ids[it.q.id] = true end end
  return { uiMap = s.uiMap, zx = s.zx, zy = s.zy, label = s.label or QR.MapName(s.uiMap), ids = ids, kind = s.kind }
end

-- Auto-pin: whenever the route's first stop changes, pin it (quietly). A pin you set yourself, or
-- your own map waypoint, is left alone; once you've unpinned a stop it stays unpinned until the
-- route moves on. Returns true when it handled the pin.
function QR.CheckAutoPin(result)
  if not QR.Opt("autoPin") then return false end
  local a = QR.activePin
  if a and not a.auto then return false end -- yours: auto-advance moves it when you get there
  if a and a.via == "map" and C_Map and C_Map.HasUserWaypoint then
    local ok, has = pcall(C_Map.HasUserWaypoint)
    if ok and not has then QR.activePin, a = nil, nil end -- removed on the map
  end
  if not a and C_Map and C_Map.HasUserWaypoint then
    local ok, has = pcall(C_Map.HasUserWaypoint)
    -- a map waypoint of your own; Headway's own from before a reload is still Headway's
    if ok and has and not LeftoverAutoPin() then return true end
  end
  -- The step that's Now (Steps.lua): its own spot, so the pin is on the person or the mobs, and it
  -- moves on by itself as you finish each step. A step with no known spot gets no pin.
  local now = result.route and result.route.now
  if now and QR.StepSpot then
    local sp = QR.StepSpot(now, result.st and result.st.player)
    if not (sp and sp.uiMap and sp.zx) then
      if a then QR.ClearWaypoint(true) end
      QR.autoPinKey = "none:" .. tostring(now.key)
      return true
    end
    local key = "step:" .. tostring(now.key)
    if key == QR.autoPinKey then return true end -- pinned already, or you unpinned it
    local ids = {}
    for _, it in ipairs(now.items or {}) do if it.q and it.q.id then ids[it.q.id] = true end end
    QR.SetWaypoint({ uiMap = sp.uiMap, zx = sp.zx, zy = sp.zy, label = now.name, ids = ids, step = now.key }, true, true)
    -- Remembered only once the pin is really there: the game can refuse a map pin for a moment
    -- (a new character's first seconds, a loading screen), and then the next refresh tries again.
    -- (A fresh Human's first step wasn't pinned until clicked; Sam, 4 Dec.)
    if QR.activePin then QR.autoPinKey = key end
    QuestRouteDB = QuestRouteDB or {}
    if QR.activePin and not QuestRouteDB.autoPinNoted and QR.ShowToast then
      QuestRouteDB.autoPinNoted = true
      pcall(QR.ShowToast, "Your next step is pinned", "Headway pins each step as you go. Turn this off in Options, under Map.", "pin", QR.Theme.gold)
    end
    return true
  end
  local s
  for _, st in ipairs(result.route and result.route.stops or {}) do
    if st.uiMap and st.zx then s = st break end
  end
  if not s then
    if a then QR.ClearWaypoint(true) end
    QR.autoPinKey = nil
    return true
  end
  local key = StopKey(s)
  if key == QR.autoPinKey then return true end -- pinned already, or you unpinned it
  QR.SetWaypoint(StopPin(s), true, true)
  if QR.activePin then QR.autoPinKey = key end -- (as above: try again next time if it didn't take)
  -- Once per account, the first time it happens: say what's going on and how to turn it off.
  QuestRouteDB = QuestRouteDB or {}
  if QR.activePin and not QuestRouteDB.autoPinNoted and QR.ShowToast then
    QuestRouteDB.autoPinNoted = true
    pcall(QR.ShowToast, "Your next stop is pinned", "Headway pins each new stop as you go. Turn this off in Options, under Map.", "pin", QR.Theme.gold)
  end
  return true
end

function QR.CheckAutoAdvance(result)
  if QR.CheckAutoPin(result) then return end
  if not QR.Opt("autoAdvance") then return end
  local a = QR.activePin
  if not (a and a.world and (a.ids or a.kind)) then return end
  local p = result.st.player
  if not (p and p.x) or p.cont ~= a.world.cont then return end
  if (QR.Dist(p, a.world) or 1e9) > 150 then return end
  if StopStillThere(a, result.route.stops) then return end
  for _, s in ipairs(result.route.stops) do
    if s.zx and s.uiMap and (QR.Dist(p, s) or 0) > 60 then
      -- with auto-pin on, from here on it's Headway's pin again
      QR.SetWaypoint(StopPin(s), nil, QR.Opt("autoPin") or nil)
      if QR.Opt("autoPin") then QR.autoPinKey = StopKey(s) end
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

-- Debugging aid for quest clicks: /hw clickdebug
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
      Say("Opened your map, but couldn't show the quest's details panel. Type /hw clickdebug and send Sam the output.")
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

-- Rows are drawn by Skin.lua (cards, stops, icons). A "view" keeps that window's frame pools.
local function Layout(view, parent, rows, width, _, opts)
  view.rows = view.rows or {}
  view.cards = view.cards or {}
  view.parent = parent
  local h = QR.LayoutRows(view, rows, width, opts)
  if view == mainRows and QR.SoonUpdateHearth then QR.SoonUpdateHearth() end
  return h
end

------------------------------------------------------------------------------------------
-- Clickable lines at the top of the main window: quest log, character window, hearth.
------------------------------------------------------------------------------------------

-- These lines open game windows and use your Hearthstone, so each gets a secure game button laid
-- over it (the same kind as an action bar or micro menu button). Your click goes straight to the
-- game's own code: Headway's code never opens these windows itself, which would "taint" them
-- (the character window then can't read your health, for one), and never uses an item itself.
-- Secure frames can't be moved during combat, so they step aside when combat starts and come
-- back after.
local HEARTHSTONE = 6948
local SECURE = {
  hearth = { attrs = { type = "item", item = "item:" .. HEARTHSTONE }, tip = function(info)
    info = info or {}
    return "Hearthstone" .. (info.bind and (": " .. info.bind) or ""),
      info.ready and "Click: use your Hearthstone" or ("On cooldown" .. (info.remaining and (": " .. QR.FormatTime(info.remaining)) or ""))
  end },
  character = { attrs = { type = "click", clickbutton = "CharacterMicroButton" },
    tip = function() return "Character", "Click: open your character window" end },
  questlog = { attrs = { type = "click", clickbutton = "QuestLogMicroButton" },
    tip = function() return "Quest log", "Click: open your quest log" end },
  bags = { attrs = { type = "click", clickbutton = "MainMenuBarBackpackButton" },
    tip = function() return "Bags", "Click: open your backpack" end },
}
-- the route's hearth line ("HEARTH to Splintertree Post, then..."): the same button, a second copy
SECURE.hearthLeg = { attrs = SECURE.hearth.attrs, tip = function(info)
  info = info or {}
  return "Hearthstone" .. (info.bind and (": " .. info.bind) or ""),
    info.ready and "Click to hearth" or ("On cooldown" .. (info.remaining and (": " .. QR.FormatTime(info.remaining)) or ""))
end }
local secureBtns = {}

-- A quest item to use ("use:<itemID>"): a secure item button, like the Hearth line. Your click
-- uses it, exactly as from your bags.
local function UseDef(key)
  local id = tonumber(key:match("^use:(%d+)$") or "")
  if not id then return nil end
  SECURE[key] = { attrs = { type = "item", item = "item:" .. id }, item = id, tip = function()
    return nil, "Click: use it"
  end }
  return SECURE[key]
end

local function SecureButton(key)
  if secureBtns[key] then return secureBtns[key] end
  local def = SECURE[key] or UseDef(key)
  if not (def and CreateFrame) then return nil end
  local a = def.attrs
  if a.clickbutton and not rawget(_G, a.clickbutton) then return nil end -- no such button in this client
  local ok, b = pcall(CreateFrame, "Button", "QuestRouteSecure_" .. key:gsub(":", "_"), UIParent, "SecureActionButtonTemplate")
  if not ok or not b then return nil end
  b:RegisterForClicks("AnyUp", "AnyDown")
  -- Left-click only ("type1", not "type", which answers every mouse button): a right-click on the
  -- row it covers must never use an item or the hearthstone.
  for k, v in pairs(a) do
    if k == "clickbutton" then b:SetAttribute(k, rawget(_G, v))
    elseif k == "type" then b:SetAttribute("type1", v)
    else b:SetAttribute(k, v) end
  end
  b:Hide()
  b:SetScript("OnEnter", function(self)
    if self.row and self.row.hl then self.row.hl:Show() end
    local t1, t2 = def.tip(self.info)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if def.item then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. def.item) end
    if t1 then GameTooltip:AddLine(t1) end
    if t2 then GameTooltip:AddLine(t2, 0.8, 0.8, 0.8) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self)
    if self.row and self.row.hl then self.row.hl:Hide() end
    GameTooltip:Hide()
  end)
  secureBtns[key] = b
  return b
end

local function InView(row)
  if not (row and row:IsShown() and main and main:IsShown() and mainScroll) then return false end
  local top, bottom = row:GetTop(), row:GetBottom()
  local sTop, sBottom = mainScroll:GetTop(), mainScroll:GetBottom()
  return (top and bottom and sTop and sBottom and top <= sTop + 1 and bottom >= sBottom - 1) and true or false
end

function QR.UpdateSecureButtons()
  if InCombatLockdown and InCombatLockdown() then return end
  local rowsBy = mainRows.secureRows or {}
  local keys = {}
  for key in pairs(SECURE) do keys[key] = true end
  for key in pairs(rowsBy) do keys[key] = true end
  for key in pairs(keys) do
    local row = rowsBy[key]
    local show = InView(row)
    local b = (show or secureBtns[key]) and SecureButton(key)
    if b then
      if show then
        b:ClearAllPoints()
        -- leave a line's pin button uncovered, so it stays clickable
        local pinShown = row.pin and row.pin:IsShown()
        b:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        b:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", pinShown and -24 or 0, 0)
        b:SetFrameStrata(main:GetFrameStrata() or "MEDIUM")
        b:SetFrameLevel((row:GetFrameLevel() or 1) + 5)
        b.row, b.info = row, row.secureInfo
        b:Show()
      else
        b:Hide(); b:ClearAllPoints(); b.row = nil
      end
    end
  end
end
QR.UpdateHearthButton = QR.UpdateSecureButtons

local function SoonUpdateHearth()
  if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(QR.UpdateSecureButtons) end)
  else pcall(QR.UpdateSecureButtons) end
end
QR.SoonUpdateHearth = SoonUpdateHearth

local hearthEv = CreateFrame("Frame")
hearthEv:RegisterEvent("PLAYER_REGEN_DISABLED")
hearthEv:RegisterEvent("PLAYER_REGEN_ENABLED")
hearthEv:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_DISABLED" then
    -- Before combat lockdown starts: hide them and let go of the rows. A secure button anchored to
    -- a row (even hidden) locks that row in combat, and the window couldn't lay itself out.
    for _, b in pairs(secureBtns) do b:Hide(); b:ClearAllPoints(); b.row = nil end
  else
    SoonUpdateHearth()
  end
end)

function QR.UpdatePinButtons()
  QR.RefreshPinIcons(mainRows.rows)
  QR.RefreshPinIcons(compactRows.rows)
end

------------------------------------------------------------------------------------------
-- Refresh
------------------------------------------------------------------------------------------

local function MainWidth()
  if not main then return 430 end
  return math.max(260, (main:GetWidth() or 500) - 46)
end

local COMPACT_W = 250
local function CompactFont()
  local f = QR.Opt and QR.Opt("fontSize") or "normal"
  return f == "large" and "GameFontHighlight" or "GameFontHighlightSmall"
end

local function AnyShown()
  -- With both windows closed the route still stays fresh while it's drawn on the map (the map
  -- lines, NPC tooltips and quest log notes read it).
  return (main and main:IsShown()) or (compact and compact:IsShown()) or (QR.MapLinesOn and QR.MapLinesOn()) or false
end

-- Errors are kept (not shown as pop-ups): /hw errors lists them.
QR.errors = {}
function QR.LogError(where, err)
  local msg = tostring(err)
  for _, e in ipairs(QR.errors) do
    if e.msg == msg then e.count = e.count + 1; e.time = date and date("%H:%M:%S") or ""; return end
  end
  table.insert(QR.errors, 1, { where = where, msg = msg, count = 1, time = date and date("%H:%M:%S") or "" })
  for i = #QR.errors, 21, -1 do QR.errors[i] = nil end
end

-- Everything after the plan is worked out runs in one frame, so each step is timed for /hw perf:
-- if the game hitches on a refresh, the slowest step shows up there.
local function Timed(name, fn, ...)
  if not fn then return end
  local t0 = debugprofilestop and debugprofilestop()
  pcall(fn, ...)
  if t0 then
    local dt = debugprofilestop() - t0
    local A = QR.perf.apply
    A.total = A.total + dt
    if dt > (A.steps[name] or 0) then A.steps[name] = dt end
  end
end

-- /hw profile: times every Headway function during the next refresh, then puts them back and
-- shows the slowest. Each time includes everything that function calls, so the list shows the
-- chain down to the step that's slow. Only for finding hitches; it costs a little while on.
local profiling
local function ProfileStart()
  if profiling then return end
  profiling = { orig = {}, ms = {}, calls = {}, max = {} }
  local skip = { MaybeYield = true, Refresh = true, Compute = true, ComputeRunning = true,
    ProfileStart = true, ProfileStop = true }
  for name, fn in pairs(QR) do
    if type(fn) == "function" and not skip[name] then
      profiling.orig[name] = fn
      QR[name] = function(...)
        local t0 = debugprofilestop()
        local function done(...)
          if profiling then
            local dt = debugprofilestop() - t0
            profiling.ms[name] = (profiling.ms[name] or 0) + dt
            profiling.calls[name] = (profiling.calls[name] or 0) + 1
            if dt > (profiling.max[name] or 0) then profiling.max[name] = dt end
          end
          return ...
        end
        return done(fn(...))
      end
    end
  end
end
local function ProfileStop()
  if not profiling then return {} end
  for name, fn in pairs(profiling.orig) do QR[name] = fn end
  local list = {}
  for name, ms in pairs(profiling.ms) do list[#list + 1] = { name, ms, profiling.calls[name], profiling.max[name] } end
  table.sort(list, function(a, b) return a[2] > b[2] end)
  profiling = nil
  local out = {}
  for i = 1, math.min(15, #list) do
    out[#out + 1] = string.format("%s %.0f ms (%dx, longest %.0f ms)", list[i][1], list[i][2], list[i][3], list[i][4] or 0)
  end
  return out
end
QR.ProfileStart, QR.ProfileStop = ProfileStart, ProfileStop

-- The footer's text, and room for it under the route (see the window's construction).
function QR.UpdateFooter(result)
  local foot = main and main.footer
  if not foot then return end
  if QR.RecountChanges then QR.RecountChanges() end
  local nskip, nhide = QR.skipped and QR.skipped.count or 0, QR.hiddenCount or 0
  local st = result and result.st
  local chose = st and st.plan and st.plan.chosen
  local parts = {}
  if nskip > 0 then parts[#parts + 1] = nskip .. " skipped" end
  if nhide > 0 then parts[#parts + 1] = nhide .. " hidden" end
  if chose then parts[#parts + 1] = "your zone choice" end
  local first = QR.FirstState and QR.FirstState()
  if first then parts[#parts + 1] = first.title .. " first" end
  mainScroll:ClearAllPoints()
  mainScroll:SetPoint("TOPLEFT", 10, -34)
  if #parts > 0 then
    foot.text:SetText("|cffffd100Your changes:|r " .. table.concat(parts, ", "))
    foot.text:SetPoint("RIGHT", foot.btn, "LEFT", -8, 0)
    foot:Show()
    mainScroll:SetPoint("BOTTOMRIGHT", -28, 10 + 24)
  else
    foot:Hide()
    mainScroll:SetPoint("BOTTOMRIGHT", -28, 10)
  end
end

local function Apply(result)
  QR.last = result
  QR.updateFailed = nil
  QR.perf.apply = { total = 0, steps = QR.perf.apply and QR.perf.apply.steps or {} }
  Timed("progress", QR.CheckProgress, result)
  Timed("quest log bar", QR.UpdateQuestLogBar)
  if QR.ClearHints then QR.ClearHints() end
  Timed("goal", QR.MaybeShowGoal, result)
  Timed("map lines", QR.RouteDrawingChanged)
  Timed("auto advance", QR.CheckAutoAdvance, result)
  Timed("save character", QR.SaveCharacter, false, result)
  if main and main:IsShown() then
    mainStatus:SetText("") -- the title bar stays clean
  end
  Timed("footer", QR.UpdateFooter, result)
  Timed("window layout", QR.Relayout)
  QR.perf.lastApplyMs = QR.perf.apply.total
end

-- A failed update never takes the plan away: the last good one stays, with a quiet note.
local function Fail(err)
  QR.LogError("refresh", err)
  QR.updateFailed = true
  if QR.last then
    if main and main:IsShown() then mainStatus:SetText("|cff9a9484couldn't update (/hw errors)|r") end
    return
  end
  local rows = { { kind = "meta", icon = "alert", text = "Headway couldn't build a plan yet." },
    { kind = "meta", text = "It will try again as you play. Type /hw errors to see why, and send that to the author." } }
  if main and main:IsShown() then mainChild:SetHeight(Layout(mainRows, mainChild, rows, MainWidth()) + 10) end
  if compact and compact:IsShown() then compact:SetHeight(Layout(compactRows, compact.body, rows, COMPACT_W) + 44) end
end

-- Working out the plan is spread over several frames when it's big, so the game never stutters:
-- the heavy steps pause (QR.MaybeYield) once a frame's small time budget is used.
QR.frameBudgetMs = 6
-- Numbers for /hw perf: how long the last refresh took, its longest single frame, and how many
-- refreshes and quest log updates there have been.
QR.perf = { qlu = 0, refreshes = 0, lastMs = 0, lastSlices = 0, lastMaxSlice = 0, worstSlice = 0, mapMs = 0, since = 0 }
local qluPending
local computeCo, computeDirty
local runMs, runSlices, runMax = 0, 0, 0
local slicer = CreateFrame("Frame")
slicer:Hide()
local Refresh
local function Step()
  if not computeCo then slicer:Hide() return end
  local t0 = debugprofilestop()
  QR.sliceStart = t0
  QR.inSlice = true
  local ok, res = coroutine.resume(computeCo)
  QR.inSlice = false
  local dt = debugprofilestop() - t0
  if QR.NoteSlice then QR.NoteSlice(dt) end
  runMs, runSlices = runMs + dt, runSlices + 1
  if dt > runMax then runMax = dt end
  if coroutine.status(computeCo) == "dead" then
    local P = QR.perf
    P.refreshes, P.lastMs, P.lastSlices, P.lastMaxSlice = P.refreshes + 1, runMs, runSlices, runMax
    if runMax > P.worstSlice then P.worstSlice = runMax end
    runMs, runSlices, runMax = 0, 0, 0
    computeCo = nil
    slicer:Hide()
    if ok then Apply(res) else Fail(res) end
    if computeDirty then computeDirty = false; Refresh() end
  end
end
slicer:SetScript("OnUpdate", Step)

function QR.ComputeRunning() return computeCo ~= nil end

Refresh = function()
  if not AnyShown() then return end
  if QR.previewBusy then QR.previewWantsRefresh = true return end -- a session preview is working; right after it
  QR.lastRefreshTime = GetTime and GetTime() or 0
  local here = QR.PlayerPosition and QR.PlayerPosition()
  QR.lastRefreshPos = (here and here.x) and { cont = here.cont, x = here.x, y = here.y } or nil
  if not (debugprofilestop and coroutine and coroutine.create) then
    local ok, result = pcall(QR.Compute)
    if ok then Apply(result) else Fail(result) end
    return
  end
  if computeCo then computeDirty = true return end -- one is under way: run again when it's done
  computeCo = coroutine.create(QR.Compute)
  Step() -- usually finishes right away
  if computeCo then slicer:Show() end
end
QR.Refresh = Refresh

-- Redraw from the last result without recalculating (folding a card, resizing, options).
function QR.Relayout()
  local result = QR.last
  if not result then return end
  if QR.cardAnimating then QR.relayoutPending = true return end -- after the fold finishes
  if main and main:IsShown() then
    mainChild:SetHeight(Layout(mainRows, mainChild, result.rows, MainWidth(), nil, { routeLimit = true }) + 10)
  end
  if compact and compact:IsShown() then
    local rows = QR.RenderCompact(result.st, result.route, result.travel, result.verdict, result.dungeons)
    local h = Layout(compactRows, compact.body, rows, COMPACT_W)
    compact:SetHeight(h + 44)
  end
end

-- Right after login lots happens at once (Questie loading, quest log updates, the indexes
-- finishing), so refresh requests are gathered for longer then: one refresh instead of many.
QR.loginTime = 0
local function RequestRefresh()
  if pending or not AnyShown() then return end
  pending = true
  local now = GetTime and GetTime() or 0
  local wait = (now - (QR.loginTime or 0) < 20) and 2.5 or 0.75
  C_Timer.After(wait, function()
    pending = false
    Refresh()
  end)
end
QR.RequestRefresh = RequestRefresh

-- Refreshes regularly while a window is open (every few seconds, set in Options), and right
-- away when something changes: game events (quest progress, XP, bags, gear, zones, landing)
-- ask for one, and this watcher adds moving a fair distance and arriving at or leaving the next
-- stop. The heavy work is spread across frames, so a regular refresh doesn't stutter.
QR.watchRules = { moved = 40, arrive = 100 } -- arrive: same as QR.arrivalRadius
local lastIn
local function Watch()
  if not AnyShown() then return end
  local now = GetTime and GetTime() or 0
  local every = tonumber(QR.Opt and QR.Opt("refresh")) or 5
  if every < 3 then every = 3 end
  -- While the world map is open, only real changes (moving, quest progress) refresh, so
  -- browsing the map stays smooth.
  local mapOpen = WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()
  local need = (not mapOpen) and now - (QR.lastRefreshTime or 0) >= every
  local p = QR.PlayerPosition and QR.PlayerPosition()
  if p and p.x then
    local lp = QR.lastRefreshPos
    if not lp or lp.cont ~= p.cont then need = true
    else
      local dx, dy = p.x - lp.x, p.y - lp.y
      if dx * dx + dy * dy >= QR.watchRules.moved ^ 2 then need = true end
    end
    local s = QR.last and QR.last.route and QR.last.route.stops and QR.last.route.stops[1]
    if s and s.x and s.cont == p.cont then
      local inNow = (p.x - s.x) ^ 2 + (p.y - s.y) ^ 2 <= QR.watchRules.arrive ^ 2
      if not inNow and QR.NearestWorkPoint then
        local _, d = QR.NearestWorkPoint(s, p)
        inNow = d and d <= QR.watchRules.arrive or false
      end
      if inNow ~= lastIn then need = true end
      lastIn = inNow
    end
  end
  if need then Refresh() end
end

QR.WatchTick = Watch
local function UpdateTicker()
  if ticker and not AnyShown() then
    ticker:Cancel()
    ticker = nil
  end
  if AnyShown() and not ticker then
    ticker = C_Timer.NewTicker(1, Watch) -- a cheap position check, not a full refresh
  end
end

function QR.UIScale() return ((QR.Opt and QR.Opt("uiScale")) or 100) / 100 end

-- Map lines: the route on the world map, and the minimap trail if you've turned that on. Hiding
-- them hides both; showing them brings back the world map route and leaves the minimap trail as
-- you set it (it's off unless you turn it on).
function QR.MapLinesOn() return (QR.Opt("showMapRoute") or QR.Opt("showMinimapTrail")) and true or false end
function QR.ToggleMapLines()
  local on = not QR.MapLinesOn()
  QR.SetOpt("showMapRoute", on)
  if not on then QR.SetOpt("showMinimapTrail", false) end
  print("|cff40ff40Headway:|r map lines " .. (on and "on." or "off."))
end

function QR.OnOptionsChanged()
  if QR.ApplyContext then pcall(QR.ApplyContext) end
  if QR.ApplyAccent then pcall(QR.ApplyAccent) end
  if QR.styleButton and QR.styleButton.Update then QR.styleButton.Update() end
  for _, name in ipairs({ "QuestRouteFrame", "QuestRouteCompact", "QuestRouteCopy", "QuestRouteAlts" }) do
    local f = _G[name]
    if f and f.SetScale then f:SetScale(QR.UIScale()) end
  end
  for _, f in ipairs({ main, compact }) do
    if f and f.SetBackdropColor then
      local c = QR.Theme.winBg
      f:SetBackdropColor(c[1], c[2], c[3], QR.WindowAlpha())
    end
  end
  if QR.RouteDrawingChanged then QR.RouteDrawingChanged() end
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
  f:SetScale(QR.UIScale())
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
  local T = QR.Theme
  QR.SkinFlat(f, T.winBg, T.winBorder, QR.WindowAlpha())
  local bar = f:CreateTexture(nil, "BACKGROUND", nil, 1)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(26)
  bar:SetColorTexture(T.bar[1], T.bar[2], T.bar[3], 1)
  local line = f:CreateTexture(nil, "BORDER")
  line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
  line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
  line:SetHeight(1)
  line:SetColorTexture(0.24, 0.2, 0.12, 1)
  local close = QR.IconButton(f, "close", "Close", function() f:Hide() end, 14)
  close:SetPoint("TOPRIGHT", -7, -6)
  f.closeBtn = close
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

-- The session button's name for what you're doing now.
function QR.SessionLabel()
  local style = (QR.Opt and QR.Opt("routeStyle")) or "efficient"
  if style == "dungeon" then
    local run = QR.DungeonRun and QR.DungeonRun()
    return run and run.name and ("Dungeon: " .. run.name) or "Dungeon Run"
  elseif style == "explore" then
    return "Explore"
  end
  if style == "legacy" then return "Legacy leveling" end
  -- a time limit (the picker's short session) shows instead of the style
  local budget = QR.Opt and QR.Opt("budget") or 0
  if budget > 0 then return "Questing: " .. budget .. " min" end
  local names = { efficient = "Standard", chill = "Chill", group = "Group" }
  return "Questing: " .. (names[style] or "Standard")
end

local function BuildMain()
  main = MakeFrame("QuestRouteFrame", 470, 560, "pos", { "RIGHT", -80, 0 })
  local logo = main:CreateTexture(nil, "ARTWORK")
  logo:SetSize(18, 18)
  logo:SetPoint("TOPLEFT", 6, -4)
  logo:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\logo")
  local title = main:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
  title:SetText("Headway")
  mainStatus = main:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  mainStatus:SetPoint("LEFT", title, "RIGHT", 8, -1)

  -- Icon buttons, right to left from the close button, in three groups with a wider gap
  -- between them. Read left to right: the route (session, refresh), the window (compact
  -- tracker, your characters), then Headway itself (options, guide) next to close.
  local prev = main.closeBtn
  local function add(icon, tip, fn, gap)
    local b = QR.IconButton(main, icon, tip, fn, 16)
    b:SetPoint("RIGHT", prev, "LEFT", -(gap or 6), 0)
    prev = b
    return b
  end
  main.helpBtn = add("help", "Guide", function() QR.ShowHelp() end)
  add("options", "Options", function() QR.ShowOptions() end)
  add("alts", "Your characters", function() QR.ShowAlts() end, 14)
  add("compact", "Compact tracker", function() main:Hide(); QR.ShowCompact() end)
  add("refresh", "Refresh the route", function() QR.ClearCache(); Refresh() end, 14)

  local function chevron(btn)
    local c = btn:CreateTexture(nil, "ARTWORK")
    c:SetSize(9, 9); c:SetPoint("RIGHT", -4, 0)
    c:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\Icons\\chevron_down")
    c:SetVertexColor(QR.Theme.dim[1], QR.Theme.dim[2], QR.Theme.dim[3])
    btn.text:ClearAllPoints(); btn.text:SetPoint("CENTER", -5, 0)
  end

  -- "Choose session": opens the session picker, where you tell Headway what you want to do
  -- today. It doesn't name the current session: the first card's title already does (Sam, 4 Dec).
  -- The tooltip still says which one you're on.
  local styleBtn = CreateFrame("Button", nil, main, BackdropTemplateMixin and "BackdropTemplate" or nil)
  styleBtn:SetSize(120, 16)
  styleBtn:SetPoint("RIGHT", prev, "LEFT", -9, 0)
  QR.SkinFlat(styleBtn, QR.Theme.bar, QR.Theme.cardBorder)
  styleBtn.text = styleBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  styleBtn.text:SetPoint("CENTER", 0, 0)
  if styleBtn.text.SetWordWrap then styleBtn.text:SetWordWrap(false) end
  chevron(styleBtn)
  local function label()
    styleBtn.text:SetWidth(0)
    styleBtn.text:SetText("Choose session")
    -- at most 120 wide: at the window's narrowest that's what's left beside the title
    local w = math.min(120, math.max(70, (styleBtn.text:GetStringWidth() or 90) + 20))
    styleBtn:SetWidth(w)
    styleBtn.text:SetWidth(w - 20)
  end
  styleBtn.Update = label
  label()
  styleBtn:SetScript("OnClick", function()
    GameTooltip:Hide()
    if QR.ShowSessionPicker then QR.ShowSessionPicker() end
  end)
  styleBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Choose session")
    GameTooltip:AddLine("Now: " .. QR.SessionLabel(), 1, 1, 1)
    GameTooltip:AddLine("Tell Headway what you want to do: questing (Standard, Chill, Group or Legacy leveling), a short session, a Dungeon Run, or exploring.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  styleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- (no session picker since 5 Dec, Sam: you just get your route; dungeons and exploring start
  -- from What else. The button stays built, hidden, so nothing that updates it breaks.)
  styleBtn:Hide()

  mainScroll = CreateFrame("ScrollFrame", "QuestRouteScroll", main, "UIPanelScrollFrameTemplate")
  mainScroll:SetPoint("TOPLEFT", 10, -34)
  mainScroll:SetPoint("BOTTOMRIGHT", -28, 10)

  -- The footer: a bar along the bottom, like the title bar, that shows what you've changed about
  -- the route (skipped, hidden, your zone choice) with a way back. Only there when there's anything.
  do
    local T = QR.Theme
    local foot = CreateFrame("Button", "QuestRouteFooter", main)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    foot:SetHeight(24)
    local bg = foot:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetAllPoints()
    bg:SetColorTexture(T.bar[1], T.bar[2], T.bar[3], 1)
    local line = foot:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT", foot, "TOPLEFT")
    line:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(0.24, 0.2, 0.12, 1)
    foot.icon = foot:CreateTexture(nil, "ARTWORK")
    foot.icon:SetSize(14, 14)
    foot.icon:SetPoint("LEFT", 9, 0)
    if QR.SetIcon then QR.SetIcon(foot.icon, "next") end
    foot.text = foot:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    foot.text:SetPoint("LEFT", foot.icon, "RIGHT", 6, 0)
    foot.text:SetJustifyH("LEFT")
    if foot.text.SetWordWrap then foot.text:SetWordWrap(false) end
    -- the button sits left of the resize grip
    foot.btn = CreateFrame("Button", nil, foot, BackdropTemplateMixin and "BackdropTemplate" or nil)
    foot.btn:SetSize(96, 18)
    foot.btn:SetPoint("RIGHT", -22, 0)
    QR.SkinFlat(foot.btn, T.cardBg, T.gold)
    foot.btn.text = foot.btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    foot.btn.text:SetPoint("CENTER")
    foot.btn.text:SetText("See and undo")
    local function open() QR.UISound("click"); if QR.ShowYourChanges then QR.ShowYourChanges() end end
    foot.btn:SetScript("OnClick", open)
    foot:SetScript("OnClick", open)
    foot:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("Your changes")
      GameTooltip:AddLine("Skipped: off the route until you log out.", 0.9, 0.9, 0.9)
      GameTooltip:AddLine("Hidden: off the route until you unhide it.", 0.9, 0.9, 0.9)
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("Click to undo any of them, or reset the route.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    foot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    foot:Hide()
    main.footer = foot
  end
  mainChild = CreateFrame("Frame", nil, mainScroll)
  mainChild:SetSize(MainWidth() + 6, 10)
  mainScroll:SetScrollChild(mainChild)
  mainScroll:HookScript("OnVerticalScroll", function() if QR.SoonUpdateHearth then QR.SoonUpdateHearth() end end)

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
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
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
      mainChild:SetHeight(Layout(mainRows, mainChild, QR.last.rows, MainWidth(), nil, { routeLimit = true }) + 10)
    end
  end)

  -- Escape doesn't close the main window: it's a tracker you keep open while playing.
  main:SetScript("OnShow", function()
    QuestRouteDB = QuestRouteDB or {}
    QuestRouteDB.mode = "full"
    Refresh(); UpdateTicker()
  end)
  main:SetScript("OnHide", function() UpdateTicker(); if QR.UpdateHearthButton then pcall(QR.UpdateHearthButton) end; if QR.UISound and not (QR.context and QR.context.cinematic) then QR.UISound("close") end end)
  main:Hide()
end

local function BuildCompact()
  compact = MakeFrame("QuestRouteCompact", 270, 140, "compactPos", { "TOPRIGHT", -220, -220 })
  local logo = compact:CreateTexture(nil, "ARTWORK")
  logo:SetSize(16, 16)
  logo:SetPoint("TOPLEFT", 6, -5)
  logo:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\logo")
  local title = compact:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  title:SetPoint("LEFT", logo, "RIGHT", 5, 0)
  title:SetText("Headway")
  local prev = compact.closeBtn
  local function add(icon, tip, fn)
    local b = QR.IconButton(compact, icon, tip, fn, 15)
    b:SetPoint("RIGHT", prev, "LEFT", -6, 0)
    prev = b
  end
  add("expand", "Full window", function() compact:Hide(); QR.ShowMain() end)
  add("pin", "Pin the next stop", function() QR.PinNext() end)
  compact.body = CreateFrame("Frame", nil, compact)
  compact.body:SetPoint("TOPLEFT", 10, -34)
  compact.body:SetSize(COMPACT_W, 10)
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
  title:ClearAllPoints(); title:SetPoint("TOPLEFT", 10, -7)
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
    title:SetPoint("TOPLEFT", 10, -7)
    title:SetText("Your characters")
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

ShowCopy = function(given)
  if not copyFrame then BuildCopy() end
  local text = type(given) == "string" and given or nil
  local ok, result = true, nil
  if not text then ok, result = pcall(QR.Compute) end
  if text then
    -- (given text: shown as is)
  elseif ok then
    local ok2, t = pcall(QR.ExportText, result.st, result.route, result.travel, result.verdict, result.rows)
    text = ok2 and t or ("Headway export error: " .. tostring(t))
  else
    text = "Headway error: " .. tostring(result)
  end
  copyFrame.eb:SetText(text)
  copyFrame:Show()
  copyFrame.eb:SetFocus()
  copyFrame.eb:HighlightText()
end
QR.ShowCopy = ShowCopy

-- Reloading is protected in this client, so the game does it through a secure button that runs
-- /reload, exactly as if you'd typed it. A small confirm panel holds that button.
local reloadPanel
function QR.ShowReloadConfirm(anchor)
  if InCombatLockdown and InCombatLockdown() then
    Say("Can't show the reload button during combat. Type /reload, or try again after the fight.")
    return
  end
  if not reloadPanel then
    local T = QR.Theme
    reloadPanel = CreateFrame("Frame", "QuestRouteReloadConfirm", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    reloadPanel:SetSize(220, 62)
    reloadPanel:SetFrameStrata("FULLSCREEN_DIALOG")
    reloadPanel:EnableMouse(true)
    QR.SkinFlat(reloadPanel, T.winBg, T.winBorder, 0.97)
    local text = reloadPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOP", 0, -9)
    text:SetText("Reload the interface? (like /reload)")
    local function FlatButton(b, label)
      QR.SkinFlat(b, T.bar, T.cardBorder)
      b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      b.text:SetPoint("CENTER")
      b.text:SetText(label)
      b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(T.gold[1], T.gold[2], T.gold[3], 1) end)
      b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(T.cardBorder[1], T.cardBorder[2], T.cardBorder[3], 1) end)
    end
    local go = CreateFrame("Button", "QuestRouteReloadButton", reloadPanel,
      "SecureActionButtonTemplate" .. (BackdropTemplateMixin and ",BackdropTemplate" or ""))
    go:SetSize(92, 22)
    go:SetPoint("BOTTOMLEFT", 12, 9)
    go:RegisterForClicks("AnyUp", "AnyDown")
    go:SetAttribute("type", "macro")
    go:SetAttribute("macrotext", "/reload")
    FlatButton(go, "Reload")
    local cancel = CreateFrame("Button", nil, reloadPanel, BackdropTemplateMixin and "BackdropTemplate" or nil)
    cancel:SetSize(92, 22)
    cancel:SetPoint("BOTTOMRIGHT", -12, 9)
    FlatButton(cancel, "Cancel")
    cancel:SetScript("OnClick", function() QR.UISound("click"); reloadPanel:Hide() end)
    tinsert(UISpecialFrames, "QuestRouteReloadConfirm")
    -- a new frame starts out shown: hide it, or the toggle below would close it on the first click
    reloadPanel:Hide()
  end
  if reloadPanel:IsShown() then reloadPanel:Hide() return end
  reloadPanel:ClearAllPoints()
  reloadPanel:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  reloadPanel:Show()
end

function QR.ShowMain()
  if not main then BuildMain() end
  if compact then compact:Hide() end
  local was = main:IsShown()
  main:Show()
  if not was and QR.FadeIn then QR.FadeIn(main) end
  if not was and QR.UISound then QR.UISound("open") end
  if QR.MaybeStartTour then QR.MaybeStartTour() end
end

function QR.ShowCompact()
  if not compact then BuildCompact() end
  if main then main:Hide() end
  local was = compact:IsShown()
  compact:Show()
  if not was and QR.FadeIn then QR.FadeIn(compact) end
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
  QuestRouteDB.mode = "none"
end

------------------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------------------

SLASH_QUESTROUTE1 = "/headway"
SLASH_QUESTROUTE2 = "/hw"
-- Old names from before the rename to Headway; kept working, not advertised.
SLASH_QUESTROUTE3 = "/qr"
SLASH_QUESTROUTE4 = "/questroute"
-- /hw legacy: everything the game reports about Legacy challenges (achievement categories,
-- challenges, criteria) plus any Legacy functions, for building the Legacy routes. Read-only.
function QR.LegacyDump()
  local out = {}
  local function add(s) out[#out + 1] = s end
  add("== Headway Legacy data (WoW Forever) ==")
  if LegacySystemFrame_LoadUI then
    local ok, err = pcall(LegacySystemFrame_LoadUI)
    add("LegacySystemFrame_LoadUI: " .. (ok and "ok" or ("error: " .. tostring(err))))
  else
    add("LegacySystemFrame_LoadUI: missing")
  end
  -- any Legacy-named globals and C_ namespaces
  local names = {}
  for k, v in pairs(_G) do
    if type(k) == "string" and (k:find("Legacy") or (k:find("^C_") and type(v) == "table" and k:lower():find("legacy"))) then
      names[#names + 1] = k .. " (" .. type(v) .. ")"
    end
  end
  table.sort(names)
  add("Globals with 'Legacy': " .. (#names > 0 and table.concat(names, ", ") or "none"))
  for k, v in pairs(_G) do
    if type(k) == "string" and k:find("^C_") and type(v) == "table" and k:lower():find("legacy") then
      local fns = {}
      for fk, fv in pairs(v) do if type(fv) == "function" then fns[#fns + 1] = fk end end
      table.sort(fns)
      add(k .. ": " .. table.concat(fns, ", "))
    end
  end
  if not (GetCategoryList and GetCategoryNumAchievements and GetAchievementInfo) then
    add("Achievement functions missing.")
    return table.concat(out, "\n")
  end
  local okC, cats = pcall(GetCategoryList)
  for _, c in ipairs(okC and cats or {}) do
    local okI, cname, parent = pcall(GetCategoryInfo, c)
    local okN, n = pcall(GetCategoryNumAchievements, c, true)
    add("")
    add(string.format("# Category %s: %s (parent %s) - %s achievements", tostring(c), tostring(okI and cname),
      tostring(okI and parent), tostring(okN and n)))
    for i = 1, (okN and n) or 0 do
      local ok, id, name, points, completed, _, _, _, desc, flags, _, _, isGuild, wasEarnedByMe =
        pcall(GetAchievementInfo, c, i)
      if ok and id then
        add(string.format("  [%s] %s  pts=%s done=%s mine=%s flags=%s", tostring(id), tostring(name), tostring(points),
          tostring(completed), tostring(wasEarnedByMe), tostring(flags)))
        if desc and desc ~= "" then add("     " .. desc) end
        local okK, nc = pcall(GetAchievementNumCriteria, id)
        for j = 1, (okK and nc) or 0 do
          local okR, cn, ctype, cdone, qty, req, _, _, asset = pcall(GetAchievementCriteriaInfo, id, j)
          if okR then
            add(string.format("     - %s  type=%s done=%s %s/%s asset=%s", tostring(cn), tostring(ctype), tostring(cdone),
              tostring(qty), tostring(req), tostring(asset)))
          end
        end
      end
    end
  end
  return table.concat(out, "\n")
end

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
  elseif msg == "killxp" then
    -- your measured dungeon kill XP, one line to send in (DungeonKillXP.lua)
    ShowCopy(QR.KillXPLine and QR.KillXPLine() or "")
  elseif msg:match("^budget") then
    local arg = msg:match("^budget%s+(%S+)")
    local n = tonumber(arg or "")
    if arg == "off" or n == 0 then QR.SetOpt("budget", 0)
    elseif n and n > 0 then QR.SetOpt("budget", math.floor(n))
    else Say("Usage: /hw budget 45  (minutes)  or  /hw budget off") return end
    if QR.styleButton and QR.styleButton.Update then QR.styleButton.Update() end
    Say((QR.Opt("budget") or 0) > 0 and ("Planning for " .. QR.Opt("budget") .. " minutes.") or "No time limit.")
    Refresh()
  elseif msg == "mark" or msg == "mark turnin" then
    QR.MarkCommand(msg == "mark turnin" and "turnin" or nil)
  elseif msg == "first" then
    -- the quest selected in your quest log goes to the front of the route (or stops being first)
    local id = QR.SelectedQuestId and QR.SelectedQuestId()
    local f = QR.FirstState and QR.FirstState()
    if not id then
      if f then QR.SetFirst(nil); Say("Stopped doing " .. f.title .. " first.")
      else Say("Select a quest in your quest log, then type /hw first.") end
    elseif f and f.id == id then QR.SetFirst(nil); Say("Stopped doing " .. f.title .. " first.")
    else QR.SetFirst(id); Say("Doing " .. ((QR.FirstState() or {}).title or "it") .. " first.") end
  elseif msg == "session" or msg == "start" then
    Say("There's no session to choose any more: your route is just your route. Dungeon Runs and exploring start from What else in the full window.")
  elseif msg == "tour" then
    if QR.StartTour then QR.StartTour() end
  elseif msg == "help" or msg == "guide" then
    if QR.ShowHelp then QR.ShowHelp() end
  elseif msg == "errors" then
    if #QR.errors == 0 then Say("No errors this session.") else
      Say(#QR.errors .. " problem(s) this session, newest first:")
      for i, e in ipairs(QR.errors) do
        print(string.format("  %d. [%s] %s%s: %s", i, e.time, e.where, e.count > 1 and (" x" .. e.count) or "", e.msg))
      end
    end
  elseif msg == "talents" or msg:match("^talents%s") then
    if QR.TalentsCommand then QR.TalentsCommand(msg:match("^talents%s+(%S+)")) end
  elseif msg == "legacy" then
    if QR.LegacyDump then QR.ShowCopy(QR.LegacyDump()) end
  elseif msg == "changes" then
    if QR.ShowYourChanges then QR.ShowYourChanges() end
  elseif msg == "plan reset" then
    if QR.BestPlan then QR.BestPlan() elseif QR.ResetPlan then QR.ResetPlan() end
    Say("Plan reset: Headway picked the best zone for you again.")
  elseif msg == "trainer" then
    if QR.TrainerDump then QR.ShowCopy(QR.TrainerDump()) end
  elseif msg == "profile startup" then
    QuestRouteDB.profileStartup = true
    Say("type /reload: the first 20 seconds after it will be profiled.")
  elseif msg == "profile" then
    -- Works out the plan once, right now (not waiting for the next refresh, which only runs while a
    -- Headway window is open), with every function timed, then shows the slowest.
    if QR.ComputeRunning and QR.ComputeRunning() then Say("a refresh is running; try again in a second") return end
    ProfileStart()
    local t0 = debugprofilestop()
    local ok, err = pcall(QR.Compute)
    local total = debugprofilestop() - t0
    local lines = ProfileStop()
    if not ok then Say("profile: the plan failed: " .. tostring(err)) end
    local text = { string.format("Headway profile: the plan took %.0f ms in one go. Slowest functions (each includes what it calls):", total) }
    for _, l in ipairs(lines) do text[#text + 1] = l end
    QR.ShowCopy(table.concat(text, "\n"))
  elseif msg == "perf" then
    local P = QR.perf
    local mins = math.max(1, ((GetTime and GetTime() or 0) - (P.since or 0)) / 60)
    Say(string.format("last refresh %.1f ms over %d frame(s), longest frame %.1f ms (worst so far %.1f ms)",
      P.lastMs, P.lastSlices, P.lastMaxSlice, P.worstSlice))
    Say(string.format("map lines last drawn in %.1f ms. %d refreshes and %d quest log updates in %.0f min",
      P.mapMs or 0, P.refreshes, P.qlu, mins))
    if P.apply then
      local list = {}
      for name, ms in pairs(P.apply.steps) do list[#list + 1] = { name, ms } end
      table.sort(list, function(a, b) return a[2] > b[2] end)
      local parts = {}
      for i = 1, math.min(3, #list) do parts[#parts + 1] = string.format("%s %.1f ms", list[i][1], list[i][2]) end
      Say(string.format("after the plan (one frame): %.1f ms last time; slowest steps so far: %s",
        P.lastApplyMs or 0, #parts > 0 and table.concat(parts, ", ") or "none"))
      P.apply.steps = {}
    end
    P.worstSlice = 0
  elseif msg == "new" or msg == "whatsnew" then
    if QR.ShowWhatsNew then QR.ShowWhatsNew() end
  elseif msg == "checkin" or msg == "today" then
    if QR.ShowCheckIn then QR.ShowCheckIn(nil, true) end
  elseif msg == "lines" then
    QR.ToggleMapLines()
  elseif msg == "maproute" or msg == "map" then
    QR.SetOpt("showMapRoute", not QR.Opt("showMapRoute"))
    Say("Route on the world map " .. (QR.Opt("showMapRoute") and "on." or "off."))
    QR.RouteDrawingChanged()
  elseif msg == "trail" then
    QR.SetOpt("showMinimapTrail", not QR.Opt("showMinimapTrail"))
    Say("Minimap trail " .. (QR.Opt("showMinimapTrail") and "on." or "off."))
    UpdateTicker()
    Refresh()
  elseif msg == "clickdebug" then
    QR.clickDebug = not QR.clickDebug
    QR.ClickDebugInfo()
    if QR.clickDebug then Say("Now click a quest in the Headway window; each step will print here.") end
  elseif msg == "alts" then
    QR.ShowAlts()
  elseif msg == "options" or msg == "config" or msg == "settings" then
    QR.ShowOptions()
  elseif msg == "minimap" then
    if QR.ToggleMinimapButton then QR.ToggleMinimapButton() end
  elseif msg == "help" then
    Say("/hw (toggle)  /hw compact  /hw full  /hw copy  /hw alts  /hw options  /hw budget 45  /hw killxp  /hw mark  /hw first  /hw checkin  /hw talents  /hw tour  /hw help  /hw errors  /hw lines  /hw maproute  /hw trail  /hw minimap  /hw refresh  /hw reset")
  else
    if AnyShown() then HideAll() else QR.ShowCompact() end
  end
end

------------------------------------------------------------------------------------------
-- Keybindings (Esc > Options > Keybindings > AddOns > Headway)
------------------------------------------------------------------------------------------

BINDING_HEADER_QUESTROUTE = "Headway"
BINDING_NAME_QUESTROUTE_TOGGLE = "Toggle full window"
BINDING_NAME_QUESTROUTE_COMPACT = "Toggle compact tracker"
BINDING_NAME_QUESTROUTE_COPY = "Copy for Claude"
BINDING_NAME_QUESTROUTE_PINNEXT = "Pin the next stop"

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
    QR.perf.since = GetTime and GetTime() or 0
    QuestRouteDB = QuestRouteDB or {}
    -- /hw profile startup: time every Headway function for the first 20 seconds, then show them.
    QR.loginTime = GetTime and GetTime() or 0
    if QuestRouteDB.profileStartup then
      QuestRouteDB.profileStartup = nil
      QR.sliceStats = { worst = 0, over = 0, count = 0 }
      local mem0 = collectgarbage and collectgarbage("count") or 0
      ProfileStart()
      C_Timer.After(20, function()
        local lines = ProfileStop()
        local S = QR.sliceStats
        local mem = (collectgarbage and collectgarbage("count") or 0) - mem0
        -- Memory per addon, so Headway's share can be told from Questie's (they load together).
        local per = {}
        local upd = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or rawget(_G, "UpdateAddOnMemoryUsage")
        local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or rawget(_G, "GetAddOnMemoryUsage")
        if upd and get then
          pcall(upd)
          for _, a in ipairs({ "QuestRoute", "Questie", "QuestieDB" }) do
            local ok, kb = pcall(get, a)
            if ok and kb and kb > 0 then per[#per + 1] = string.format("%s %.1f MB", a == "QuestRoute" and "Headway" or a, kb / 1024) end
          end
        end
        local text = { string.format("Headway startup profile, first 20 seconds. Headway's worst single frame: %.0f ms; frames over 20 ms: %d of %d. Memory grew %.1f MB (all addons).%s",
          S.worst, S.over, S.count, mem / 1024, #per > 0 and (" Memory now: " .. table.concat(per, ", ") .. ".") or ""),
          "Slowest functions (each includes what it calls, and 'longest' includes any frames it was paused):" }
        for _, l in ipairs(lines) do text[#text + 1] = l end
        QR.ShowCopy(table.concat(text, "\n"))
      end)
    end
    QR.CharDB()
    pcall(QR.ApplyOptions)
    pcall(QR.PartyInit)
    pcall(QR.ImportWayfaringSpots)
    pcall(QR.OnXPUpdate)
    if Questie and Questie.API and Questie.API.RegisterOnReady then
      pcall(Questie.API.RegisterOnReady, function()
        if QR.ClearDbCache then QR.ClearDbCache(true) end
        QR.ClearCache()
        if QR.ClearPickupCache then QR.ClearPickupCache() end
        if QR.BuildDungeonIndex then pcall(QR.BuildDungeonIndex, RequestRefresh) end
        if QR.BuildRewardIndex then pcall(QR.BuildRewardIndex, RequestRefresh) end
        if QR.BuildChainIndex then pcall(QR.BuildChainIndex, function() QR.ClearCache(); if QR.ClearZoneCache then QR.ClearZoneCache() end; RequestRefresh() end) end
        if QR.BuildZoneQuestIndex then pcall(QR.BuildZoneQuestIndex) end
        RequestRefresh()
        pcall(QR.PartyRequest)
      end)
    end
    C_Timer.After(5, function() pcall(QR.SaveCharacter, true) end)
    -- Watch for walking in and out of capitals, to learn where their gates are.
    C_Timer.NewTicker(2, function() pcall(QR.TrackCityExits) end)
    C_Timer.After(3, function() pcall(QR.LearnHearth, false) end)
    pcall(QR.SetupRouteDrawing)
    UpdateTicker()
    C_Timer.After(2, Refresh)
    -- The tracker is Headway's main view (Sam, 5 Dec): it opens unless you closed Headway with /hw.
    if QuestRouteDB.mode == "full" then QR.ShowMain()
    elseif QuestRouteDB.mode ~= "none" then QR.ShowCompact() end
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
    if event == "PLAYER_LEVEL_UP" and QR.OnLevelUp then
      local level = ...
      C_Timer.After(0.5, function() pcall(QR.OnLevelUp, level) end)
    end
  elseif event == "TRAINER_SHOW" then
    pcall(QR.OnTrainerShow)
  elseif event == "QUEST_TURNED_IN" then
    -- (its XP isn't kill XP, if you hand it in inside a dungeon: XP.lua)
    if QR.OnQuestTurnedInXP then pcall(QR.OnQuestTurnedInXP, select(2, ...)) end
    pcall(QR.OnQuestTurnedIn, ...)
    if QR.OnFirstTurnedIn then pcall(QR.OnFirstTurnedIn, (...)) end
    if QR.NoteTurnIn then pcall(QR.NoteTurnIn, (...)) end
  elseif event == "PLAYER_LOGOUT" then
    if not QR.last then pcall(function() QR.last = QR.Compute() end) end
    pcall(QR.SaveCharacter, true)
    return
  elseif event == "QUEST_LOG_UPDATE" then
    -- The game sends these in bursts (opening the map or quest log sends many). Read the log
    -- once per burst, not once per event.
    QR.perf.qlu = QR.perf.qlu + 1
    if not qluPending then
      qluPending = true
      C_Timer.After(0.5, function()
        qluPending = false
        pcall(QR.PartyBroadcast)
        pcall(QR.OnQuestProgress)
      end)
    end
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
