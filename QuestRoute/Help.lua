-- Headway: a one-page guide (the ? in the title bar) and a short first-run tour.

local _, ns = ...
local QR = ns.QR

local GOLD = "|cfff0c45a"

------------------------------------------------------------------------------------------
-- The guide
------------------------------------------------------------------------------------------

QR.helpText = {
  { "The tracker", {
    "The small tracker is where you play: Now (who to talk to or what to finish, pinned on the map), Then, and a few lines not to miss while you're there (quests to pick up nearby, a new flight path, an upgrade to equip).",
    "Click a quest's line to open it in your quest log. Right-click it to do it first, skip it or hide it.",
    "/hw or a left-click on the minimap button shows or hides it. The full window (right-click the minimap button, or /hw full) is for planning.",
  } },
  { "The full window", {
    "The top of your route is Now: the one person to talk to or objective to finish, pinned on the map. Then says who's next.",
    "Do things in any order: Now is always the best next move from where you are. Steps with no known spot say so.",
    "Further stops are numbered in order; click one to open its details.",
    "\"Questing in ...\" is the zone you're leveling in: your route stays there. Click it to see where else you could level.",
    "What else: a Dungeon Run, other zones to level in, your group quests, or exploring for Legacy, each one click.",
    "When another zone becomes a better pick, a line on your route says so. Click it to switch, right-click to stay.",
    "Cards (Route, What else, Dungeons...) fold open and shut with a click on their header.",
  } },
  { "Clicks", {
    "Open \"The rest of ...\" and click any step to make it Now. Right-click a stop: pin it, show it on the map, link its quests, or skip it.",
    "Click a quest to open it in your quest log. Shift-click links it in chat.",
    "Right-click a quest to skip it for now (until you log out) or hide it from your route. The bar at the bottom shows your changes, with undo.",
    "Click the hearth line to use your Hearthstone, and a \"Use:\" line to use a quest item. Left-click only, and not in combat.",
  } },
  { "Title bar", {
    "Refresh, the tracker, your characters, options and this guide.",
  } },
  { "Around the game", {
    "Your route is drawn on the world map (and, if you turn it on, as a trail on the minimap). Turn them off in options or with /hw lines.",
    "\"Patrols\": the NPC walks a path. The route aims at the nearest point of it; look along the way.",
    "NPC tooltips and a bar under the quest log say what the route plans for them.",
    "Inside dungeons the route pauses and picks up again when you're back outside.",
    "Open your talents for the next pick from a leveling build; choose the build at the panel's top right.",
    "Open your class trainer once: from then on Headway says what's worth training, and what to train first when you're short on money.",
    "Class quests that matter (forms, pets, stances, totems, poisons) come along on the route; the tracker offers to do them first.",
    "Do this first: any quest can lead your route, through its whole chain (right-click it, the button under the quest log, or /hw first).",
  } },
  { "Commands", {
    "/hw  show or hide the tracker   -   /hw full  the full window   -   /hw checkin  today's summary",
    "/hw changes  your skips and hides   -   /hw plan reset  let Headway pick your zone again   -   /hw talents  your leveling build",
    "/hw tour  this tour again   -   /hw mark  save a spot for the selected quest   -   /hw first  do the selected quest first",
    "/hw lines  map lines   -   /hw killxp  your dungeon kill XP, to share",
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
  -- The first-run tour, any time: the guide is where people look for help.
  local tour = CreateFrame("Button", nil, help, BackdropTemplateMixin and "BackdropTemplate" or nil)
  tour:SetSize(110, 20)
  QR.SkinFlat(tour, T.bar, T.cardBorder)
  tour.text = tour:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  tour.text:SetPoint("CENTER")
  tour.text:SetText("Take the tour")
  tour:SetPoint("TOPLEFT", 14, y)
  tour:SetScript("OnClick", function()
    if QR.UISound then QR.UISound("click") end
    help:Hide()
    QR.StartTour()
  end)
  help.tourBtn = tour
  y = y - 28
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
    { title = "The tracker", text = "Day to day you play from the small tracker: Now, Then, and what not to miss nearby. This full window is for planning. /hw or the minimap button switches.",
      target = function() return _G.QuestRouteFrame end },
    { title = "Your plan", text = "The top line is Now: the one thing to do next, pinned on your map. Do things in any order; Now keeps up.",
      target = function() return _G.QuestRouteFrame end },
    { title = "Where you level", text = "Your route stays in the zone you're leveling in. What else, further down, shows the other things you could do: a dungeon, another zone, exploring.",
      target = function() return _G.QuestRouteFrame end },
    { title = "Right-click for more", text = "Right-click a stop or quest to pin it, show it on the map, link it, skip it or hide it. The bar at the bottom shows your changes, with undo.",
      target = function() return _G.QuestRouteFrame end },
    { title = "Everything else", text = "Your characters, options, and ? for the full guide.",
      target = function() return main and main.helpBtn end, side = "below" },
    { title = "Out in the world", text = "The lines on your world map show your stops in order. Turn them off in options or with /hw lines.",
      target = function() return _G.QuestRouteFrame end },
    { title = "Your class", text = "Open your talents or your class trainer: a small Headway panel says which talent comes next and what's worth training first.",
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
  version = 8,
  title = "What's new in Headway 5.0",
  lines = {
    { "The tracker comes first", "Headway opens as a small tracker: Now, Then, and what not to miss nearby (quests to pick up here, a new flight path, an upgrade in your bags). The full window is a right-click on the minimap button away." },
    { "Just your route", "No session to choose and no styles. Questing is the route; a Dungeon Run, another zone, your group quests or exploring are under What else in the full window." },
    { "Do this first", "Right-click any quest (or use the button under the quest log) to make it lead your route, through its whole chain. Class quests are offered when you pick them up." },
    { "Facts, not verdicts", "Dungeons and gear show plain tags you can hover. Hard quests stay on the route, marked hard; nothing is held back for you." },
    { "Every quest in town", "When the route stops in a town, everything to pick up there comes along, up to what your quest log holds." },
    { "Small things", "A suggestion to set your hearth where you're questing. Dungeons in the other faction's land are marked. Click or right-click quests in the tracker." },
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
