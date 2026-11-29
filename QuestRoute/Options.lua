-- Quest Route: settings, color palettes and the options window.

local _, ns = ...
local QR = ns.QR

QR.defaults = {
  fontSize = "normal",     -- small / normal / large
  palette = "standard",    -- standard / colorblind
  refresh = 5,             -- seconds between automatic refreshes while a window is open
  showArrow = true,        -- compass arrow at the top of the screen
  bgAlpha = 94,            -- window background opacity, percent
  uiScale = 100,           -- size of the Quest Route windows, percent
  budget = 0,              -- minutes you have (0 = no limit): trims the route to the best XP per minute
  showMapRoute = true,     -- draw the route on the world map
  showMinimapTrail = true, -- dotted trail on the minimap toward the next stops
  autoAdvance = true,      -- move the pin to the next stop when you reach the pinned one
  partySync = true,        -- share quest progress with party members who also run Quest Route
  showPickups = true,      -- add nearby quests you can pick up to the route
  useGearScout = true,     -- use GearScout's item scores when it's installed
  planTurnins = true,      -- plan each unfinished quest's turn-in after its objectives
  skipPvP = true,          -- never suggest PvP or battleground quests as pick-ups
  maxPickups = 8,
  serviceStops = true,     -- trainer / repair / vendor stops
  gearHigh = 5,            -- gear score that means "gear first"
  dungeonHigh = 4,         -- dungeon score that means "worth forming a group"
  grindMin = 25,           -- objectives needing this many of something count as a grind
}

function QR.Opt(key)
  local o = QuestRouteDB and QuestRouteDB.opts
  if o and o[key] ~= nil then return o[key] end
  return QR.defaults[key]
end

function QR.SetOpt(key, value)
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.opts = QuestRouteDB.opts or {}
  QuestRouteDB.opts[key] = value
  QR.ApplyOptions()
end

------------------------------------------------------------------------------------------
-- Palettes. The color-blind one uses the Okabe-Ito colors, which stay distinct for the
-- common kinds of color blindness; every color also comes with a word.
------------------------------------------------------------------------------------------

QR.palettes = {
  standard = {
    difficulty = { red = "ff4040", orange = "ff8040", yellow = "ffff00", green = "40c040", gray = "9d9d9d" },
    good = "40ff40", warn = "ff8040", mid = "ffff00", gold = "ffd100", dim = "9d9d9d",
  },
  colorblind = {
    difficulty = { red = "d55e00", orange = "e69f00", yellow = "f0e442", green = "56b4e9", gray = "aaaaaa" },
    good = "56b4e9", warn = "e69f00", mid = "f0e442", gold = "ffffff", dim = "aaaaaa",
  },
}

QR.fonts = { small = "GameFontHighlightSmall", normal = "GameFontHighlight", large = "GameFontHighlightLarge" }

function QR.Palette() return QR.palettes[QR.Opt("palette")] or QR.palettes.standard end
function QR.FontObject() return QR.fonts[QR.Opt("fontSize")] or QR.fonts.normal end

function QR.ApplyOptions()
  local p = QR.Palette()
  QR.colorHex = p.difficulty
  if QR.gearRules then QR.gearRules.high = QR.Opt("gearHigh") end
  if QR.dungeonRules then QR.dungeonRules.high = QR.Opt("dungeonHigh") end
  if QR.abandonRules then QR.abandonRules.grindMin = QR.Opt("grindMin") end
  if QR.OnOptionsChanged then QR.OnOptionsChanged() end
end

------------------------------------------------------------------------------------------
-- Options window (its own small window, so it works the same on every client version)
------------------------------------------------------------------------------------------

local frame
local controls = {}

local function Label(parent, text, x, y, font)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  fs:SetPoint("TOPLEFT", x, y)
  fs:SetText(text)
  return fs
end

