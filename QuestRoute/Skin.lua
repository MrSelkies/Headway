-- Headway: the look. Flat dark panels with thin gold borders, foldable cards, numbered stop
-- badges, icons instead of words, and small progress bars. Lays out the structured rows that
-- Render.lua produces (each row still carries plain text for the Copy for Claude export).

local _, ns = ...
local QR = ns.QR

local ICONS = "Interface\\AddOns\\QuestRoute\\Media\\Icons\\"

local T = {
  winBg = { 0.055, 0.07, 0.10 }, winBorder = { 0.55, 0.44, 0.18 }, bar = { 0.085, 0.105, 0.15 },
  cardBg = { 0.075, 0.095, 0.13, 0.97 }, cardBorder = { 0.34, 0.28, 0.13 },
  stopHi = { 0.13, 0.16, 0.23, 1 }, slate = { 0.17, 0.19, 0.26 },
  gold = { 0.94, 0.77, 0.35 }, text = { 0.91, 0.88, 0.80 }, dim = { 0.62, 0.60, 0.54 },
  blue = { 0.34, 0.71, 0.91 }, warn = { 0.90, 0.62, 0.0 }, good = { 0.45, 0.85, 0.45 },
}
QR.Theme = T

local function Hex(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end
local function Pal(key)
  local p = QR.Palette and QR.Palette()
  if p and p[key] then return Hex(p[key]) end
end

------------------------------------------------------------------------------------------
-- Icons: the game's own art where it exists, our glyphs (tinted) otherwise
------------------------------------------------------------------------------------------

local GAME = {
  turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
  pickup = "Interface\\GossipFrame\\AvailableQuestIcon",
  hearth = "Interface\\Icons\\INV_Misc_Rune_01",
  fly = "Interface\\Icons\\Ability_Mount_Wyvern_01",
  trainer = "Interface\\Icons\\INV_Misc_Book_09",
  repair = "Interface\\Icons\\Trade_BlackSmithing",
  vendor = "Interface\\Icons\\INV_Misc_Coin_01",
  ah = "Interface\\Icons\\INV_Misc_Coin_02",
  gear = "Interface\\Icons\\INV_Chest_Chain",
  dungeon = "Interface\\Icons\\INV_Misc_Key_03",
  reward = "Interface\\Icons\\INV_Box_01",
  bags = "Interface\\Icons\\INV_Misc_Bag_08",
  explore = "Interface\\Icons\\INV_Misc_Map_01",
}
local GLYPH_TINT = {
  walk = "dim", objective = "gold", chain = "dim", next = "dim", clock = "gold", star = "gold", trend = "gold",
  log = "dim", helmet = "gold", swords = "warn", zone = "warn", alert = "warn", abandon = "warn", party = "good", dot = "gold", check = "good",
}
local FALLBACK = { fly = "next", dungeon = "objective", reward = "star", hearth = "dot", gear = "objective",
  trainer = "dot", repair = "dot", vendor = "dot", bags = "dot", explore = "zone", ah = "dot", turnin = "objective", pickup = "objective" }

local function Tint(tex, name)
  local c = T[name] or T.dim
  if name == "warn" then local r, g, b = Pal("warn"); if r then tex:SetVertexColor(r, g, b) return end end
  if name == "good" then local r, g, b = Pal("good"); if r then tex:SetVertexColor(r, g, b) return end end
  tex:SetVertexColor(c[1], c[2], c[3])
end

function QR.SetIcon(tex, key)
  if not key then tex:Hide() return end
  tex:Show()
  local path = GAME[key]
  if path then
    local ok = tex:SetTexture(path)
    if ok ~= false then
      tex:SetVertexColor(1, 1, 1)
      if path:find("\\Icons\\", 1, true) then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else tex:SetTexCoord(0, 1, 0, 1) end
      return
    end
    key = FALLBACK[key] or "dot"
  end
  tex:SetTexture(ICONS .. key)
  tex:SetTexCoord(0, 1, 0, 1)
  Tint(tex, GLYPH_TINT[key] or "dim")
end

------------------------------------------------------------------------------------------
-- The game's own interface sounds, so Headway sounds like the rest of the UI.
------------------------------------------------------------------------------------------

local SOUNDS = {
  click = "IG_MAINMENU_OPTION", checkOn = "IG_MAINMENU_OPTION_CHECKBOX_ON", checkOff = "IG_MAINMENU_OPTION_CHECKBOX_OFF",
  open = "IG_QUEST_LOG_OPEN", close = "IG_QUEST_LOG_CLOSE", fold = "U_CHAT_SCROLL_BUTTON",
  menu = "IG_MAINMENU_OPEN", pin = "MAP_PING",
}
function QR.UISound(kind)
  if QR.Opt and QR.Opt("uiSounds") == false then return end
  local key = SOUNDS[kind or "click"]
  local id = key and SOUNDKIT and SOUNDKIT[key]
  if id and PlaySound then pcall(PlaySound, id) end
end

------------------------------------------------------------------------------------------
-- Frames: flat backdrop, icon buttons
------------------------------------------------------------------------------------------

local FLAT = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1,
  insets = { left = 1, right = 1, top = 1, bottom = 1 } }

function QR.SkinFlat(f, bg, border, alpha)
  if not f.SetBackdrop then return end
  f:SetBackdrop(FLAT)
  f:SetBackdropColor(bg[1], bg[2], bg[3], alpha or bg[4] or 1)
  f:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end

function QR.WindowAlpha() return (QR.Opt and QR.Opt("bgAlpha") or 94) / 100 end

