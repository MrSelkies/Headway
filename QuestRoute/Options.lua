-- Headway: settings, color palettes and the options window.

local _, ns = ...
local QR = ns.QR

QR.defaults = {
  fontSize = "normal",     -- small / normal / large
  palette = "standard",    -- standard / colorblind
  refresh = 5,             -- seconds between automatic refreshes while a window is open
  bgAlpha = 94,            -- window background opacity, percent
  uiScale = 100,           -- size of the Headway windows, percent
  budget = 0,              -- minutes you have (0 = no limit): trims the route to the best XP per minute
  showMapRoute = true,     -- draw the route on the world map
  showMinimapTrail = false, -- dotted trail on the minimap toward the next stops (off unless you turn it on)
  autoAdvance = true,      -- move the pin to the next stop when you reach the pinned one
  autoPin = true,          -- pin the route's first stop whenever it changes
  partySync = true,        -- share quest progress with party members who also run Headway
  showPickups = true,      -- add nearby quests you can pick up to the route
  useGearScout = true,     -- use GearScout's item scores when it's installed
  talentAdvice = true,     -- suggest the next talent from a recommended leveling build
  planTurnins = true,
  routeStyle = "efficient", -- efficient / chill / group / dungeon (Dungeon Run)
  pauseInInstances = true, -- pause the route inside dungeons and battlegrounds
  hideForPanels = true,    -- the tracker steps aside for the mailbox, auction house and bank
  fadeInCombat = true,     -- windows fade back in combat
  combatAlpha = 20,
  npcTooltips = true,      -- "Headway: turn in 2 here" on NPC tooltips
  questLogHints = true,    -- a bar under the quest log: what the route plans for the selected quest
  townSummary = true,      -- errands toast when you enter a town
  sessionGoal = true,      -- goal at login, recap when resting
  sessionPicker = true,    -- at login, ask what kind of session you want
  motion = true,           -- gentle fades
  uiSounds = true,         -- the game's own interface sounds on clicks
  accent = "gold",
  focusView = true,        -- next stop in full, later stops as one line each
  showToasts = true,       -- a short toast when you finish a stop or level up
  toastSound = false,      -- ...with a sound      -- plan each unfinished quest's turn-in after its objectives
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
  cb:SetScript("OnClick", function(self)
    local on = self:GetChecked() and true or false
    if QR.UISound then QR.UISound(on and "checkOn" or "checkOff") end
    QR.SetOpt(key, on)
  end)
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

-- A slider built from plain parts (no slider template, so it works on every client).
local function Slider(parent, key, text, x, y, minV, maxV, step, fmt, onSet)
  local label = Label(parent, text, x, y - 4)
  local s = CreateFrame("Slider", nil, parent)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(120, 14)
  s:SetPoint("TOPLEFT", x + 200, y - 3)
  s:SetMinMaxValues(minV, maxV)
  if s.SetValueStep then s:SetValueStep(step) end
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  s:EnableMouse(true)
  local track = s:CreateTexture(nil, "BACKGROUND")
  track:SetPoint("LEFT", 0, 0); track:SetPoint("RIGHT", 0, 0); track:SetHeight(4)
  track:SetColorTexture(0.25, 0.25, 0.3, 1)
  local thumb = s:CreateTexture(nil, "ARTWORK")
  thumb:SetSize(10, 16)
  thumb:SetColorTexture(QR.Theme.gold[1], QR.Theme.gold[2], QR.Theme.gold[3], 1)
  s:SetThumbTexture(thumb)
  local value = Label(parent, "", x + 328, y - 4)
  local setting = false
  local function show()
    local v = QR.Opt(key) or minV
    setting = true; s:SetValue(v); setting = false
    value:SetText(string.format(fmt or "%s", v))
  end
  s:SetScript("OnValueChanged", function(_, v)
    if setting then return end
    v = math.floor(v / step + 0.5) * step
    if v == QR.Opt(key) then return end
    QR.SetOpt(key, v)
    value:SetText(string.format(fmt or "%s", v))
    if onSet then onSet(v) end
  end)
  s:SetScript("OnMouseWheel", function(self, d)
    local v = math.max(minV, math.min(maxV, (QR.Opt(key) or minV) + d * step))
    self:SetValue(v)
  end)
  if s.EnableMouseWheel then s:EnableMouseWheel(true) end
  controls[#controls + 1] = show
  return s, label, value
end

local function Cycle(parent, key, text, x, y, values, labels, onSet)
  Label(parent, text, x, y - 4)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(100, 20); b:SetPoint("TOPLEFT", x + 200, y)
  local function show()
    local v = QR.Opt(key)
    for i, val in ipairs(values) do if val == v then b:SetText(labels[i]) end end
  end
  b:SetScript("OnClick", function(self)
    local items = {}
    for i, val in ipairs(values) do items[i] = { value = val, label = labels[i] } end
    QR.Dropdown(self, items, QR.Opt(key), function(v) if onSet then onSet(v) else QR.SetOpt(key, v) end; show() end, 150)
  end)
  controls[#controls + 1] = show
end

local function Build()
  frame = CreateFrame("Frame", "QuestRouteOptions", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(760, 520)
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
  frame.closeBtn = close
  Label(frame, "Headway options", 10, -7, "GameFontNormal")

  -- Two columns: how it looks on the left, what goes into the route on the right. The right one
  -- starts clear of the left one's widest control (the combat opacity slider and its value).
  local L, R = 20, 400
  local y = -44
  Label(frame, "Display", L, y, "GameFontNormalSmall"); y = y - 20
  Cycle(frame, "fontSize", "Text size", L + 4, y, { "small", "normal", "large" }, { "Small", "Normal", "Large" }); y = y - 28
  Check(frame, "palette_cb", "Color-blind friendly colors", L, y,
    "Uses colors that stay distinct with common kinds of color blindness. Difficulty is always written out in words too."); y = y - 26
  Stepper(frame, "bgAlpha", "Window opacity (%)", L + 4, y, 50, 100, 5); y = y - 28
  Stepper(frame, "uiScale", "Window size (%)", L + 4, y, 70, 160, 5); y = y - 28
  Stepper(frame, "refresh", "Refresh every (seconds)", L + 4, y, 3, 15, 1); y = y - 28
  Check(frame, "focusView", "Focus on the next stop", L, y,
    "The next stop shows in full; later stops are one line each. Click a stop to open it."); y = y - 26
  Check(frame, "showToasts", "Celebrate finished stops and level-ups", L, y,
    "A short toast with the XP the stop brought and how close your next level is."); y = y - 26
  Check(frame, "toastSound", "...with a sound", L + 20, y); y = y - 26
  Cycle(frame, "accent", "Accent color", L + 4, y, { "gold", "class", "blue", "green", "purple", "teal" },
    { "Gold", "Class", "Blue", "Green", "Purple", "Teal" }); y = y - 28
  local fadeCb = Check(frame, "fadeInCombat", "Fade windows in combat", L, y,
    "The window and tracker fade back while you fight and return when combat ends."); y = y - 26
  local fadeSl, fadeLabel, fadeVal = Slider(frame, "combatAlpha", "Opacity in combat (%)", L + 20, y, 0, 100, 5, "%d%%",
    function() if QR.ApplyCombatFade then QR.ApplyCombatFade() end end); y = y - 26
  -- the slider only matters while fading is on
  local function fadeEnabled()
    local on = QR.Opt("fadeInCombat") ~= false
    local a = on and 1 or 0.4
    fadeSl:SetAlpha(a); fadeLabel:SetAlpha(a); fadeVal:SetAlpha(a)
    if fadeSl.EnableMouse then fadeSl:EnableMouse(on) end
  end
  controls[#controls + 1] = fadeEnabled
  fadeCb:HookScript("OnClick", function() fadeEnabled(); if QR.ApplyCombatFade then QR.ApplyCombatFade() end end)
  Check(frame, "motion", "Gentle motion", L, y, "Fades for rows and windows."); y = y - 26
  Check(frame, "uiSounds", "Interface sounds", L, y, "The game's own click sounds on buttons, menus, cards and pins."); y = y - 26
  Check(frame, "pauseInInstances", "Pause in dungeons and battlegrounds", L, y,
    "Inside, the trail rests and the tracker shows where you'll go afterwards."); y = y - 26
  Check(frame, "hideForPanels", "Step aside for mailbox, auction house, bank", L, y,
    "The tracker hides while those windows are open."); y = y - 32

  Label(frame, "Map", L, y, "GameFontNormalSmall"); y = y - 20
  Check(frame, "showMapRoute", "Draw the route on the world map", L, y,
    "Numbered stops joined in order: walking legs solid, flights dashed, H where your hearth lands."); y = y - 26
  Check(frame, "showMinimapTrail", "Dotted trail on the minimap", L, y,
    "Breadcrumbs toward your next stops."); y = y - 26
  Check(frame, "autoPin", "Pin the next stop automatically", L, y,
    "Your next step is pinned on the game's map (or in TomTom, if you have it installed) and moves along as you go. A pin you set yourself is left alone."); y = y - 26
  Check(frame, "autoAdvance", "Move my pin to the next stop on arrival", L, y); y = y - 26
  local leftBottom = y

  y = -44
  Label(frame, "Route", R, y, "GameFontNormalSmall"); y = y - 20
  Check(frame, "showPickups", "Add nearby quests to pick up", R, y); y = y - 26
  Check(frame, "planTurnins", "Plan turn-ins for quests on the route", R, y,
    "Adds each unfinished quest's turn-in after its objectives, so the route, times and XP cover the whole trip."); y = y - 26
  Check(frame, "skipPvP", "Skip PvP and battleground quests", R, y,
    "Pick-up suggestions leave out quests Questie marks as PvP, battleground quests, and quests that would flag you for PvP."); y = y - 26
  Stepper(frame, "maxPickups", "Most pick-ups to add", R + 4, y, 0, 15, 1); y = y - 28
  Check(frame, "serviceStops", "Add trainer, repair and vendor stops", R, y); y = y - 26
  Check(frame, "useGearScout", "Use GearScout for gear (when installed)", R, y,
    "Quest rewards, dungeon gear and upgrades in your bags are scored by GearScout for your spec."); y = y - 26
  Check(frame, "talentAdvice", "Talent suggestions while leveling", R, y,
    "Which talent to take next, from leveling builds that combine several guides. Shown beside the talent window, at level-ups and in the check-in. You always spend the points yourself. /hw talents for the full list."); y = y - 26
  Cycle(frame, "routeStyle", "Route style", R + 4, y, { "efficient", "chill", "group", "legacy", "dungeon", "explore" }, { "Standard", "Chill", "Group", "Legacy leveling", "Dungeon Run", "Explore" },
    function(v) QR.SetRouteStyle(v) end); y = y - 28
  Check(frame, "npcTooltips", "Hints on NPC tooltips", R, y, "\"Headway: turn in 2 here\" when you hover an NPC on the route."); y = y - 26
  Check(frame, "questLogHints", "Route notes under the quest log", R, y, "What the route plans for the quest you select."); y = y - 26
  Check(frame, "townSummary", "Errands when entering a town", R, y, "A short note of what's on the route in the town you just entered."); y = y - 26
  Check(frame, "sessionGoal", "Session goal and recap", R, y, "Today's route when you log in; how it went when you rest after a while."); y = y - 26
  Check(frame, "sessionPicker", "Ask what kind of session at login", R + 16, y,
    "Standard, chill, a dungeon, or a short session, with a preview of each. Off: a summary instead. /hw session opens it any time."); y = y - 26
  Check(frame, "partySync", "Share quest progress with my party", R, y,
    "Only with party members who also run Headway, through the game's addon channel. Nothing is sent outside your group."); y = y - 32

  Label(frame, "Thresholds", R, y, "GameFontNormalSmall"); y = y - 20
  Stepper(frame, "gearHigh", "Gear-first score", R + 4, y, 3, 8, 0.5, "%.1f"); y = y - 28
  Stepper(frame, "dungeonHigh", "Dungeon 'form a group' score", R + 4, y, 2, 6, 0.5, "%.1f"); y = y - 28
  Stepper(frame, "grindMin", "Grind: objectives of at least", R + 4, y, 10, 60, 5); y = y - 28
  frame:SetHeight(-math.min(leftBottom, y) + 56)

  local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  reset:SetSize(120, 22); reset:SetPoint("BOTTOMLEFT", 20, 16); reset:SetText("Reset to defaults")
  reset:SetScript("OnClick", function()
    if QuestRouteDB then QuestRouteDB.opts = nil end
    QR.ApplyOptions()
    for _, f in ipairs(controls) do f() end
  end)
  -- Reload UI lives here rather than in the main window's title bar: it's rarely needed, and
  -- it's the game's own action (a secure button runs /reload: UI.lua).
  local reload = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  reload:SetSize(100, 22); reload:SetPoint("LEFT", reset, "RIGHT", 8, 0); reload:SetText("Reload UI")
  reload:SetScript("OnClick", function(self) if QR.ShowReloadConfirm then QR.ShowReloadConfirm(self) end end)
  -- what you skipped, hid or chose (also on the route card when there's anything)
  local changes = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  changes:SetSize(130, 22); changes:SetPoint("LEFT", reload, "RIGHT", 8, 0); changes:SetText("Your changes...")
  changes:SetScript("OnClick", function() if QR.ShowYourChanges then QR.ShowYourChanges() end end)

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
  if frame.embedded then QR.UnembedOptions() end
  frame:Show()
end

------------------------------------------------------------------------------------------
-- Esc > Options > AddOns > Headway: the same settings, inside the game's own panel.
------------------------------------------------------------------------------------------

local panel
local savedPoint

-- Move the options window into the game's settings panel while that page is open.
local function Embed()
  if not frame then Build() end
  if frame.embedded then frame:Show() return end
  savedPoint = { frame:GetPoint(1) }
  frame.embedded = true
  frame:SetParent(panel)
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -4)
  frame:SetFrameStrata(panel:GetFrameStrata() or "HIGH")
  frame:SetFrameLevel((panel:GetFrameLevel() or 1) + 5)
  local w = panel:GetWidth() or 0
  local fw = frame:GetWidth() or 680
  frame:SetScale((w > 100 and w < fw + 8) and ((w - 8) / fw) or 1)
  frame:SetMovable(false)
  if frame.closeBtn then frame.closeBtn:Hide() end
  frame:Show()
end

function QR.UnembedOptions()
  if not (frame and frame.embedded) then return end
  frame.embedded = false
  frame:Hide()
  frame:SetParent(UIParent)
  frame:SetScale(1)
  frame:SetFrameStrata("DIALOG")
  frame:SetMovable(true)
  if frame.closeBtn then frame.closeBtn:Show() end
  frame:ClearAllPoints()
  if savedPoint and savedPoint[1] then frame:SetPoint(unpack(savedPoint)) else frame:SetPoint("CENTER") end
end

function QR.RegisterSettingsPanel()
  if panel then return end
  panel = CreateFrame("Frame", "QuestRouteSettingsPanel")
  panel.name = "Headway"
  panel:SetScript("OnShow", function() pcall(Embed) end)
  panel:SetScript("OnHide", function() pcall(QR.UnembedOptions) end)
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, "Headway")
    if ok and cat then
      pcall(Settings.RegisterAddOnCategory, cat)
      QR.settingsCategory = cat
      return
    end
  end
  if InterfaceOptions_AddCategory then pcall(InterfaceOptions_AddCategory, panel) end
end

local reg = CreateFrame("Frame")
reg:RegisterEvent("PLAYER_LOGIN")
reg:SetScript("OnEvent", function() pcall(QR.RegisterSettingsPanel) end)
