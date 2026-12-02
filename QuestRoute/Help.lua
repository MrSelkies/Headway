-- Headway: a one-page guide (the ? in the title bar) and a short first-run tour.

local _, ns = ...
local QR = ns.QR

local GOLD = "|cfff0c45a"

------------------------------------------------------------------------------------------
-- The guide
------------------------------------------------------------------------------------------

QR.helpText = {
  { "The window", {
    "Your plan is a list of stops. The gold one is next; numbers show the order.",
    "Cards (Route, Dungeons, Gear...) fold open and shut with a click on their header.",
    "The XP bar's gold shadow is what the route will earn.",
  } },
  { "Clicks", {
    "Click a stop to open or close its details.",
    "Right-click a stop: pin it, show it on the map, link its quests, or skip it.",
    "Click a quest to open it in your quest log. Shift-click links it in chat.",
    "Right-click a quest for more. Hover anything for details.",
  } },
  { "Title bar", {
    "Style: Standard, Chill (no long grinds), Group (elites) or Dungeon Run (leads you to a dungeon, then back to questing).",
    "Time: how long you have. The route keeps the stops worth the most XP per minute.",
    "Icons: reload UI, refresh the route, compact tracker, copy for Claude, your characters, options, this guide.",
  } },
  { "Around the game", {
    "The arrow at the top of the screen leads to the next stop. It is off by default: /hw arrow shows it (Shift-drag to move it).",
    "Your next stops are numbered on the world map, 1 first. Lines joining them are off by default: middle-click the minimap button or type /hw lines to show them.",
    "NPC tooltips and a bar under the quest log say what the route plans for them.",
    "Inside dungeons the route pauses and picks up again when you're back outside.",
    "Open your talents for the next pick from a leveling build; choose the build at the panel's top right.",
    "Open your class trainer once: from then on Headway says what's worth training and what you can skip.",
    "Class quests that matter (forms, pets, stances, totems, poisons) move up the route; optional ones wait in the Class quests card.",
  } },
  { "Commands", {
    "/hw  open or close   -   /hw compact  small tracker   -   /hw session  choose today's session   -   /hw checkin  today's summary",
    "/hw tour  this tour again   -   /hw mark  save a spot for the selected quest   -   /hw lines  map lines   -   /hw talents  your leveling build",
    "/hw options  settings (also in Esc > Options > AddOns)   -   /hw errors  anything that went wrong",
  } },
}

local help
function QR.ShowHelp()
  if help then help:SetShown(not help:IsShown()) return end
  help = CreateFrame("Frame", "QuestRouteHelp", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  help:SetSize(460, 100)
  help:SetPoint("CENTER")
  help:SetFrameStrata("DIALOG")
  help:SetMovable(true); help:EnableMouse(true); help:RegisterForDrag("LeftButton")
  help:SetScript("OnDragStart", help.StartMoving)
  help:SetScript("OnDragStop", help.StopMovingOrSizing)
  local T = QR.Theme
  QR.SkinFlat(help, T.winBg, T.winBorder, 0.97)
  local bar = help:CreateTexture(nil, "BACKGROUND", nil, 1)
  bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(26)
  bar:SetColorTexture(T.bar[1], T.bar[2], T.bar[3], 1)
  local title = help:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 10, -7)
  title:SetText("Headway guide")
  local close = QR.IconButton(help, "close", "Close", function() help:Hide() end, 14)
  close:SetPoint("TOPRIGHT", -7, -6)
  local y = -36
  for _, sec in ipairs(QR.helpText) do
    local h = help:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", 14, y)
    h:SetText(sec[1])
    y = y - 18
    for _, line in ipairs(sec[2]) do
      local f = help:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      f:SetPoint("TOPLEFT", 22, y)
      f:SetWidth(424)
      f:SetJustifyH("LEFT")
      if f.SetWordWrap then f:SetWordWrap(true) end
      f:SetText(line)
      y = y - ((f:GetStringHeight() or 12) + 4)
    end
    y = y - 8
  end
  help:SetHeight(-y + 6)
  tinsert(UISpecialFrames, "QuestRouteHelp")
  help:Show()
end

------------------------------------------------------------------------------------------
-- The first-run tour: a few callouts, once.
------------------------------------------------------------------------------------------