function QR.IconButton(parent, icon, tip, onClick, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size or 18, size or 18)
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetAllPoints()
  t:SetTexture(ICONS .. icon)
  t:SetVertexColor(T.gold[1], T.gold[2], T.gold[3])
  b.tex = t
  QR.iconButtons = QR.iconButtons or {}
  QR.iconButtons[#QR.iconButtons + 1] = b
  b:SetScript("OnClick", function(...) QR.UISound("click"); onClick(...) end)
  b:SetScript("OnEnter", function(self)
    self.tex:SetVertexColor(1, 0.95, 0.75)
    if tip then
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine(type(tip) == "function" and tip() or tip)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    self.tex:SetVertexColor(T.gold[1], T.gold[2], T.gold[3])
    GameTooltip:Hide()
  end)
  return b
end

------------------------------------------------------------------------------------------
-- Fonts follow the text-size option
------------------------------------------------------------------------------------------

local function Fonts()
  local size = QR.Opt and QR.Opt("fontSize") or "normal"
  if size == "small" then
    return { title = "GameFontNormalSmall", body = "GameFontHighlightSmall", small = "GameFontHighlightSmall", meta = "GameFontDisableSmall" }
  elseif size == "large" then
    return { title = "GameFontNormalLarge", body = "GameFontHighlightLarge", small = "GameFontHighlight", meta = "GameFontHighlightSmall" }
  end
  return { title = "GameFontNormal", body = "GameFontHighlight", small = "GameFontHighlightSmall", meta = "GameFontDisableSmall" }
end
QR.SkinFonts = Fonts

-- A copy of a game font a few points bigger, made once and reused. (Changing a line's own font
-- size would stack: each refresh would grow it again.)
local bigger = {}
function QR.BiggerFont(name, by)
  local key = name .. "+" .. by
  if bigger[key] ~= nil then return bigger[key] or nil end
  local base = _G[name]
  local ok, f = pcall(function()
    local path, size, flags = base:GetFont()
    local fo = CreateFont("QuestRouteFont_" .. name .. "_" .. by)
    fo:CopyFontObject(base)
    fo:SetFont(path, size + by, flags)
    return fo
  end)
  bigger[key] = ok and f or false
  return bigger[key] or base
end

------------------------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------------------------

local function FS(parent, layer)
  local f = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlight")
  f:SetJustifyH("LEFT")
  f:SetJustifyV("TOP")
  if f.SetWordWrap then f:SetWordWrap(true) end
  return f
end

local function NewRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.hl = row:CreateTexture(nil, "BORDER")
  row.hl:SetAllPoints()
  row.hl:SetColorTexture(1, 1, 1, 0.06)
  row.hl:Hide()
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.badge = row:CreateTexture(nil, "ARTWORK")
  row.badge:SetTexture(ICONS .. "disc")
  row.badgeText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  row.badgeText:SetPoint("CENTER", row.badge, "CENTER", 0, 0)
  row.text = FS(row)
  row.right = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.right:SetJustifyH("RIGHT")
  row.chev = row:CreateTexture(nil, "ARTWORK")
  row.barBg = row:CreateTexture(nil, "ARTWORK")
  row.barFill = row:CreateTexture(nil, "ARTWORK", nil, 1)
  row.barRest = row:CreateTexture(nil, "ARTWORK", nil, 2)
  row.barProj = row:CreateTexture(nil, "ARTWORK", nil, 3)
  row.tick = row:CreateTexture(nil, "ARTWORK", nil, 4)
  row.pin = CreateFrame("Button", nil, row)
  row.pin:SetSize(16, 16)
  row.pin.tex = row.pin:CreateTexture(nil, "ARTWORK")
  row.pin.tex:SetAllPoints()
  row.pin.tex:SetTexture(ICONS .. "pin")
  row.pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row.pin:SetScript("OnClick", function(self, button) QR.UISound("pin"); QR.TogglePin(self.data, button) end)
  row.pin:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(QR.IsPinActive(self.data) and "Click: remove this pin" or (self.data and self.data.tip) or "Click: pin this spot on your map")
    GameTooltip:AddLine("Right-click: remove any Headway pin", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  row.pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      GameTooltip:Hide()
      if self.onRightClick then self.onRightClick(self)
      elseif self.stop then QR.StopMenu(self.stop, self.pin and self.pin.data)
      elseif self.quest then QR.QuestMenu(self.quest, self.ownerStop) end
      return
    end
    if self.item and not self.onClick then
      if IsShiftKeyDown and IsShiftKeyDown() then
        local link = self.item
        if not link:find("|H") then
          local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
          local ok, _, l = pcall(fn, link)
          link = ok and l or nil
        end
        if link then QR.LinkInChat(link) end
      end
      return
    end
    if self.onClick then self.onClick(self)
    elseif self.quest and IsShiftKeyDown and IsShiftKeyDown() then QR.LinkInChat(QR.QuestLink(self.quest))
    elseif self.quest then QR.OpenQuest(self.quest, false)
    elseif self.stop and self.focusSig then
      QR.focusOpen[self.focusSig] = not QR.focusOpen[self.focusSig] or nil
      if QR.Relayout then QR.Relayout() end
    end
  end)
  row:SetScript("OnEnter", function(self)
    if self.stop then
      self.hl:Show()
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine(self.stopTitle or "Stop", T.gold[1], T.gold[2], T.gold[3])
      for _, l in ipairs(QR.StopDetails and QR.StopDetails(self.stop) or {}) do
        if l.left then GameTooltip:AddDoubleLine(l.left, l.right, 0.7, 0.7, 0.7, 1, 1, 1)
        else GameTooltip:AddLine(l[1], l[2], l[3], l[4], true) end
      end
      GameTooltip:AddLine(" ")
      if self.focusSig then GameTooltip:AddLine("Click: " .. (QR.focusOpen[self.focusSig] and "close" or "open") .. " this stop", 0.6, 0.6, 0.6) end
      GameTooltip:AddLine("Right-click: pin, map, link or skip", 0.6, 0.6, 0.6)
      GameTooltip:Show()
      return
    end
    if self.item then
      -- An item (a quest reward): the game's own item tooltip.
      self.hl:Show()
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, self.item)
      if not ok then GameTooltip:AddLine("Item") end
      GameTooltip:AddLine("Shift-click: link in chat", 0.6, 0.6, 0.6)
      GameTooltip:Show()
      return
    end
    if not (self.quest or self.onClick or self.tip) then return end
    self.hl:Show()
    if self.tip and not self.quest then
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      -- Lines: the first is the title; "" is a gap; { text, dim = true } is a quieter line (how to
      -- use it), kept apart from the facts so a tooltip reads at a glance.
      for k, line in ipairs(self.tip) do
        if k == 1 then GameTooltip:AddLine(line)
        elseif line == "" then GameTooltip:AddLine(" ")
        elseif type(line) == "table" and line.left then
          -- a label and its value, in two columns (a dungeon's facts)
          GameTooltip:AddDoubleLine(line.left, line.right or "", 0.6, 0.6, 0.6, 1, 1, 1)
        elseif type(line) == "table" then GameTooltip:AddLine(line[1], 0.6, 0.6, 0.6, true)
        else GameTooltip:AddLine(line, 0.9, 0.9, 0.9, true) end
      end
      GameTooltip:Show()
    end
    if self.quest then
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:AddLine(self.quest.title or "Quest")
      if self.quest.notInLog then
        GameTooltip:AddLine("Click: show where to pick it up on the map", 0.8, 0.8, 0.8)
      else
        GameTooltip:AddLine("Click: open in your quest log", 0.8, 0.8, 0.8)
      end
      GameTooltip:AddLine("Shift-click: link in chat", 0.8, 0.8, 0.8)
      GameTooltip:AddLine(self.rightHint or "Right-click: skip, hide, map or link", 0.8, 0.8, 0.8)
      GameTooltip:Show()
    end
  end)
  row:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  return row
end

local function ResetRow(row)
  row.bg:SetColorTexture(0, 0, 0, 0)
  for _, k in ipairs({ "icon", "badge", "badgeText", "right", "chev", "barBg", "barFill", "barRest", "barProj", "tick" }) do row[k]:Hide() end
  row.pin:Hide()
  row.pin.data = nil
  if row.btn then row.btn:Hide(); row.btn.onClick = nil end
  for _, c in ipairs(row.chipPool or {}) do c:Hide(); c.onClick = nil end
  row.text:ClearAllPoints()
  row.right:ClearAllPoints()
  if row.text.SetWordWrap then row.text:SetWordWrap(true) end
  if row.right.SetWordWrap then row.right:SetWordWrap(true) end
  row.icon:ClearAllPoints()
  row.quest, row.onClick, row.stop, row.stopTitle, row.focusSig, row.ownerStop = nil, nil, nil, nil, nil, nil
  row.onRightClick = nil
  row.tip, row.item = nil, nil
end

-- A small button inside a row (a card header's action, like Switch on the Quest route card).
local function RowButton(row, label, onClick, tip)
  local b = row.btn
  if not b then
    b = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
    QR.SkinFlat(b, T.bar, T.gold)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", 0, 0)
    b:SetScript("OnClick", function(self) QR.UISound("click"); if self.onClick then self.onClick() end end)
    b:SetScript("OnEnter", function(self)
      self:SetBackdropColor(T.gold[1], T.gold[2], T.gold[3], 0.25)
      if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self)
      self:SetBackdropColor(T.bar[1], T.bar[2], T.bar[3], 1)
      GameTooltip:Hide()
    end)
    row.btn = b
  end
  b.text:SetText(label)
  b:SetSize(math.max(48, (b.text:GetStringWidth() or 30) + 16), 16)
  b.onClick, b.tip = onClick, tip
  b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
  b:Show()
  return b
end

-- Small rectangles: toggle buttons in a card header (the Quest route card's styles; the active one
-- is gold), and fact tags with an icon (a dungeon's quests, levels, gear upgrades). `y` is the
-- offset from the row's top (default 4).
-- Tags, left to right from x. With maxW, a tag that would run past it starts a new line (the
-- window can be narrow); returns the x after the last tag and the number of lines used.
local function Chips(row, chips, x, y, maxW)
  row.chipPool = row.chipPool or {}
  local x0, lines = x, 1
  for k, c in ipairs(chips) do
    local b = row.chipPool[k]
    if not b then
      b = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
      QR.SkinFlat(b, T.bar, T.cardBorder)
      b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      b.icon = b:CreateTexture(nil, "OVERLAY")
      b.icon:SetSize(11, 11)
      b:SetScript("OnClick", function(self) if self.onClick and not self.active then QR.UISound("click"); self.onClick() end end)
      b:SetScript("OnEnter", function(self)
        -- a tag's own tip (a list: title first), or else the row's
        local tip = self.tip or (self.GetParent and self:GetParent() and self:GetParent().tip)
        if not tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if type(tip) == "table" then
          for k, line in ipairs(tip) do
            if k == 1 then GameTooltip:AddLine(line)
            elseif line == "" then GameTooltip:AddLine(" ")
            elseif type(line) == "table" and line.left then GameTooltip:AddDoubleLine(line.left, line.right or "", 0.6, 0.6, 0.6, 1, 1, 1)
            elseif type(line) == "table" then GameTooltip:AddLine(line[1], 0.6, 0.6, 0.6, true)
            else GameTooltip:AddLine(line, 0.9, 0.9, 0.9, true) end
          end
        else
          GameTooltip:AddLine(tip, 1, 1, 1, true)
        end
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      row.chipPool[k] = b
    end
    b.text:SetText(c.text)
    b.text:ClearAllPoints()
    if c.icon then
      QR.SetIcon(b.icon, c.icon)
      b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", 5, 0)
      b.text:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
      b:SetSize((b.text:GetStringWidth() or 30) + 24, 15)
    else
      b.icon:Hide()
      b.text:SetPoint("CENTER", 0, 0)
      b:SetSize((b.text:GetStringWidth() or 30) + 12, 15)
    end
    b.onClick, b.tip, b.active = c.onClick, c.tip, c.active
    if c.active then
      b:SetBackdropColor(T.gold[1], T.gold[2], T.gold[3], 0.3)
      b:SetBackdropBorderColor(T.gold[1], T.gold[2], T.gold[3], 1)
      b.text:SetTextColor(1, 1, 1)
    else
      b:SetBackdropColor(T.bar[1], T.bar[2], T.bar[3], 1)
      b:SetBackdropBorderColor(T.cardBorder[1], T.cardBorder[2], T.cardBorder[3], 1)
      b.text:SetTextColor(T.dim[1], T.dim[2], T.dim[3])
    end
    if c.icon then b.text:SetTextColor(T.text[1], T.text[2], T.text[3]) end
    if c.warn then
      local r, g, bl = Pal("warn")
      if r then b.text:SetTextColor(r, g, bl); b:SetBackdropBorderColor(r, g, bl, 1) end
    end
    b:ClearAllPoints()
    local w = b:GetWidth() or 40
    if maxW and x > x0 and x + w > maxW then x, lines = x0, lines + 1 end
    b:SetPoint("TOPLEFT", row, "TOPLEFT", x, -((y or 4) + (lines - 1) * 18))
    b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
    b:Show()
    x = x + w + 4
  end
  return x, lines
end
QR.Chips = Chips

local function SetPin(row, pin, x)
  if not pin then return 0 end
  row.pin.data = pin
  row.pin:ClearAllPoints()
  row.pin:SetPoint("TOPRIGHT", row, "TOPRIGHT", x or -2, -1)
  local active = QR.IsPinActive(pin)
  local c = active and T.blue or T.dim
  row.pin.tex:SetVertexColor(c[1], c[2], c[3])
  row.pin:Show()
  return 20
end

function QR.RefreshPinIcons(pool)
  for _, row in ipairs(pool or {}) do
    if row.pin and row.pin.data and row:IsShown() then
      local c = QR.IsPinActive(row.pin.data) and T.blue or T.dim
      row.pin.tex:SetVertexColor(c[1], c[2], c[3])
    end
  end
end

local function TextHeight(fs, fallback)
  local h = fs:GetStringHeight()
  return (h and h > 0) and h or (fallback or 12)
end

local function Strip(s) return (s or ""):gsub("^%s+", "") end

------------------------------------------------------------------------------------------
-- Cards: folded state is remembered per card
------------------------------------------------------------------------------------------

QR.cardOpenByDefault = { priority = true, route = true }

-- A card with a warning starts open until you fold it yourself.
function QR.CardCollapsed(key, accent)
  local db = QuestRouteDB and QuestRouteDB.cards
  if db and db[key] ~= nil then return db[key] end
  if accent == "warn" then return false end
  return not QR.cardOpenByDefault[key]
end

function QR.ToggleCard(key, accent, view)
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.cards = QuestRouteDB.cards or {}
  if QR.cardAnimating then return end
  local closing = not QR.CardCollapsed(key, accent)
  QR.UISound("fold")
  local smooth = view and QR.AnimateCard and not (QR.Opt and QR.Opt("motion") == false)
  if not smooth then
    QuestRouteDB.cards[key] = closing
    if QR.Relayout then QR.Relayout() end
  elseif closing then
    -- slide shut from the open layout, then draw it folded
    QR.AnimateCard(view, key, false, function()
      QuestRouteDB.cards[key] = true
      if QR.Relayout then QR.Relayout() end
    end)
  else
    QuestRouteDB.cards[key] = false
    if QR.Relayout then QR.Relayout() end
    QR.AnimateCard(view, key, true)
  end
end

local ROUTE_LIMIT = 3

------------------------------------------------------------------------------------------
-- Layout: view = { rows = pool, cards = pool, parent = frame }
------------------------------------------------------------------------------------------

QR.focusOpen = {}

function QR.LayoutRows(view, rows, width, opts)
  opts = opts or {}
  local focus = opts.routeLimit and QR.Opt and QR.Opt("focusView")
  if focus then
    local kept = {}
    for _, r in ipairs(rows) do
      if not (r.detailOf and r.detailOf >= 2 and not QR.focusOpen[r.detailSig or ""]) then kept[#kept + 1] = r end
    end
    rows = kept
  end
  local F = Fonts()
  local parent = view.parent
  local n, nc, y = 0, 0, 0
  view.placed, view.cardInfo = {}, {}
  view.secureRows = {}
  local card, cardTop, cardKey, inCard = nil, 0, nil, false
  local stopsInCard = 0

  local function Row()
    n = n + 1
    local row = view.rows[n]
    if not row then row = NewRow(parent); view.rows[n] = row end
    ResetRow(row)
    row:ClearAllPoints()
    row:SetFrameLevel((parent:GetFrameLevel() or 1) + 3)
    local was = row:IsShown()
    row:Show()
    if not was and QR.FadeTo and not (QR.Opt and QR.Opt("motion") == false) then
      row:SetAlpha(0); QR.FadeTo(row, 1, 0.15)
    end
    return row
  end

  local function Place(row, x, w, h)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    row:SetSize(w, h)
    row:EnableMouse(row.quest ~= nil or row.onClick ~= nil or row.stop ~= nil or row.item ~= nil or row.tip ~= nil or false)
    view.placed[#view.placed + 1] = { f = row, x = x, y = y, h = h }
    y = y + h
  end

  local function CardBox()
    nc = nc + 1
    local c = view.cards[nc]
    if not c then
      c = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
      view.cards[nc] = c
    end
    c:ClearAllPoints()
    c:SetFrameLevel((parent:GetFrameLevel() or 1) + 1)
    c:Show()
    return c
  end

  local x0, inner = 0, width
  local i = 1
  while i <= #rows do
    local r = rows[i]
    local kind = r.kind
    local cx = inCard and 8 or 0
    local cw = inCard and (width - 16) or width

    if kind == "card" then
      -- header
      card = CardBox()
      cardTop, cardKey, inCard, stopsInCard = y, r.key, true, 0
      local border = T.cardBorder
      if r.accent == "warn" then local rr, gg, bb = Pal("warn"); border = rr and { rr, gg, bb } or T.warn end
      QR.SkinFlat(card, T.cardBg, border)
      card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
      card:SetWidth(width)
      view.placed[#view.placed + 1] = { f = card, x = 0, y = y, isCard = true, key = r.key }
      view.cardInfo[r.key] = { top = y, frame = card }
      local collapsed = QR.CardCollapsed(r.key, r.accent)
      local row = Row()
      row.text:SetFontObject(_G[F.title] or GameFontNormal)
      local tx = 8
      if r.accent == "warn" then
        row.icon:SetSize(14, 14); row.icon:SetPoint("TOPLEFT", 8, -5); QR.SetIcon(row.icon, "alert"); tx = 27
      end
      row.text:SetPoint("TOPLEFT", tx, -5)
      -- One line: the title gets the room it needs, the summary what's left; anything that still
      -- doesn't fit ends in "..." rather than wrapping out of the header.
      if row.text.SetWordWrap then row.text:SetWordWrap(false) end
      row.text:SetWidth(width)
      row.text:SetText(r.title or Strip(QR.StripColors(r.text or "")))
      if r.accent == "warn" then local rr, gg, bb = Pal("warn"); if rr then row.text:SetTextColor(rr, gg, bb) end
      else row.text:SetTextColor(T.gold[1], T.gold[2], T.gold[3]) end
      row.chev:SetSize(12, 12)
      row.chev:SetPoint("TOPRIGHT", -8, -6)
      row.chev:SetTexture(ICONS .. (collapsed and "chevron_down" or "chevron_up"))
      row.chev:SetVertexColor(T.dim[1], T.dim[2], T.dim[3])
      row.chev:Show()
      local rightEdge = -24
      if r.button then
        local b = RowButton(row, r.button.text, r.button.onClick, r.button.tip)
        b:ClearAllPoints()
        b:SetPoint("TOPRIGHT", row, "TOPRIGHT", -24, -4)
        rightEdge = -24 - (b:GetWidth() or 48) - 8
      end
      local room = width - tx + rightEdge - 12 -- between the title's start and the right-hand items
      local titleW = math.min((row.text:GetStringWidth() or 100) + 4, math.max(80, room - (r.summary and 60 or 0)))
      row.text:SetWidth(titleW)
      if r.chips then
        -- the style buttons sit right after the title; the summary gets what's left
        local chipEnd = Chips(row, r.chips, tx + titleW + 8)
        titleW = chipEnd - tx
      end
      if r.summary then
        row.right:SetFontObject(_G[F.meta] or GameFontDisableSmall)
        row.right:SetPoint("TOPRIGHT", rightEdge, -6)
        if row.right.SetWordWrap then row.right:SetWordWrap(false) end
        row.right:SetWidth(math.max(40, room - titleW))
        row.right:SetText(r.summary)
        row.right:Show()
      end
      local key, accent = r.key, r.accent
      row.onClick = function() QR.ToggleCard(key, accent, view) end
      if r.progress and r.progress > 0 then
        row.barBg:SetPoint("TOPLEFT", 8, -23); row.barBg:SetSize(width - 16, 2)
        row.barBg:SetColorTexture(T.slate[1], T.slate[2], T.slate[3], 1); row.barBg:Show()
        row.barFill:SetPoint("TOPLEFT", row.barBg, "TOPLEFT")
        row.barFill:SetSize(math.max(0.01, (width - 16) * math.min(1, r.progress)), 2)
        row.barFill:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); row.barFill:Show()
        Place(row, 0, width, 27)
      else
        Place(row, 0, width, 24)
      end
      view.cardInfo[r.key].headerBottom = y
      if collapsed then
        while i <= #rows and rows[i].kind ~= "cardend" do i = i + 1 end
        i = i - 1 -- land on the cardend next loop
      end

    elseif kind == "cardend" then
      if card and opts.routeLimit and cardKey == "route" and QuestRouteDB and QuestRouteDB.routeAll and stopsInCard > ROUTE_LIMIT then
        local row = Row()
        row.text:SetFontObject(_G[F.meta] or GameFontDisableSmall)
        row.text:SetPoint("TOPLEFT", 8, -4)
        row.text:SetWidth(width - 40)
        row.text:SetText("Show fewer stops")
        row.chev:SetSize(10, 10); row.chev:SetPoint("TOPRIGHT", -8, -5)
        row.chev:SetTexture(ICONS .. "chevron_up"); row.chev:SetVertexColor(T.dim[1], T.dim[2], T.dim[3]); row.chev:Show()
        row.onClick = function() QuestRouteDB.routeAll = false; if QR.Relayout then QR.Relayout() end end
        Place(row, 8, width - 16, 20)
      end
      if card then
        local info = view.cardInfo[cardKey]
        if info then info.bodyEnd = y end
        y = y + 4
        card:SetHeight(y - cardTop)
        if info then info.height = y - cardTop end
        card, inCard = nil, false
        y = y + 6
      end

    elseif kind == "gap" then
      y = y + 6

    elseif kind == "stop" then
      stopsInCard = stopsInCard + 1
      local limit = opts.routeLimit and cardKey == "route" and not (QuestRouteDB and QuestRouteDB.routeAll)
      if limit and stopsInCard > ROUTE_LIMIT then
        -- fold the rest of the route behind a "more" row
        local more = 0
        local j = i
        while j <= #rows and rows[j].kind ~= "cardend" do
          if rows[j].kind == "stop" then more = more + 1 end
          j = j + 1
        end
        local row = Row()
        row.text:SetFontObject(_G[F.meta] or GameFontDisableSmall)
        row.text:SetPoint("TOP", 0, -4)
        row.text:SetJustifyH("CENTER")
        row.text:SetWidth(cw)
        row.text:SetText(more .. " more stop" .. (more == 1 and "" or "s"))
        row.chev:SetSize(10, 10); row.chev:SetPoint("TOPRIGHT", -8, -5)
        row.chev:SetTexture(ICONS .. "chevron_down"); row.chev:SetVertexColor(T.dim[1], T.dim[2], T.dim[3]); row.chev:Show()
        row.onClick = function()
          QuestRouteDB = QuestRouteDB or {}; QuestRouteDB.routeAll = true
          if QR.Relayout then QR.Relayout() end
        end
        Place(row, cx, cw, 20)
        row.text:SetJustifyH("LEFT")
        i = j - 1
      else
        local row = Row()
        local isBadge = r.num ~= nil
        local tx = 4
        if isBadge then
          row.badge:SetSize(18, 18)
          row.badge:SetPoint("TOPLEFT", 4, -3)
          if r.highlight then
            row.badge:SetVertexColor(T.gold[1], T.gold[2], T.gold[3])
            row.badgeText:SetTextColor(0.1, 0.08, 0.02)
            row.bg:SetColorTexture(T.stopHi[1], T.stopHi[2], T.stopHi[3], T.stopHi[4])
          else
            row.badge:SetVertexColor(T.slate[1], T.slate[2], T.slate[3])
            row.badgeText:SetTextColor(T.gold[1], T.gold[2], T.gold[3])
          end
          row.badgeText:SetText(r.num)
          row.badge:Show(); row.badgeText:Show()
          tx = 28
        elseif r.icon then
          row.icon:SetSize(16, 16); row.icon:SetPoint("TOPLEFT", 4, -3); QR.SetIcon(row.icon, r.icon); tx = 26
        end
        local pinW = SetPin(row, r.pin, -4)
        local rightW = 0
        if r.right then
          row.right:SetFontObject(_G[F.meta] or GameFontDisableSmall)
          row.right:SetPoint("TOPRIGHT", -(6 + pinW), -6)
          row.right:SetText(r.right)
          row.right:SetWidth(0)
          rightW = math.min((row.right:GetStringWidth() or 60) + 8, cw * 0.4)
          row.right:SetWidth(rightW)
          row.right:Show()
        end
        local big = focus and cardKey == "route" and r.num == 1
        local closed = focus and cardKey == "route" and r.num and r.num >= 2 and not QR.focusOpen[(r.stop and r.stop.sig) or ""]
        row.text:SetFontObject(_G[big and "GameFontNormalLarge" or F.body] or GameFontHighlight)
        row.text:SetTextColor(T.text[1], T.text[2], T.text[3])
        row.text:SetPoint("TOPLEFT", tx, big and -4 or -5)
        row.text:SetWidth(math.max(40, cw - tx - rightW - pinW - 8))
        local txt = r.title or Strip(r.text)
        if closed and r.brief and r.brief ~= "" then txt = txt .. "\n|cff9a9484" .. r.brief .. "|r" end
        row.text:SetText(txt)
        row.stop, row.stopTitle = r.stop, (r.num and (r.num .. ". ") or "") .. (r.title or "")
        if r.onClick or r.tip then row.onClick, row.tip = r.onClick, r.tip end
        if focus and cardKey == "route" and r.num and r.num >= 2 then row.focusSig = r.stop and r.stop.sig end
        local h = math.max(big and 28 or 24, TextHeight(row.text, 13) + 10)
        Place(row, cx, cw, h)
      end

    elseif kind == "tags" then
      -- a row of fact tags (a dungeon's quests, levels, gear upgrades) under its title row
      local row = Row()
      local indent = inCard and 26 or 6
      local _, lines = Chips(row, r.tags or {}, indent, 1, cw - 8)
      row.onClick, row.tip = r.onClick, r.tip
      Place(row, cx, cw, 1 + 18 * lines)

    elseif kind == "item" then
      local row = Row()
      local indent = (stopsInCard > 0 and cardKey ~= "priority") and 28 or 6
      if not inCard then indent = 6 end
      row.icon:SetSize(14, 14)
      row.icon:SetPoint("TOPLEFT", indent, -2)
      QR.SetIcon(row.icon, r.icon or "objective")
      local pinW = SetPin(row, r.pin, -4)
      row.text:SetFontObject(_G[F.small] or GameFontHighlightSmall)
      row.text:SetTextColor(T.text[1], T.text[2], T.text[3])
      row.text:SetPoint("TOPLEFT", indent + 20, -2)
      row.text:SetWidth(math.max(40, cw - indent - 24 - pinW))
      local txt = r.label and (r.label .. (r.detail and ("  |cff9a9484" .. r.detail .. "|r") or "")) or Strip(r.text)
      row.text:SetText(txt)
      local h = TextHeight(row.text, 12) + 5
      if r.progress then
        row.barBg:SetPoint("TOPLEFT", indent + 20, -(h))
        row.barBg:SetSize(math.min(140, cw - indent - 40), 3)
        row.barBg:SetColorTexture(T.slate[1], T.slate[2], T.slate[3], 1)
        row.barBg:Show()
        row.barFill:SetPoint("TOPLEFT", row.barBg, "TOPLEFT")
        row.barFill:SetSize(math.max(0.01, math.min(140, cw - indent - 40) * math.min(1, r.progress)), 3)
        row.barFill:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1)
        if r.progress > 0 then row.barFill:Show() end
        h = h + 6
      end
      -- fact tags under the line (why a quest isn't on the route: "Orgrimmar", "group")
      if r.chips and #r.chips > 0 then
        local _, lines = Chips(row, r.chips, indent + 20, h, cw - 8)
        h = h + 18 * lines
      end
      row.quest = r.quest
      row.ownerStop = r.ownerStop
      row.onClick, row.tip = r.onClick, r.tip
      Place(row, cx, cw, math.max(h, 18))

    elseif kind == "note" or kind == "meta" or kind == "summary" then
      local row = Row()
      local indent = (kind == "note" and stopsInCard > 0 and inCard) and 28 or (inCard and 6 or 2)
      local tx = indent
      local icon = r.icon or (kind == "summary" and "star") or nil
      if icon or r.iconTex then
        row.icon:SetSize(12, 12); row.icon:SetPoint("TOPLEFT", indent, -2); tx = indent + 17
        if r.iconTex then
          row.icon:Show(); row.icon:SetTexture(r.iconTex)
          if r.iconFull then row.icon:SetTexCoord(0, 1, 0, 1) else row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end; row.icon:SetVertexColor(1, 1, 1)
        else QR.SetIcon(row.icon, icon) end
      end
      row.text:SetFontObject(r.bigger and QR.BiggerFont(F.meta, r.bigger) or _G[F.meta] or GameFontDisableSmall)
      if kind == "summary" or (kind == "meta" and not r.warn) then row.text:SetTextColor(T.dim[1], T.dim[2], T.dim[3])
      else row.text:SetTextColor(T.text[1] * 0.85, T.text[2] * 0.85, T.text[3] * 0.85) end
      row.text:SetPoint("TOPLEFT", tx, -2)
      local pinW = SetPin(row, r.pin, -4)
      row.text:SetWidth(math.max(40, cw - tx - pinW - 4))
      row.text:SetText(Strip(r.text))
      row.onClick, row.tip, row.item = r.onClick, r.tip, r.item
      row.onRightClick = r.onRightClick
      -- a quest on a line (the tracker's): click opens it, right-click skips or hides it
      row.quest, row.ownerStop, row.rightHint = r.quest, r.ownerStop, r.rightHint
      if r.secure then view.secureRows[r.secure] = row; row.secureInfo = r.secureInfo end
      Place(row, cx, cw, TextHeight(row.text, 11) + 5)

    elseif kind == "xp" then
      local row = Row()
      row.text:SetFontObject(_G[F.title] or GameFontNormal)
      row.text:SetTextColor(T.text[1], T.text[2], T.text[3])
      row.text:SetPoint("TOPLEFT", 2, -2)
      row.text:SetWidth(cw * 0.6)
      row.text:SetText("Level " .. (r.level or "?") .. (r.class and ("  |cff9a9484" .. r.class .. "|r") or ""))
      if r.secure then view.secureRows[r.secure] = row end
      row.right:SetFontObject(_G[F.meta] or GameFontDisableSmall)
      row.right:SetPoint("TOPRIGHT", -2, -4)
      row.right:SetWidth(cw * 0.45)
      local projTxt = ""
      if (r.proj or 0) >= 0.05 then
        projTxt = (r.proj >= 1) and string.format("  |cfff0c45a+%.1f levels|r", r.proj) or string.format("  |cfff0c45a+%d%%|r", math.floor(r.proj * 100 + 0.5))
      end
      row.right:SetText((r.xpPct or 0) .. "%" .. projTxt .. ((r.restedPct or 0) > 0 and ("  -  rested " .. r.restedPct .. "%") or ""))
      row.right:Show()
      local bw = cw - 4
      row.barBg:SetPoint("TOPLEFT", 2, -21)
      row.barBg:SetSize(bw, 7)
      row.barBg:SetColorTexture(T.slate[1], T.slate[2], T.slate[3], 1)
      row.barBg:Show()
      local p = math.max(0, math.min(1, r.pct or 0))
      row.barFill:SetPoint("TOPLEFT", row.barBg, "TOPLEFT")
      row.barFill:SetSize(math.max(0.01, bw * p), 7)
      row.barFill:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1)
      row.barFill:Show()
      local proj = math.max(0, math.min(1 - p, r.proj or 0))
      if proj > 0.005 then
        row.barProj:SetPoint("TOPLEFT", row.barBg, "TOPLEFT", bw * p, 0)
        row.barProj:SetSize(bw * proj, 7)
        row.barProj:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 0.35)
        row.barProj:Show()
        if (r.pct or 0) + (r.proj or 0) >= 1 then
          -- the route takes you over the level: mark the end
          row.tick:SetPoint("TOPLEFT", row.barBg, "TOPRIGHT", -2, 2)
          row.tick:SetSize(2, 11)
          row.tick:SetColorTexture(1, 0.95, 0.75, 1)
          row.tick:Show()
        end
      end
      local rest = math.max(0, math.min(1 - p, r.rested or 0))
      if rest > 0 then
        row.barRest:SetPoint("TOPLEFT", row.barBg, "TOPLEFT", bw * p, 0)
        row.barRest:SetSize(bw * rest, 7)
        row.barRest:SetColorTexture(T.blue[1], T.blue[2], T.blue[3], 0.45)
        row.barRest:Show()
      end
      Place(row, cx, cw, 33)

    else
      -- plain text line (dungeon reasons, gear details, and so on)
      local row = Row()
      local indent = inCard and 6 or 2
      if inCard and stopsInCard > 0 then indent = 28 end
      row.text:SetFontObject(_G[F.small] or GameFontHighlightSmall)
      row.text:SetTextColor(T.text[1] * 0.9, T.text[2] * 0.9, T.text[3] * 0.9)
      row.text:SetPoint("TOPLEFT", indent, -2)
      local pinW = SetPin(row, r.pin, -4)
      row.text:SetWidth(math.max(40, cw - indent - pinW - 4))
      row.text:SetText((r.text and r.text ~= "") and Strip(r.text) or " ")
      row.quest = r.quest
      Place(row, cx, cw, TextHeight(row.text, 12) + 4)
    end
    i = i + 1
  end
  if card then card:SetHeight(y - cardTop + 4); y = y + 4 end
  for k = n + 1, #view.rows do view.rows[k]:Hide() end
  for k = nc + 1, #view.cards do view.cards[k]:Hide() end
  view.height = y
  return y
end

------------------------------------------------------------------------------------------
-- Folding a card smoothly: the contents slide in or out and everything below follows.
------------------------------------------------------------------------------------------

local animDriver = CreateFrame("Frame")
animDriver:Hide()
QR.cardAnimDuration = 0.22
QR.cardAnimDriver = animDriver

function QR.AnimateCard(view, key, opening, onDone)
  local info = view and view.cardInfo and view.cardInfo[key]
  local bodyH = info and info.bodyEnd and info.headerBottom and (info.bodyEnd - info.headerBottom) or 0
  if bodyH <= 1 then if onDone then onDone() end return end
  local parent = view.parent
  local baseParentH = (view.height or 0) + 10
  for _, el in ipairs(view.placed) do
    if not el.isCard and el.y >= info.headerBottom and el.y < info.bodyEnd and QR.StopFade then QR.StopFade(el.f) end
  end
  local function step(p)
    local e = 1 - (1 - p) ^ 3 -- ease out
    local vis = opening and bodyH * e or bodyH * (1 - e)
    local delta = vis - bodyH
    for _, el in ipairs(view.placed) do
      if el.isCard then
        if el.key == key then el.f:SetHeight((info.height or 0) + delta)
        elseif el.y > info.top then el.f:ClearAllPoints(); el.f:SetPoint("TOPLEFT", parent, "TOPLEFT", el.x, -(el.y + delta)) end
      elseif el.y >= info.bodyEnd then
        el.f:ClearAllPoints(); el.f:SetPoint("TOPLEFT", parent, "TOPLEFT", el.x, -(el.y + delta))
      elseif el.y >= info.headerBottom then
        local inside = (el.y - info.headerBottom) + (el.h or 0) * 0.5 <= vis
        el.f:SetShown(inside)
        if inside then el.f:SetAlpha(opening and e or (1 - e)) end
      end
    end
    parent:SetHeight(math.max(10, baseParentH + delta))
  end
  QR.cardAnimating = true
  step(0)
  local t = 0
  animDriver:SetScript("OnUpdate", function(self, dt)
    t = t + math.min(dt or 0, 0.05)
    local p = math.min(1, t / QR.cardAnimDuration)
    step(p)
    if p >= 1 then
      self:Hide()
      self:SetScript("OnUpdate", nil)
      for _, el in ipairs(view.placed) do if not el.isCard then el.f:SetAlpha(1) end end
      QR.cardAnimating = false
      if onDone then onDone() end
      if QR.relayoutPending then QR.relayoutPending = false; if QR.Relayout then QR.Relayout() end end
    end
  end)
  animDriver:Show()
end

------------------------------------------------------------------------------------------
-- Dropdown menu: a flat list under a button. items = { { value, label, desc } }.
-- Click a choice to pick it; click elsewhere or press Escape to close.
------------------------------------------------------------------------------------------

local menu, catcher
local function CloseMenu()
  if menu then menu:Hide() end
  if catcher then catcher:Hide() end
end
QR.CloseDropdown = CloseMenu

local function BuildMenu()
  catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("DIALOG")
  catcher:RegisterForClicks("AnyUp")
  catcher:SetScript("OnClick", CloseMenu)
  catcher:Hide()
  menu = CreateFrame("Frame", "QuestRouteDropdown", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:EnableMouse(true)
  menu.rows = {}
  menu:Hide()
  tinsert(UISpecialFrames, "QuestRouteDropdown") -- Escape closes it
  menu:SetScript("OnHide", function() if catcher then catcher:Hide() end end)
end

function QR.Dropdown(anchor, items, current, onSelect, width, atCursor)
  if not menu then BuildMenu() end
  if menu:IsShown() and menu.anchor == anchor then CloseMenu() return end
  QR.SkinFlat(menu, T.winBg, T.winBorder, 0.97)
  menu.anchor = anchor
  QR.UISound("menu")
  width = width or 210
  local y = -5
  for i, it in ipairs(items) do
    local row = menu.rows[i]
    if not row then
      row = CreateFrame("Button", nil, menu)
      row.hl = row:CreateTexture(nil, "BACKGROUND")
      row.hl:SetAllPoints(); row.hl:SetColorTexture(1, 1, 1, 0.08); row.hl:Hide()
      row.check = row:CreateTexture(nil, "ARTWORK")
      row.check:SetSize(12, 12); row.check:SetPoint("TOPLEFT", 6, -5)
      row.check:SetTexture(ICONS .. "check")
      row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      row.label:SetPoint("TOPLEFT", 24, -4); row.label:SetJustifyH("LEFT")
      row.labelX = 24
      row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      row.desc:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -1); row.desc:SetJustifyH("LEFT")
      if row.desc.SetWordWrap then row.desc:SetWordWrap(true) end
      row:SetScript("OnEnter", function(self) self.hl:Show() end)
      row:SetScript("OnLeave", function(self) self.hl:Hide() end)
      menu.rows[i] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, y)
    row.label:SetText(it.label)
    row.desc:SetWidth(width - 34)
    row.desc:SetText(it.desc or "")
    local selected = it.value == current
    row.check:SetShown(selected)
    row.check:SetVertexColor(T.gold[1], T.gold[2], T.gold[3])
    if selected then row.label:SetTextColor(T.gold[1], T.gold[2], T.gold[3]) else row.label:SetTextColor(T.text[1], T.text[2], T.text[3]) end
    local h = 20 + ((it.desc and it.desc ~= "") and ((row.desc:GetStringHeight() or 11) + 2) or 0)
    row:SetSize(width - 8, h)
    local value = it.value
    row:SetScript("OnClick", function() QR.UISound("click"); CloseMenu(); onSelect(value) end)
    row:Show()
    y = y - h
  end
  for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
  menu:SetSize(width, -y + 5)
  local as = anchor.GetEffectiveScale and anchor:GetEffectiveScale() or 1
  local ps = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  menu:SetScale((as or 1) / ((ps and ps > 0) and ps or 1))
  menu:ClearAllPoints()
  if atCursor then menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
  else menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -3) end
  if menu.SetClampedToScreen then menu:SetClampedToScreen(true) end
  catcher:Show()
  menu:Show()
end

-- A right-click menu at the mouse. items = { { label, desc, fn } }
local cursorAnchor
function QR.ContextMenu(items, width)
  if not cursorAnchor then
    cursorAnchor = CreateFrame("Frame", nil, UIParent)
    cursorAnchor:SetSize(1, 1)
  end
  local x, y = 0, 0
  if GetCursorPosition then x, y = GetCursorPosition() end
  local sc = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  cursorAnchor:ClearAllPoints()
  cursorAnchor:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / sc, y / sc)
  local list = {}
  for i, it in ipairs(items) do list[i] = { value = i, label = it.label, desc = it.desc } end
  QR.CloseDropdown()
  QR.Dropdown(cursorAnchor, list, nil, function(i) if items[i] and items[i].fn then items[i].fn() end end, width or 200, true)
end

-- A chat link for a quest, like Shift-clicking it in the quest log.
function QR.QuestLink(q)
  if not (q and q.id) then return nil end
  return string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", q.id, q.level or 0, q.title or ("Quest " .. q.id))
end

function QR.LinkInChat(text)
  if not text or text == "" then return end
  local ok = false
  if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then ok = pcall(ChatEdit_InsertLink, text) end
  if not ok and ChatFrame_OpenChat then pcall(ChatFrame_OpenChat, text) end
end

-- What a right-click on a stop offers.
function QR.StopMenu(stop, pin)
  local items = {}
  local quests = {}
  for _, it in ipairs(stop.items or {}) do if it.q and it.q.id then quests[#quests + 1] = it.q end end
  if pin then
    items[#items + 1] = { label = QR.IsPinActive(pin) and "Remove pin" or "Pin on map", desc = "A waypoint you can follow.",
      fn = function() QR.TogglePin(pin, "LeftButton") end }
  end
  if quests[1] then
    items[#items + 1] = { label = "Show on map", fn = function()
      QR.OpenQuest({ id = quests[1].id, title = quests[1].title, where = pin, notInLog = quests[1].pickup }, true) end }
    items[#items + 1] = { label = #quests == 1 and "Link quest in chat" or ("Link " .. #quests .. " quests in chat"), fn = function()
      local links = {}
      for _, q in ipairs(quests) do links[#links + 1] = QR.QuestLink(q) end
      QR.LinkInChat(table.concat(links, " "))
    end }
  end
  -- the stop's quests, one by one (the tracker shows a stop as one line: Sam, 5 Dec)
  if #quests == 1 then
    local q = quests[1]
    local f = QR.FirstState and QR.FirstState()
    if QR.SetFirst and not (f and f.id == q.id) then
      items[#items + 1] = { label = "Do this first", desc = "It leads the route, through its chain, until it's done.",
        fn = function() QR.SetFirst(q.id, q.title) end }
    end
    items[#items + 1] = { label = "Skip this quest", desc = "Off the route until you log out.", fn = function() QR.SkipQuest(q.id, q.title) end }
    items[#items + 1] = { label = "Hide this quest", desc = "Until you unhide it. It stays in your quest log.", fn = function() QR.HideQuest(q.id, q.title) end }
  else
    for i, q in ipairs(quests) do
      if i > 4 then break end
      items[#items + 1] = { label = "Skip: " .. (q.title or "?"), desc = "This quest only, until you log out.", fn = function() QR.SkipQuest(q.id, q.title) end }
    end
  end
  items[#items + 1] = { label = "Skip this stop", desc = "Until you log out. \"Your changes\" on the route undoes it.",
    fn = function() QR.SkipStop(stop) end }
  QR.ContextMenu(items, 230)
end

-- What a right-click on a quest offers.
function QR.QuestMenu(quest, ownerStop)
  local items = {}
  if not quest.notInLog then
    items[#items + 1] = { label = "Open in quest log", fn = function() QR.OpenQuest(quest, false) end }
  end
  items[#items + 1] = { label = "Show on map", fn = function() QR.OpenQuest(quest, true) end }
  items[#items + 1] = { label = "Link in chat", fn = function() QR.LinkInChat(QR.QuestLink(quest)) end }
  -- Your route, your call: this one quest, not its whole stop.
  if quest.id and QR.SetFirst then
    local f = QR.FirstState and QR.FirstState()
    if f and f.id == quest.id then
      items[#items + 1] = { label = "Stop doing this first", fn = function() QR.SetFirst(nil) end }
    else
      items[#items + 1] = { label = "Do this first", desc = "It leads the route, through its chain, until it's done.",
        fn = function() QR.SetFirst(quest.id, quest.title) end }
    end
  end
  if quest.id then
    local n = QR.DependentCount and QR.DependentCount(quest.id, quest.level) or 0
    local also = n > 0 and (" Also drops " .. n .. (n == 1 and " follow-up." or " follow-ups.")) or ""
    items[#items + 1] = { label = "Skip for now", desc = "Off the route until you log out." .. also,
      fn = function() QR.SkipQuest(quest.id, quest.title) end }
    items[#items + 1] = { label = "Hide from route", desc = "Until you unhide it. It stays in your quest log." .. also,
      fn = function() QR.HideQuest(quest.id, quest.title) end }
  end
  if ownerStop then
    items[#items + 1] = { label = "Skip its whole stop", desc = "Until you log out.", fn = function() QR.SkipStop(ownerStop) end }
  end
  QR.ContextMenu(items, 230)
end