local function Check(parent, key, text, x, y, tip)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetPoint("TOPLEFT", x, y)
  cb:SetSize(24, 24)
  local label = Label(parent, text, x + 28, y - 5)
  cb:SetScript("OnClick", function(self) QR.SetOpt(key, self:GetChecked() and true or false) end)
  if tip then
    cb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  controls[#controls + 1] = function() cb:SetChecked(QR.Opt(key) and true or false) end
  return cb, label
end

-- A value with - and + buttons: works on every client, unlike slider templates.
local function Stepper(parent, key, text, x, y, minV, maxV, step, fmt)
  Label(parent, text, x, y - 4)
  local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  minus:SetSize(24, 20); minus:SetPoint("TOPLEFT", x + 200, y); minus:SetText("-")
  local value = Label(parent, "", x + 232, y - 4)
  local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  plus:SetSize(24, 20); plus:SetPoint("TOPLEFT", x + 276, y); plus:SetText("+")
  local function show() value:SetText(string.format(fmt or "%s", QR.Opt(key))) end
  minus:SetScript("OnClick", function()
    QR.SetOpt(key, math.max(minV, QR.Opt(key) - step)); show()
  end)
  plus:SetScript("OnClick", function()
    QR.SetOpt(key, math.min(maxV, QR.Opt(key) + step)); show()
  end)
  controls[#controls + 1] = show
end

local function Cycle(parent, key, text, x, y, values, labels)
  Label(parent, text, x, y - 4)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(100, 20); b:SetPoint("TOPLEFT", x + 200, y)
  local function show()
    local v = QR.Opt(key)
    for i, val in ipairs(values) do if val == v then b:SetText(labels[i]) end end
  end
  b:SetScript("OnClick", function()
    local v, nextV = QR.Opt(key), values[1]
    for i, val in ipairs(values) do if val == v then nextV = values[i % #values + 1] end end
    QR.SetOpt(key, nextV); show()
  end)
  controls[#controls + 1] = show
end

local function Build()
  frame = CreateFrame("Frame", "QuestRouteOptions", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(400, 680)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  local T = QR.Theme
  QR.SkinFlat(frame, T.winBg, T.winBorder, 0.97)
  local bar = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(26)
  bar:SetColorTexture(T.bar[1], T.bar[2], T.bar[3], 1)
  local close = QR.IconButton(frame, "close", "Close", function() frame:Hide() end, 14)
  close:SetPoint("TOPRIGHT", -7, -6)
  Label(frame, "Quest Route options", 10, -7, "GameFontNormal")

  local y = -44
  Label(frame, "Display", 20, y, "GameFontNormalSmall"); y = y - 20
  Cycle(frame, "fontSize", "Text size", 24, y, { "small", "normal", "large" }, { "Small", "Normal", "Large" }); y = y - 28
  Check(frame, "palette_cb", "Color-blind friendly colors", 20, y,
    "Uses colors that stay distinct with common kinds of color blindness. Difficulty is always written out in words too."); y = y - 26
  Stepper(frame, "refresh", "Refresh every (seconds)", 24, y, 3, 15, 1); y = y - 28
  Stepper(frame, "bgAlpha", "Window opacity (%)", 24, y, 50, 100, 5); y = y - 28
  Stepper(frame, "uiScale", "Window size (%)", 24, y, 70, 160, 5); y = y - 32

  Label(frame, "Route", 20, y, "GameFontNormalSmall"); y = y - 20
  Check(frame, "showPickups", "Add nearby quests to pick up", 20, y); y = y - 26
  Check(frame, "planTurnins", "Plan turn-ins for quests on the route", 20, y,
    "Adds each unfinished quest's turn-in after its objectives, so the route, times and XP cover the whole trip."); y = y - 26
  Check(frame, "skipPvP", "Skip PvP and battleground quests", 20, y,
    "Pick-up suggestions leave out quests Questie marks as PvP, battleground quests, and quests that would flag you for PvP."); y = y - 26
  Stepper(frame, "maxPickups", "Most pick-ups to add", 24, y, 0, 15, 1); y = y - 28
  Check(frame, "serviceStops", "Add trainer, repair and vendor stops", 20, y); y = y - 26
  Check(frame, "useGearScout", "Use GearScout for gear (when installed)", 20, y,
    "Quest rewards, dungeon gear and upgrades in your bags are scored by GearScout for your spec."); y = y - 26
  Check(frame, "showMapRoute", "Draw the route on the world map", 20, y,
    "Numbered stops joined in order: walking legs solid, flights dashed, H where your hearth lands."); y = y - 26
  Check(frame, "showMinimapTrail", "Dotted trail on the minimap", 20, y,
    "Breadcrumbs toward your next stops."); y = y - 26
  Check(frame, "showArrow", "Show the arrow to the next stop", 20, y,
    "A compass arrow at the top of the screen. Shift-drag it to move it."); y = y - 26
  Check(frame, "autoAdvance", "Move my pin to the next stop on arrival", 20, y); y = y - 26
  Check(frame, "partySync", "Share quest progress with my party", 20, y,
    "Only with party members who also run Quest Route, through the game's addon channel. Nothing is sent outside your group."); y = y - 32

  Label(frame, "Thresholds", 20, y, "GameFontNormalSmall"); y = y - 20
  Stepper(frame, "gearHigh", "Gear-first score", 24, y, 3, 8, 0.5, "%.1f"); y = y - 28
  Stepper(frame, "dungeonHigh", "Dungeon 'form a group' score", 24, y, 2, 6, 0.5, "%.1f"); y = y - 28
  Stepper(frame, "grindMin", "Grind = objectives needing at least", 24, y, 10, 60, 5); y = y - 34

  local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  reset:SetSize(120, 22); reset:SetPoint("BOTTOMLEFT", 20, 16); reset:SetText("Reset to defaults")
  reset:SetScript("OnClick", function()
    if QuestRouteDB then QuestRouteDB.opts = nil end
    QR.ApplyOptions()
    for _, f in ipairs(controls) do f() end
  end)

  -- The palette checkbox maps onto the palette setting.
  controls[#controls + 1] = function() end
  tinsert(UISpecialFrames, "QuestRouteOptions")
  frame:SetScript("OnShow", function() for _, f in ipairs(controls) do f() end end)
  frame:Hide()
end

-- "palette_cb" is a checkbox standing in for palette = colorblind / standard.
local rawSetOpt = QR.SetOpt
QR.SetOpt = function(key, value)
  if key == "palette_cb" then key, value = "palette", value and "colorblind" or "standard" end
  rawSetOpt(key, value)
end
local rawOpt = QR.Opt
QR.Opt = function(key)
  if key == "palette_cb" then return rawOpt("palette") == "colorblind" end
  return rawOpt(key)
end

function QR.ShowOptions()
  if not frame then Build() end
  frame:Show()
end