local callout
local steps
local step = 0

local function Build()
  callout = CreateFrame("Frame", "QuestRouteTour", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  callout:SetSize(260, 90)
  callout:SetFrameStrata("FULLSCREEN_DIALOG")
  callout:EnableMouse(true)
  local T = QR.Theme
  QR.SkinFlat(callout, T.winBg, T.gold, 0.97)
  callout.count = callout:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  callout.count:SetPoint("TOPRIGHT", -10, -8)
  callout.title = callout:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  callout.title:SetPoint("TOPLEFT", 12, -9)
  callout.text = callout:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  callout.text:SetPoint("TOPLEFT", 12, -28)
  callout.text:SetWidth(236)
  callout.text:SetJustifyH("LEFT")
  if callout.text.SetWordWrap then callout.text:SetWordWrap(true) end
  local function Btn(label, x, fn)
    local b = CreateFrame("Button", nil, callout, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(70, 18)
    QR.SkinFlat(b, T.bar, T.cardBorder)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetPoint("BOTTOMRIGHT", x, 8)
    b:SetScript("OnClick", function() QR.UISound("click"); fn() end)
    return b
  end
  callout.next = Btn("Next", -10, function() QR.TourStep(step + 1) end)
  callout.skip = Btn("Skip tour", -86, function() QR.EndTour() end)
  -- a step can offer one choice of its own (the map lines), beside Skip
  callout.extra = Btn("", -162, function()
    local s = steps and steps[step]
    if s and s.action then
      s.action()
      callout.extra.text:SetText(s.actionLabel())
    end
  end)
end

function QR.EndTour()
  if callout then callout:Hide() end
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.tourDone = true
  step = 0
end

function QR.TourStep(n)
  if not steps or not steps[n] then QR.EndTour() return end
  step = n
  local s = steps[n]
  local target = s.target and s.target()
  if not (target and target:IsShown()) then QR.TourStep(n + 1) return end
  if not callout then Build() end
  callout.title:SetText(s.title)
  callout.text:SetText(s.text)
  callout.count:SetText(n .. " / " .. #steps)
  callout.next.text:SetText(n == #steps and "Got it" or "Next")
  callout.skip:SetShown(n < #steps)
  callout.extra:SetShown(s.action ~= nil)
  if s.action then callout.extra.text:SetText(s.actionLabel()) end
  callout:SetHeight(48 + (callout.text:GetStringHeight() or 30) + 18)
  callout:ClearAllPoints()
  if s.side == "below" then callout:SetPoint("TOP", target, "BOTTOM", 0, -8)
  else callout:SetPoint("RIGHT", target, "LEFT", -10, 0) end
  if callout.SetClampedToScreen then callout:SetClampedToScreen(true) end
  callout:Show()
end

function QR.StartTour()
  local main = _G.QuestRouteFrame
  if not (main and main:IsShown()) then if QR.ShowMain then QR.ShowMain() end main = _G.QuestRouteFrame end
  steps = {
    { title = "Your plan", text = "The gold stop is next. Click any stop to open it; hover for times and XP.",
      target = function() return _G.QuestRouteFrame end },
    { title = "Right-click for more", text = "Right-click a stop or quest to pin it, show it on the map, link it or skip it. Shift-click a quest to link it in chat.",
      target = function() return _G.QuestRouteFrame end },
    { title = "Style and time", text = "Pick how you want to play today, and how long you have. The route adjusts.",
      target = function() return QR.styleButton end, side = "below" },
    { title = "Everything else", text = "Compact tracker, copy for Claude, your characters, options, and ? for the full guide.",
      target = function() return main and main.helpBtn end, side = "below" },
    { title = "Out in the world", text = "Numbers on your world map (M) mark your next stops, 1 first. Lines joining them are off: turn them on here, or any time with /hw lines. The arrow at the top of the screen is off too: /hw arrow brings it back.",
      target = function() return _G.QuestRouteFrame end,
      action = function() QR.ToggleMapLines() end,
      actionLabel = function() return QR.MapLinesOn() and "Hide lines" or "Show lines" end },
    { title = "Your class", text = "Open your talents or your class trainer: a small Headway panel says which talent comes next and what's worth training.",
      target = function() return _G.QuestRouteFrame end },
  }
  QR.TourStep(1)
end

function QR.MaybeStartTour()
  if QuestRouteDB and QuestRouteDB.tourDone then return end
  if QR.Opt and QR.Opt("firstRunTour") == false then return end
  if C_Timer and C_Timer.After then C_Timer.After(1.2, function() if not (QuestRouteDB and QuestRouteDB.tourDone) then QR.StartTour() end end)
  else QR.StartTour() end
end

------------------------------------------------------------------------------------------
-- What's new: once, the first time you log in after a big update.
------------------------------------------------------------------------------------------

QR.whatsNew = {
  version = 4,
  title = "What's new in Headway 3.4",
  lines = {
    { "Walking over real ground", "Routes, map lines and the arrow now go around cliffs and hills, using a walking map built from the game's own terrain." },
    { "Real flight paths", "Flight times follow the actual flight network. Headway only suggests a flight when the flight paths you know connect." },
    { "Faster session picker", "It opens without a stall. The leveling styles now sit behind one Questing button, like Dungeon Runs." },
    { "Explore spots", "Undiscovered subzones are routed to the exact spot that reveals them." },
    { "Wayfaring spots", "If you used Wayfaring, the subzone spots it learned are brought over once." },
  },
}

local function Major(v) return tonumber(tostring(v or ""):match("^(%d+)")) end

-- true once per big version for existing users; new installs get the tour instead.
function QR.ShouldShowWhatsNew()
  QuestRouteDB = QuestRouteDB or {}
  local db = QuestRouteDB
  local seen = Major(db.seenVersion)
  local returning = seen or db.tourDone or db.opts or db.pos
  local want = QR.whatsNew.version
  if not seen then db.seenVersion = want end
  if seen and seen >= want then return false end
  db.seenVersion = want
  return returning and true or false
end

local whats
function QR.ShowWhatsNew(onDone)
  local T = QR.Theme
  if not whats then
    whats = CreateFrame("Frame", "QuestRouteWhatsNew", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    whats:SetSize(460, 100)
    whats:SetPoint("CENTER", 0, 60)
    whats:SetFrameStrata("DIALOG")
    whats:SetMovable(true); whats:EnableMouse(true); whats:RegisterForDrag("LeftButton")
    whats:SetScript("OnDragStart", whats.StartMoving)
    whats:SetScript("OnDragStop", whats.StopMovingOrSizing)
    QR.SkinFlat(whats, T.winBg, T.gold, 0.97)
    local logo = whats:CreateTexture(nil, "ARTWORK")
    logo:SetSize(20, 20); logo:SetPoint("TOPLEFT", 12, -10)
    logo:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\logo")
    local title = whats:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(QR.whatsNew.title)
    local y = -42
    for _, l in ipairs(QR.whatsNew.lines) do
      local h = whats:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      h:SetPoint("TOPLEFT", 16, y); h:SetText(l[1])
      y = y - 16
      local f = whats:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      f:SetPoint("TOPLEFT", 16, y); f:SetWidth(428); f:SetJustifyH("LEFT")
      if f.SetWordWrap then f:SetWordWrap(true) end
      f:SetText(l[2])
      y = y - ((f:GetStringHeight() or 12) + 8)
    end
    local function Btn(label, x, fn)
      local b = CreateFrame("Button", nil, whats, BackdropTemplateMixin and "BackdropTemplate" or nil)
      b:SetSize(110, 22)
      QR.SkinFlat(b, T.bar, T.cardBorder)
      b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      b.text:SetPoint("CENTER"); b.text:SetText(label)
      b:SetPoint("BOTTOMRIGHT", x, 10)
      b:SetScript("OnClick", function() QR.UISound("click"); fn() end)
      return b
    end
    whats.go = Btn("Continue", -12, function() whats:Hide() end)
    whats.guide = Btn("Open the guide", -128, function() whats:Hide(); if QR.ShowHelp then QR.ShowHelp() end end)
    whats:SetHeight(-y + 40)
    whats:SetScript("OnHide", function(self) local fn = self.onDone; self.onDone = nil; if fn then fn() end end)
    tinsert(UISpecialFrames, "QuestRouteWhatsNew")
  end
  whats.onDone = onDone
  whats:Show()
end
