-- Headway: the session picker. At login, a dialog asks what kind of session you want today:
-- efficient leveling, chill questing, a dungeon, or a short session. Each choice shows a live
-- preview, and picking one sets the route up for it. Read-only: it changes Headway's own
-- settings, a map pin and a chat line you can copy, never anything about your character.

local _, ns = ...
local QR = ns.QR

local GOLDC, GREYC, ORANGEC, GREENC = "|cfff0c45a", "|cff9a9484", "|cffff9b30", "|cff7fd67f"

------------------------------------------------------------------------------------------
-- Previews: what the route would look like with another style or time budget
------------------------------------------------------------------------------------------

local function Summarize(result)
  local r, t = result.route, result.travel or {}
  local xp = 0
  for _, s in ipairs(r.stops or {}) do
    for _, it in ipairs(s.items or {}) do
      if it.q.bucket ~= "pickup" and not it.q.projected and it.q.xp then xp = xp + it.q.xp end
    end
  end
  return { stops = #(r.stops or {}), time = t.routeTime or 0, xp = xp }
end

-- Works the plan out with other settings for a moment, then puts everything back as it was.
function QR.PreviewRoute(style, budget)
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.opts = QuestRouteDB.opts or {}
  local o = QuestRouteDB.opts
  local s0, b0 = o.routeStyle, o.budget
  o.routeStyle, o.budget = style, budget or 0
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  local ok, res = pcall(QR.Compute)
  o.routeStyle, o.budget = s0, b0
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if not ok or not res then return nil end
  return Summarize(res)
end

-- The same, worked out in the background: a little each frame (the same budget as the main
-- window's refresh), so opening a menu never stalls the game. cb(summary) runs when it's done.
-- The other style is only in effect inside its own slices; the main window's refresh waits.
local pv = { queue = {}, cache = {} }
local pvFrame = CreateFrame("Frame")
pvFrame:Hide()
local function PvKey(style, budget)
  local st = QR.last and QR.last.st or {}
  return style .. ":" .. (budget or 0) .. ":" .. (st.level or 0) .. ":" .. (st.xp or 0) .. ":" .. #(st.quests or {})
end
local function PvDone()
  pvFrame:Hide()
  QR.previewBusy = false
  if QR.previewWantsRefresh then QR.previewWantsRefresh = false; if QR.Refresh then QR.Refresh() end end
end
pvFrame:SetScript("OnUpdate", function()
  if QR.ComputeRunning and QR.ComputeRunning() then return end -- let the window's own refresh finish first
  local job = pv.job
  if not job then
    job = table.remove(pv.queue, 1)
    if not job then PvDone() return end
    local hit = pv.cache[job.key]
    if hit and (GetTime() - hit.t) < 30 then job.cb(hit.sum) return end
    job.co = coroutine.create(QR.Compute)
    pv.job = job
    if QR.ClearRouteCache then QR.ClearRouteCache() end
  end
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.opts = QuestRouteDB.opts or {}
  local o = QuestRouteDB.opts
  local s0, b0 = o.routeStyle, o.budget
  o.routeStyle, o.budget = job.style, job.budget or 0
  QR.sliceStart = debugprofilestop()
  QR.inSlice = true
  local ok, res = coroutine.resume(job.co)
  QR.inSlice = false
  if QR.NoteSlice then QR.NoteSlice(debugprofilestop() - QR.sliceStart) end
  o.routeStyle, o.budget = s0, b0
  if coroutine.status(job.co) == "dead" then
    pv.job = nil
    if QR.ClearRouteCache then QR.ClearRouteCache() end
    local sum = (ok and res and res.route) and Summarize(res) or nil
    pv.cache[job.key] = { sum = sum, t = GetTime() }
    pcall(job.cb, sum)
  end
end)

function QR.PreviewRouteAsync(style, budget, cb)
  local key = PvKey(style, budget)
  local hit = pv.cache[key]
  if hit and (GetTime() - hit.t) < 30 then cb(hit.sum) return end
  if not (coroutine and coroutine.create and debugprofilestop) then cb(QR.PreviewRoute(style, budget)) return end
  pv.queue[#pv.queue + 1] = { style = style, budget = budget, cb = cb, key = key }
  QR.previewBusy = true
  pvFrame:Show()
end

-- Where `xp` more experience takes you, as a level with a fraction (18.73 -> 19.31).
local function LevelAfter(xp)
  local st = QR.last and QR.last.st or {}
  local level, have, need = st.level or 1, st.xp or 0, st.xpMax or 0
  if need <= 0 then return nil end
  local left = have + xp
  while left >= need and level < (QR.maxLevel or 60) do
    left = left - need
    level = level + 1
    need = (QR.xpToLevel and QR.xpToLevel[level]) or need
  end
  if level >= (QR.maxLevel or 60) then return level end
  return level + left / need
end

local function Stats(p)
  if not p then return "" end
  local line1 = p.stops .. " stops  -  ~" .. QR.FormatTime(p.time)
  if p.xp <= 0 then return line1 end
  local xp = p.xp >= 1000 and string.format("+%.1fk xp", p.xp / 1000) or ("+" .. p.xp .. " xp")
  local st = QR.last and QR.last.st or {}
  local now = (st.xpMax and st.xpMax > 0) and ((st.level or 1) + (st.xp or 0) / st.xpMax) or nil
  local after = LevelAfter(p.xp)
  local lv = ""
  if now and after then
    lv = string.format("  -  |cff7fd67f+%.1f levels|r (%.1f by the end)", after - now, math.floor(after * 10) / 10)
  end
  return line1 .. "\n" .. xp .. lv
end

-- The same in a narrow column (three short lines), for menus with long descriptions.
local function ShortStats(p)
  if not p then return "" end
  local lines = { p.stops .. " stops", "~" .. QR.FormatTime(p.time) }
  local st = QR.last and QR.last.st or {}
  local now = (st.xpMax and st.xpMax > 0) and ((st.level or 1) + (st.xp or 0) / st.xpMax) or nil
  local after = p.xp > 0 and LevelAfter(p.xp) or nil
  if now and after then
    lines[#lines + 1] = string.format("|cff7fd67f+%.1f levels|r", after - now)
  elseif p.xp > 0 then
    lines[#lines + 1] = p.xp >= 1000 and string.format("+%.1fk xp", p.xp / 1000) or ("+" .. p.xp .. " xp")
  end
  return table.concat(lines, "\n")
end

-- The best dungeon to suggest, if any is worth it.
local function DungeonPick(result)
  return QR.DungeonRunPick and QR.DungeonRunPick(result.dungeons) or nil
end

------------------------------------------------------------------------------------------
-- A ready-to-copy line for the LookingForGroup channel (you paste and send it yourself)
------------------------------------------------------------------------------------------

-- Classes that can only deal damage: saying "DPS" for them adds nothing.
local DPS_ONLY = { WARLOCK = true, MAGE = true, HUNTER = true, ROGUE = true }

-- The talent tree with the most points, by class, to the role it plays. nil = can't tell.
local TREE_ROLE = {
  WARRIOR = { "DPS", "DPS", "tank" },        -- Arms, Fury, Protection
  PALADIN = { "healer", "tank", "DPS" },     -- Holy, Protection, Retribution
  PRIEST = { "healer", "healer", "DPS" },    -- Discipline, Holy, Shadow
  SHAMAN = { "DPS", "DPS", "healer" },       -- Elemental, Enhancement, Restoration
  DRUID = { "DPS", nil, "healer" },          -- Balance, Feral (tank or DPS), Restoration
}

-- tank / healer / DPS for classes that have a choice; nil when it isn't worth saying or can't be told.
function QR.GroupRole()
  local classFile = UnitClass and select(2, UnitClass("player"))
  if not classFile or DPS_ONLY[classFile] then return nil end
  -- GearScout knows the spec you've set up for
  local api = QR.GS and QR.GS()
  if api then
    local ok, r = pcall(api.GetRole)
    if ok and r then
      if r == "tank" then return "tank" elseif r == "healer" then return "healer" else return "DPS" end
    end
  end
  -- otherwise, the talent tree with the most points
  -- (Forever keeps talents in the Traits system; QR.TalentTreePoints reads either kind)
  local okP, pts3 = pcall(function() return QR.TalentTreePoints and QR.TalentTreePoints() end)
  if okP and type(pts3) == "table" then
    local best, bestPts = nil, 0
    for tab = 1, 3 do
      local pts = pts3[tab]
      if type(pts) == "number" and pts > bestPts then best, bestPts = tab, pts end
    end
    if best and bestPts >= 5 then
      local roles = TREE_ROLE[classFile]
      return roles and roles[best] or nil
    end
  end
  return nil
end

function QR.LFGLine(d)
  local st = QR.last and QR.last.st or {}
  local names = {}
  for _, q in ipairs(d.log or {}) do if #names < 3 then names[#names + 1] = q.title end end
  local okR, role = pcall(QR.GroupRole)
  role = okR and role or nil
  return "LFG " .. d.name .. ", level " .. (st.level or "?") .. " " .. (st.class or "") .. (role and (" " .. role) or "") ..
    (#names > 0 and (", have quests: " .. table.concat(names, ", ")) or "")
end

local copyBox
function QR.ShowLFGLine(text)
  if not copyBox then
    copyBox = CreateFrame("Frame", "QuestRouteLFG", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    copyBox:SetSize(520, 78)
    copyBox:SetPoint("TOP", UIParent, "TOP", 0, -260)
    copyBox:SetFrameStrata("DIALOG")
    QR.SkinFlat(copyBox, QR.Theme.winBg, QR.Theme.winBorder, 0.97)
    copyBox.title = copyBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    copyBox.title:SetPoint("TOPLEFT", 12, -9)
    copyBox.title:SetText("Find a group: copy this line (Ctrl+C), then paste it in the LookingForGroup channel")
    copyBox.edit = CreateFrame("EditBox", nil, copyBox, "InputBoxTemplate")
    copyBox.edit:SetSize(490, 22)
    copyBox.edit:SetPoint("TOPLEFT", 16, -32)
    copyBox.edit:SetAutoFocus(true)
    copyBox.edit:SetScript("OnEscapePressed", function() copyBox:Hide() end)
    copyBox.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    local close = QR.IconButton(copyBox, "close", "Close", function() copyBox:Hide() end, 12)
    close:SetPoint("TOPRIGHT", -6, -6)
    copyBox.hint = copyBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    copyBox.hint:SetPoint("BOTTOMLEFT", 14, 8)
    copyBox.hint:SetText("Type /4 (or the channel's number) in chat, paste, and press Enter. Esc closes this.")
  end
  copyBox.edit:SetText(text or "")
  copyBox:Show()
  copyBox.edit:SetFocus()
  copyBox.edit:HighlightText()
end

------------------------------------------------------------------------------------------
-- The dialog
------------------------------------------------------------------------------------------

local dlg
local cards = {}

local function Choose(kind, arg, result)
  pv.queue = {} -- previews still waiting aren't needed now
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.lastSession = kind
  if dlg then dlg:Hide() end
  if kind == "efficient" or kind == "chill" or kind == "group" or kind == "legacy" then
    QR.SetOpt("budget", 0)
    QR.SetRouteStyle(kind, nil, true)
  elseif kind == "short" then
    QR.SetRouteStyle("efficient", nil, true)
    QR.SetOpt("budget", arg or 45)
    QuestRouteDB.lastShort = arg
  elseif kind == "dungeon" then
    QR.ShowDungeonPicker(result, true) -- you pick the dungeon; that starts the run
    return
  elseif kind == "explore" then
    QR.ShowExplorePicker(result, true) -- you pick the zone; that starts exploring
    return
  elseif kind == "questing" then
    QR.ShowQuestingPicker(result, true) -- you pick the style
    return
  end
  if QR.styleButton and QR.styleButton.Update then QR.styleButton.Update() end
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
  -- (the window may still be finishing a preview: use that preview's numbers when there is one)
  local cached = pv.cache[PvKey(kind == "short" and "efficient" or kind, kind == "short" and (arg or 45) or 0)]
  local p = (cached and cached.sum) or (QR.last and Summarize(QR.last))
  local names = { efficient = "Standard leveling", chill = "Chill questing", group = "Group questing", short = (arg or 45) .. "-minute session",
    explore = "Exploring", legacy = "Legacy leveling" }
  if QR.ShowToast then QR.ShowToast(names[kind] or "Session set", p and (Stats(p):gsub("\n", "  -  ")) or "", "check", QR.Theme.gold, "stop") end
end

-- The quick style buttons on the Quest route card: the same as picking that questing style in
-- the picker, without the dialog or the toast (the route itself shows the change).
function QR.QuickStyle(kind)
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.lastSession = kind
  QR.SetOpt("budget", 0)
  QR.SetRouteStyle(kind, nil, true)
  if QR.styleButton and QR.styleButton.Update then QR.styleButton.Update() end
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

local function Card(parent, i, pool)
  pool = pool or cards
  local c = pool[i]
  if c then return c end
  c = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  c:SetSize(484, 54)
  local T = QR.Theme
  QR.SkinFlat(c, T.cardBg, T.cardBorder)
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetSize(26, 26); c.icon:SetPoint("LEFT", 12, 0)
  c.title = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  c.title:SetPoint("TOPLEFT", 50, -9); c.title:SetJustifyH("LEFT")
  if c.title.SetWordWrap then c.title:SetWordWrap(true) end
  c.desc = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  c.desc:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3); c.desc:SetJustifyH("LEFT")
  c.desc:SetWidth(230)
  if c.desc.SetWordWrap then c.desc:SetWordWrap(true) end
  c.stats = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  c.stats:SetPoint("RIGHT", -12, 0); c.stats:SetJustifyH("RIGHT")
  if c.stats.SetSpacing then c.stats:SetSpacing(2) end
  c.hl = c:CreateTexture(nil, "BACKGROUND", nil, 2)
  c.hl:SetPoint("TOPLEFT", 1, -1); c.hl:SetPoint("BOTTOMRIGHT", -1, 1)
  c.hl:SetColorTexture(1, 1, 1, 0.06); c.hl:Hide()
  c:SetScript("OnEnter", function(self) self.hl:Show() end)
  c:SetScript("OnLeave", function(self) self.hl:Hide() end)
  c.chips = {}
  pool[i] = c
  return c
end

function QR.ShowSessionPicker(result)
  result = result or QR.last
  if not (result and result.route) then return end
  local st = result.st or {}
  local T = QR.Theme
  if not dlg then
    dlg = CreateFrame("Frame", "QuestRouteSession", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    dlg:SetWidth(516)
    dlg:SetPoint("TOP", UIParent, "TOP", 0, -120)
    dlg:SetFrameStrata("DIALOG")
    dlg:SetMovable(true); dlg:EnableMouse(true); dlg:RegisterForDrag("LeftButton")
    dlg:SetScript("OnDragStart", dlg.StartMoving)
    dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
    dlg.icon = dlg:CreateTexture(nil, "ARTWORK")
    dlg.icon:SetSize(30, 30); dlg.icon:SetPoint("TOPLEFT", 14, -14)
    dlg.icon:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\logo")
    dlg.greet = dlg:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    dlg.greet:SetPoint("TOPLEFT", dlg.icon, "TOPRIGHT", 10, -1); dlg.greet:SetJustifyH("LEFT")
    dlg.status = dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dlg.status:SetPoint("TOPLEFT", dlg.greet, "BOTTOMLEFT", 0, -4); dlg.status:SetJustifyH("LEFT")
    dlg.status:SetWidth(440)
    if dlg.status.SetWordWrap then dlg.status:SetWordWrap(true) end
    dlg.ask = dlg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dlg.close = QR.IconButton(dlg, "close", "Not now", function() dlg:Hide() end, 14)
    dlg.close:SetPoint("TOPRIGHT", -8, -8)
    dlg.later = CreateFrame("Button", nil, dlg, BackdropTemplateMixin and "BackdropTemplate" or nil)
    dlg.later:SetSize(90, 20)
    QR.SkinFlat(dlg.later, T.bar, T.cardBorder)
    dlg.later.text = dlg.later:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dlg.later.text:SetPoint("CENTER"); dlg.later.text:SetText("Not now")
    dlg.later:SetScript("OnClick", function() QR.UISound("click"); dlg:Hide() end)
    dlg.askCheck = CreateFrame("CheckButton", nil, dlg, "UICheckButtonTemplate")
    dlg.askCheck:SetSize(22, 22)
    dlg.askLabel = dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dlg.askLabel:SetPoint("LEFT", dlg.askCheck, "RIGHT", 2, 0)
    dlg.askLabel:SetText("Ask me at login")
    dlg.askCheck:SetScript("OnClick", function(self) QR.SetOpt("sessionPicker", self:GetChecked() and true or false) end)
    tinsert(UISpecialFrames, "QuestRouteSession")
  end
  QR.SkinFlat(dlg, T.winBg, T.gold, 0.97)

  -- greeting and a one-line status
  local okG, greeting = pcall(QR.PickGreeting, result)
  dlg.greet:SetText(okG and greeting or "Welcome back")
  local bits = { "Level " .. (st.level or "?") .. " " .. (st.class or "") }
  local xpMax = st.xpMax or 0
  if xpMax > 0 then bits[#bits + 1] = math.floor((st.xp or 0) / xpMax * 100) .. "% through it" end
  if xpMax > 0 and (st.rested or 0) / xpMax >= 0.05 then bits[#bits + 1] = math.floor(st.rested / xpMax * 100) .. "% rested" end
  for _, s in ipairs(result.route.stops or {}) do
    if s.ding then bits[#bits + 1] = "level " .. s.ding .. " in ~" .. QR.FormatTime(s.eta or 0) break end
  end
  local status = GREYC .. table.concat(bits, "  -  ") .. "|r"
  local v = result.verdict
  if v and v.level == "high" then status = status .. "\n" .. ORANGEC .. "Priority|r  Gear: " .. (v.advice or "") end
  for _, b in ipairs(QR.GSBagUpgrades and QR.GSBagUpgrades() or {}) do
    status = status .. "\n" .. ORANGEC .. "Priority|r  Equip " .. b.name .. " from your bags"
  end
  dlg.status:SetText(status)

  local y = -(14 + 26 + 6 + (dlg.status:GetStringHeight() or 14) + 16)
  dlg.ask:ClearAllPoints()
  dlg.ask:SetPoint("TOPLEFT", 16, y)
  dlg.ask:SetText("What kind of session?")
  y = y - 22

  -- The choices. No route previews here (they'd stall the game): the questing styles, with their
  -- previews worked out in the background, are one click further in.
  local cur = (QR.Opt and QR.Opt("routeStyle")) or "efficient"
  local d = DungeonPick(result)
  local styleNow = ({ efficient = "Standard", chill = "Chill", group = "Group", legacy = "Legacy leveling" })[cur]
  local choices = {
    { kind = "questing", icon = "trend", title = "Questing", tag = "Recommended",
      desc = "Level up with quests: Standard (the most XP for your time), Chill, Group" ..
        ((QR.LegacyData and QR.LegacyData()) and ", or Legacy leveling" or "") .. ". Pick one next.",
      stats = styleNow and (GREYC .. "now:|r\n" .. styleNow) or "" },
  }
  if d then
    choices[#choices + 1] = { kind = "dungeon", icon = "dungeon", title = "Dungeon Run",
      desc = "Pick a dungeon and the route leads you there: its quests to pick up, then the entrance. Recommended: " .. d.name .. ".",
      stats = "" }
  end
  -- Legacy: exploring (Explorer). Where you'd go, and how far along you are.
  local L = QR.LegacyData and QR.LegacyData()
  if L and not L.explore.pointDone then
    local here = st.player and st.player.mapID and L.explore.zones[(QR.MapName(st.player.mapID) or ""):lower()]
    local where = (here and not here.done and here.left > 0) and (here.name .. ": " .. here.left .. (here.left == 1 and " subzone" or " subzones") .. " left here")
      or "pick a zone next"
    choices[#choices + 1] = { kind = "explore", icon = "explore", title = "Legacy: Explore",
      desc = "Toward the Explorer point: the shortest way through subzones you haven't discovered. " .. where .. ".",
      stats = L.explore.done .. " of " .. L.explore.total .. "\nzones done" }
  end
  choices[#choices + 1] = { kind = "short", icon = "clock", title = "Short on time?", desc = "Standard, keeping the stops worth the most XP per minute.", chips = { 30, 45, 60 } }

  local last = QuestRouteDB and QuestRouteDB.lastSession
  if last == "efficient" or last == "chill" or last == "group" or last == "legacy" then last = "questing" end
  for i, ch in ipairs(choices) do
    local c = Card(dlg, i)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", 16, y)
    QR.SetIcon(c.icon, ch.icon)
    c.title:SetText(ch.title .. (ch.tag and ("  |cff7fd97f" .. ch.tag .. "|r") or "") ..
      ((ch.kind == last) and (GREYC .. "  (last time)|r") or ""))
    c.desc:SetText(ch.desc)
    c.stats:SetText(ch.stats or "")
    local border = (ch.kind == last) and T.gold or T.cardBorder
    c:SetBackdropBorderColor(border[1], border[2], border[3], 1)
    for _, chip in ipairs(c.chips) do chip:Hide() end
    if ch.chips then
      c:SetScript("OnClick", nil)
      for k, m in ipairs(ch.chips) do
        local chip = c.chips[k]
        if not chip then
          chip = CreateFrame("Button", nil, c, BackdropTemplateMixin and "BackdropTemplate" or nil)
          chip:SetSize(52, 22)
          QR.SkinFlat(chip, T.bar, T.cardBorder)
          chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
          chip.text:SetPoint("CENTER")
          chip:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(T.gold[1], T.gold[2], T.gold[3], 1) end)
          chip:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(T.cardBorder[1], T.cardBorder[2], T.cardBorder[3], 1) end)
          c.chips[k] = chip
        end
        chip:ClearAllPoints()
        chip:SetPoint("RIGHT", c, "RIGHT", -12 - (#ch.chips - k) * 58, 0)
        chip.text:SetText(m .. " min")
        chip:SetScript("OnClick", function() QR.UISound("click"); Choose("short", m, result) end)
        chip:Show()
      end
    else
      local kind = ch.kind
      c:SetScript("OnClick", function() QR.UISound("click"); Choose(kind, nil, result) end)
    end
    -- The description gets the room left of the stats (or the time buttons), and the card grows
    -- to fit it, so nothing overlaps or spills out.
    local rightW = ch.chips and (#ch.chips * 58 + 4) or (c.stats:GetStringWidth() or 0)
    c.desc:SetWidth(math.max(160, 484 - 50 - 12 - rightW - 16))
    c.title:SetWidth(math.max(160, 484 - 50 - 12 - rightW - 16))
    local textH = (c.title:GetStringHeight() or 14) + 3 + (c.desc:GetStringHeight() or 12)
    local h = math.max(54, textH + 18)
    c:SetHeight(h)
    c:Show()
    y = y - h - 6
  end
  for i = #choices + 1, #cards do cards[i]:Hide() end

  y = y - 6
  dlg.askCheck:ClearAllPoints(); dlg.askCheck:SetPoint("TOPLEFT", 14, y)
  dlg.askCheck:SetChecked(not (QR.Opt and QR.Opt("sessionPicker") == false))
  dlg.later:ClearAllPoints(); dlg.later:SetPoint("TOPRIGHT", -16, y)
  dlg:SetHeight(-y + 34)
  local base = (QR.UIScale and QR.UIScale()) or 1
  dlg:SetScale(base * (QR.checkInScale or 1.3) * 0.85)
  dlg:SetAlpha(0)
  dlg:Show()
  if QR.FadeTo then QR.FadeTo(dlg, 1, 0.25) else dlg:SetAlpha(1) end
  QR.UISound("open")
end

------------------------------------------------------------------------------------------
-- Choosing the dungeon for a Dungeon Run: every dungeon in your range, best first, with why.
------------------------------------------------------------------------------------------

-- Starts a run to `d`: the route, the entrance pinned, the LFG line to copy.
function QR.BeginDungeonRun(d)
  if not d then return end
  QR.SetOpt("budget", 0)
  if QR.styleButton and QR.styleButton.Update then QR.styleButton.Update() end
  QR.SetRouteStyle("dungeon", d)
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.cards = QuestRouteDB.cards or {}
  QuestRouteDB.cards.dungeons = false -- open the Dungeons card
  if d.entrance and QR.SetWaypoint then pcall(QR.SetWaypoint, d.entrance) end
  if QR.ShowLFGLine and QR.LFGLine then QR.ShowLFGLine(QR.LFGLine(d)) end
  if QR.ShowToast then
    QR.ShowToast("Dungeon Run: " .. d.name, "The route leads you there. Your questing route waits.", "check", QR.Theme.gold, "stop")
  end
end

local RATING = {
  high = { "GOOD", "Good with a group" },
  medium = { "MAYBE", "Worth it if a group's going" },
  low = { "IF INVITED", "Only if a group invites you" },
}
local function RatingColor(level)
  if level == "high" then return "|cff7fd97f" end
  if level == "medium" then return "|cffffd100" end
  return "|cff9a9484"
end

local ddlg
local dcards = {}

-- fromSession: opened from the session picker, so a Back button leads there again.
function QR.ShowDungeonPicker(result, fromSession)
  result = result or QR.last or {}
  local list = {}
  for _, d in ipairs(result.dungeons or {}) do
    if RATING[d.level] then list[#list + 1] = d end
  end
  if #list == 0 then
    print("|cff40ff40Headway:|r no dungeon in your level range right now.")
    return
  end
  local rec = QR.DungeonRunPick and QR.DungeonRunPick(list)
  local T = QR.Theme
  if not ddlg then
    ddlg = CreateFrame("Frame", "QuestRouteDungeonPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    ddlg:SetWidth(516)
    ddlg:SetPoint("TOP", UIParent, "TOP", 0, -120)
    ddlg:SetFrameStrata("DIALOG")
    ddlg:SetMovable(true); ddlg:EnableMouse(true); ddlg:RegisterForDrag("LeftButton")
    ddlg:SetScript("OnDragStart", ddlg.StartMoving)
    ddlg:SetScript("OnDragStop", ddlg.StopMovingOrSizing)
    ddlg.icon = ddlg:CreateTexture(nil, "ARTWORK")
    ddlg.icon:SetSize(30, 30); ddlg.icon:SetPoint("TOPLEFT", 14, -14)
    ddlg.title = ddlg:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ddlg.title:SetPoint("TOPLEFT", ddlg.icon, "TOPRIGHT", 10, -1); ddlg.title:SetJustifyH("LEFT")
    ddlg.title:SetText("Dungeon Run: pick a dungeon")
    ddlg.sub = ddlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ddlg.sub:SetPoint("TOPLEFT", ddlg.title, "BOTTOMLEFT", 0, -4); ddlg.sub:SetJustifyH("LEFT")
    ddlg.sub:SetWidth(440)
    if ddlg.sub.SetWordWrap then ddlg.sub:SetWordWrap(true) end
    ddlg.close = QR.IconButton(ddlg, "close", "Not now", function() ddlg:Hide() end, 14)
    ddlg.close:SetPoint("TOPRIGHT", -8, -8)
    ddlg.later = CreateFrame("Button", nil, ddlg, BackdropTemplateMixin and "BackdropTemplate" or nil)
    ddlg.later:SetSize(90, 20)
    QR.SkinFlat(ddlg.later, T.bar, T.cardBorder)
    ddlg.later.text = ddlg.later:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ddlg.later.text:SetPoint("CENTER"); ddlg.later.text:SetText("Not now")
    ddlg.later:SetScript("OnClick", function() QR.UISound("click"); ddlg:Hide() end)
    ddlg.back = CreateFrame("Button", nil, ddlg, BackdropTemplateMixin and "BackdropTemplate" or nil)
    ddlg.back:SetSize(90, 20)
    QR.SkinFlat(ddlg.back, T.bar, T.cardBorder)
    ddlg.back.text = ddlg.back:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ddlg.back.text:SetPoint("CENTER"); ddlg.back.text:SetText("< Back")
    ddlg.back:SetScript("OnClick", function(self)
      QR.UISound("click"); ddlg:Hide()
      QR.ShowSessionPicker(self.result)
    end)
    tinsert(UISpecialFrames, "QuestRouteDungeonPicker")
  end
  QR.SkinFlat(ddlg, T.winBg, T.gold, 0.97)
  QR.SetIcon(ddlg.icon, "dungeon")
  local st = result.st or {}
  ddlg.sub:SetText("Level " .. (st.level or "?") .. ": the dungeons in your range, best first. The route leads you to the one " ..
    "you pick (its quests to pick up, then the entrance), and your questing route waits until you're back out.")

  local y = -14 - 30 - 8 - math.max(12, ddlg.sub:GetStringHeight() or 24) - 10
  for i, d in ipairs(list) do
    local c = Card(ddlg, i, dcards)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", 16, y)
    QR.SetIcon(c.icon, "dungeon")
    local r = RATING[d.level]
    c.title:SetText(d.name .. "|cff9a9484  " .. d.minL .. "-" .. d.maxL .. "|r" ..
      ((rec and d == rec) and "  |cff7fd97fRecommended|r" or "") ..
      ((QR.SpelunkerNeed and QR.SpelunkerNeed(d.name)) and ("  |cffffd100Legacy: " .. QR.SpelunkerNeed(d.name) .. "|r") or ""))
    local why = {}
    for k, reason in ipairs(d.reasons or {}) do
      if k > 3 then break end
      why[#why + 1] = (reason:gsub("^%l", string.upper)) -- each reason starts its own sentence here
    end
    c.desc:SetText(r[2] .. "." .. (#why > 0 and ("  " .. table.concat(why, ". ") .. ".") or ""))
    c.stats:SetText(RatingColor(d.level) .. r[1] .. "|r")
    local border = (rec and d == rec) and T.gold or T.cardBorder
    c:SetBackdropBorderColor(border[1], border[2], border[3], 1)
    for _, chip in ipairs(c.chips) do chip:Hide() end
    local target = d
    c:SetScript("OnClick", function() QR.UISound("click"); ddlg:Hide(); QR.BeginDungeonRun(target) end)
    local rightW = c.stats:GetStringWidth() or 0
    c.desc:SetWidth(math.max(160, 484 - 50 - 12 - rightW - 16))
    c.title:SetWidth(math.max(160, 484 - 50 - 12 - rightW - 16)) -- long titles (with tags) wrap instead of running off
    local h = math.max(54, (c.title:GetStringHeight() or 14) + 3 + (c.desc:GetStringHeight() or 12) + 18)
    c:SetHeight(h)
    c:Show()
    y = y - h - 6
  end
  for i = #list + 1, #dcards do dcards[i]:Hide() end
  y = y - 6
  ddlg.later:ClearAllPoints(); ddlg.later:SetPoint("TOPRIGHT", -16, y)
  ddlg.back:ClearAllPoints(); ddlg.back:SetPoint("TOPLEFT", 16, y)
  ddlg.back.result = result
  if fromSession then ddlg.back:Show() else ddlg.back:Hide() end
  ddlg:SetHeight(-y + 34)
  local base = (QR.UIScale and QR.UIScale()) or 1
  ddlg:SetScale(base * (QR.checkInScale or 1.3) * 0.85)
  ddlg:SetAlpha(0)
  ddlg:Show()
  if QR.FadeTo then QR.FadeTo(ddlg, 1, 0.25) else ddlg:SetAlpha(1) end
  QR.UISound("open")
end

------------------------------------------------------------------------------------------
-- Choosing where to level (4.0's plan): "Show my best route", then the zones that fit, best first,
-- each with why. Picking one makes it the plan.
------------------------------------------------------------------------------------------

local zdlg
local zcards = {}
QR.zoneChooserCards = zcards -- for the tests
function QR.zoneChooserShown() return zdlg and zdlg:IsShown() or false end

function QR.ShowZoneChooser(result)
  result = result or QR.last or {}
  local list, advice, dungeon = {}, nil, nil
  if QR.PlanZoneOptions then
    local l, _, a, d = QR.PlanZoneOptions(result)
    list, advice, dungeon = l or {}, a, d
  end
  local T = QR.Theme
  if not zdlg then
    zdlg = CreateFrame("Frame", "QuestRouteZoneChooser", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    zdlg:SetWidth(516)
    zdlg:SetPoint("TOP", UIParent, "TOP", 0, -120)
    zdlg:SetFrameStrata("DIALOG")
    zdlg:SetMovable(true); zdlg:EnableMouse(true); zdlg:RegisterForDrag("LeftButton")
    zdlg:SetScript("OnDragStart", zdlg.StartMoving)
    zdlg:SetScript("OnDragStop", zdlg.StopMovingOrSizing)
    zdlg.icon = zdlg:CreateTexture(nil, "ARTWORK")
    zdlg.icon:SetSize(30, 30); zdlg.icon:SetPoint("TOPLEFT", 14, -14)
    zdlg.title = zdlg:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    zdlg.title:SetPoint("TOPLEFT", zdlg.icon, "TOPRIGHT", 10, -1); zdlg.title:SetJustifyH("LEFT")
    zdlg.title:SetText("Where to level")
    zdlg.sub = zdlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    zdlg.sub:SetPoint("TOPLEFT", zdlg.title, "BOTTOMLEFT", 0, -4); zdlg.sub:SetJustifyH("LEFT")
    zdlg.sub:SetWidth(440)
    if zdlg.sub.SetWordWrap then zdlg.sub:SetWordWrap(true) end
    zdlg.close = QR.IconButton(zdlg, "close", "Close", function() zdlg:Hide() end, 14)
    zdlg.close:SetPoint("TOPRIGHT", -8, -8)
    zdlg.later = CreateFrame("Button", nil, zdlg, BackdropTemplateMixin and "BackdropTemplate" or nil)
    zdlg.later:SetSize(90, 20)
    QR.SkinFlat(zdlg.later, T.bar, T.cardBorder)
    zdlg.later.text = zdlg.later:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    zdlg.later.text:SetPoint("CENTER"); zdlg.later.text:SetText("Close")
    zdlg.later:SetScript("OnClick", function() QR.UISound("click"); zdlg:Hide() end)
    tinsert(UISpecialFrames, "QuestRouteZoneChooser")
  end
  QR.SkinFlat(zdlg, T.winBg, T.gold, 0.97)
  QR.SetIcon(zdlg.icon, "zone")
  local st = result.st or {}
  zdlg.sub:SetText("Level " .. (st.level or "?") .. ". Your route stays in the zone you pick, wherever you are; " ..
    "quests elsewhere wait under Other zones." .. (advice and ("\n|cffffd100" .. advice .. "|r") or ""))

  local y = -14 - 30 - 8 - math.max(12, zdlg.sub:GetStringHeight() or 24) - 10
  local function place(i, iconKey, title, desc, right, border, onClick)
    local c = Card(zdlg, i, zcards)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", 16, y)
    QR.SetIcon(c.icon, iconKey)
    c.title:SetText(title)
    c.desc:SetText(desc)
    c.stats:SetText(right or "")
    c:SetBackdropBorderColor(border[1], border[2], border[3], 1)
    for _, chip in ipairs(c.chips) do chip:Hide() end
    c:SetScript("OnClick", function() QR.UISound("click"); zdlg:Hide(); onClick() end)
    local rightW = c.stats:GetStringWidth() or 0
    c.desc:SetWidth(math.max(160, 484 - 50 - 12 - rightW - 16))
    c.title:SetWidth(math.max(160, 484 - 50 - 12 - rightW - 16))
    local h = math.max(46, (c.title:GetStringHeight() or 14) + 3 + (c.desc:GetStringHeight() or 12) + 18)
    c:SetHeight(h)
    c:Show()
    y = y - h - 6
  end
  -- (The best zone is first, marked Best pick: choosing it is "show my best route".)
  local n = 0
  for _, e in ipairs(list) do
    n = n + 1
    local tags = (e.best and "  |cff7fd97fRecommended|r" or "") .. (e.current and "  |cffffd100Your zone now|r" or "")
    local hex = (QR.colorHex and QR.colorHex[e.rangeColor or "yellow"]) or "9a9484"
    if e.rangeColor == "yellow" then hex = "ffd100" end -- the game's own yellow reads better than pure yellow here
    local range = e.min and ("|cff" .. hex .. "  " .. e.min .. "-" .. e.max .. "|r") or ""
    local target = e.uiMap
    place(n, "zone", e.name .. range .. tags, (e.why ~= "" and (e.why:gsub("^%l", string.upper) .. ".") or ""),
      RatingColor(e.verdictLevel) .. e.verdict .. "|r", e.best and T.gold or T.cardBorder, function() QR.SetPlanZone(target) end)
  end
  -- a dungeon, when the zones are thin and one's worth it
  if dungeon then
    n = n + 1
    local d = dungeon
    place(n, "dungeon", "Run " .. d.name .. "|cff9a9484  " .. (d.minL or "") .. "-" .. (d.maxL or "") .. "|r",
      "A Dungeon Run: its quests to pick up, then the entrance. Your questing route waits until you're back out.",
      nil, T.cardBorder, function() if QR.BeginDungeonRun then QR.BeginDungeonRun(d) end end)
  end
  for i = n + 1, #zcards do zcards[i]:Hide() end
  y = y - 6
  zdlg.later:ClearAllPoints(); zdlg.later:SetPoint("TOPRIGHT", -16, y)
  zdlg:SetHeight(-y + 34)
  local base = (QR.UIScale and QR.UIScale()) or 1
  zdlg:SetScale(base * (QR.checkInScale or 1.3) * 0.85)
  zdlg:SetAlpha(0)
  zdlg:Show()
  if QR.FadeTo then QR.FadeTo(zdlg, 1, 0.25) else zdlg:SetAlpha(1) end
  QR.UISound("open")
end

------------------------------------------------------------------------------------------
-- Your changes (4.0): what you skipped, hid or chose, each with an undo; reset the route.
------------------------------------------------------------------------------------------

local cdlg
local ccards = {}
QR.changesCards = ccards -- for the tests

local function FlatButton(parent, label, w)
  local T = QR.Theme
  local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(w or 100, 20)
  QR.SkinFlat(b, T.bar, T.cardBorder)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.text:SetPoint("CENTER"); b.text:SetText(label)
  return b
end

function QR.ShowYourChanges()
  local T = QR.Theme
  if not cdlg then
    cdlg = CreateFrame("Frame", "QuestRouteYourChanges", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    cdlg:SetWidth(516)
    cdlg:SetPoint("TOP", UIParent, "TOP", 0, -120)
    cdlg:SetFrameStrata("DIALOG")
    cdlg:SetMovable(true); cdlg:EnableMouse(true); cdlg:RegisterForDrag("LeftButton")
    cdlg:SetScript("OnDragStart", cdlg.StartMoving)
    cdlg:SetScript("OnDragStop", cdlg.StopMovingOrSizing)
    cdlg.icon = cdlg:CreateTexture(nil, "ARTWORK")
    cdlg.icon:SetSize(30, 30); cdlg.icon:SetPoint("TOPLEFT", 14, -14)
    cdlg.title = cdlg:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cdlg.title:SetPoint("TOPLEFT", cdlg.icon, "TOPRIGHT", 10, -1); cdlg.title:SetJustifyH("LEFT")
    cdlg.title:SetText("Your changes")
    cdlg.sub = cdlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cdlg.sub:SetPoint("TOPLEFT", cdlg.title, "BOTTOMLEFT", 0, -4); cdlg.sub:SetJustifyH("LEFT")
    cdlg.sub:SetWidth(440)
    if cdlg.sub.SetWordWrap then cdlg.sub:SetWordWrap(true) end
    cdlg.close = QR.IconButton(cdlg, "close", "Close", function() cdlg:Hide() end, 14)
    cdlg.close:SetPoint("TOPRIGHT", -8, -8)
    cdlg.done = FlatButton(cdlg, "Close", 90)
    cdlg.done:SetScript("OnClick", function() QR.UISound("click"); cdlg:Hide() end)
    -- Reset asks once more before it clears anything (it can undo a lot at once).
    cdlg.reset = FlatButton(cdlg, "Reset route", 120)
    cdlg.reset:SetScript("OnClick", function(self)
      QR.UISound("click")
      if not self.armed then
        self.armed = true
        self.text:SetText("Click again to reset")
        return
      end
      self.armed = nil
      if QR.UnskipAll then QR.UnskipAll() end
      local plan = QuestRouteCharDB and QuestRouteCharDB.plan
      if plan and plan.chosen and QR.BestPlan then QR.BestPlan() end
      QR.ShowYourChanges()
    end)
    cdlg.unhide = FlatButton(cdlg, "Unhide all", 100)
    cdlg.unhide:SetScript("OnClick", function() QR.UISound("click"); if QR.UnhideAll then QR.UnhideAll() end; QR.ShowYourChanges() end)
    tinsert(UISpecialFrames, "QuestRouteYourChanges")
  end
  QR.SkinFlat(cdlg, T.winBg, T.gold, 0.97)
  QR.SetIcon(cdlg.icon, "next")
  cdlg.reset.armed = nil
  cdlg.reset.text:SetText("Reset route")

  local list = QR.YourChanges and QR.YourChanges() or {}
  local plan = QuestRouteCharDB and QuestRouteCharDB.plan
  local entries = {}
  if plan and plan.chosen then
    entries[#entries + 1] = { title = "Your zone: " .. (plan.name or "?"), desc = "You chose it. Click to go back to Headway's best pick.",
      undo = function() if QR.BestPlan then QR.BestPlan() end end }
  end
  local hidden = 0
  for _, c in ipairs(list) do
    if c.kind == "hide" then
      hidden = hidden + 1
      entries[#entries + 1] = { title = "Hidden: " .. c.title, desc = "Off the route until you unhide it. Click to unhide.", undo = c.undo }
    else
      entries[#entries + 1] = { title = "Skipped: " .. c.title, desc = "Off the route until you log out. Click to bring it back.", undo = c.undo }
    end
  end
  cdlg.sub:SetText(#entries == 0 and "Nothing changed: this is Headway's recommended route." or
    "Click any of these to undo it. Reset route brings back everything you skipped and Headway's own zone pick; hidden quests stay hidden.")

  local y = -14 - 30 - 8 - math.max(12, cdlg.sub:GetStringHeight() or 24) - 10
  for i, e in ipairs(entries) do
    local c = Card(cdlg, i, ccards)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", 16, y)
    QR.SetIcon(c.icon, e.title:find("^Hidden") and "abandon" or e.title:find("^Your zone") and "zone" or "next")
    c.title:SetText(e.title)
    c.desc:SetText(e.desc)
    c.stats:SetText("|cff9a9484Undo|r")
    c:SetBackdropBorderColor(T.cardBorder[1], T.cardBorder[2], T.cardBorder[3], 1)
    for _, chip in ipairs(c.chips) do chip:Hide() end
    local undo = e.undo
    c:SetScript("OnClick", function() QR.UISound("click"); undo(); QR.ShowYourChanges() end)
    c.desc:SetWidth(400); c.title:SetWidth(400)
    local h = math.max(42, (c.title:GetStringHeight() or 14) + 3 + (c.desc:GetStringHeight() or 12) + 16)
    c:SetHeight(h)
    c:Show()
    y = y - h - 6
  end
  for i = #entries + 1, #ccards do ccards[i]:Hide() end
  y = y - 6
  cdlg.done:ClearAllPoints(); cdlg.done:SetPoint("TOPRIGHT", -16, y)
  cdlg.reset:ClearAllPoints(); cdlg.reset:SetPoint("TOPLEFT", 16, y)
  if #entries > hidden then cdlg.reset:Show() else cdlg.reset:Hide() end
  cdlg.unhide:ClearAllPoints(); cdlg.unhide:SetPoint("LEFT", cdlg.reset, "RIGHT", 8, 0)
  if hidden >= 2 then cdlg.unhide:Show() else cdlg.unhide:Hide() end
  if not cdlg.reset:IsShown() then cdlg.unhide:ClearAllPoints(); cdlg.unhide:SetPoint("TOPLEFT", 16, y) end
  cdlg:SetHeight(-y + 34)
  local base = (QR.UIScale and QR.UIScale()) or 1
  cdlg:SetScale(base * (QR.checkInScale or 1.3) * 0.85)
  if not cdlg:IsShown() then
    cdlg:SetAlpha(0)
    cdlg:Show()
    if QR.FadeTo then QR.FadeTo(cdlg, 1, 0.25) else cdlg:SetAlpha(1) end
    QR.UISound("open")
  end
end

------------------------------------------------------------------------------------------
-- Choosing the zone to explore (Legacy: Explorer): every zone with subzones left, the ones in
-- your level range first, then the most left to discover.
------------------------------------------------------------------------------------------

local xdlg
local xcards = {}

function QR.BeginExplore(zoneName)
  QR.SetOpt("budget", 0)
  QR.SetRouteStyle("explore", zoneName, true)
  if QR.styleButton and QR.styleButton.Update then QR.styleButton.Update() end
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
  -- (from your exploration progress itself: the new route may still be being worked out)
  local L = QR.LegacyData and QR.LegacyData()
  local z = L and L.explore.zones[zoneName:lower()]
  if QR.ShowToast then
    QR.ShowToast("Exploring " .. zoneName, z and (z.left .. " of " .. #z.subs .. " subzones left to discover") or "", "zone", QR.Theme.gold, "stop")
  end
end

function QR.ShowExplorePicker(result, fromSession)
  result = result or QR.last or {}
  local st = result.st or {}
  local list = QR.ExploreZoneList and QR.ExploreZoneList(st) or {}
  if #list == 0 then
    print("|cff40ff40Headway:|r nothing left to explore" .. (QR.LegacyData and QR.LegacyData() and "." or " (no Legacy data from the game yet)."))
    return
  end
  local T = QR.Theme
  local W = 516
  if not xdlg then
    xdlg = CreateFrame("Frame", "QuestRouteExplorePicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    xdlg:SetWidth(W)
    xdlg:SetPoint("TOP", UIParent, "TOP", 0, -100)
    xdlg:SetFrameStrata("DIALOG")
    xdlg:SetMovable(true); xdlg:EnableMouse(true); xdlg:RegisterForDrag("LeftButton")
    xdlg:SetScript("OnDragStart", xdlg.StartMoving)
    xdlg:SetScript("OnDragStop", xdlg.StopMovingOrSizing)
    xdlg.icon = xdlg:CreateTexture(nil, "ARTWORK")
    xdlg.icon:SetSize(30, 30); xdlg.icon:SetPoint("TOPLEFT", 14, -14)
    xdlg.title = xdlg:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    xdlg.title:SetPoint("TOPLEFT", xdlg.icon, "TOPRIGHT", 10, -1); xdlg.title:SetJustifyH("LEFT")
    xdlg.title:SetText("Explore: pick a zone")
    xdlg.sub = xdlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    xdlg.sub:SetPoint("TOPLEFT", xdlg.title, "BOTTOMLEFT", 0, -4); xdlg.sub:SetJustifyH("LEFT")
    xdlg.sub:SetWidth(440)
    if xdlg.sub.SetWordWrap then xdlg.sub:SetWordWrap(true) end
    xdlg.close = QR.IconButton(xdlg, "close", "Not now", function() xdlg:Hide() end, 14)
    xdlg.close:SetPoint("TOPRIGHT", -8, -8)
    xdlg.scroll = CreateFrame("ScrollFrame", "QuestRouteExploreScroll", xdlg, "UIPanelScrollFrameTemplate")
    xdlg.child = CreateFrame("Frame", nil, xdlg.scroll)
    xdlg.child:SetSize(W - 52, 10)
    xdlg.scroll:SetScrollChild(xdlg.child)
    xdlg.later = CreateFrame("Button", nil, xdlg, BackdropTemplateMixin and "BackdropTemplate" or nil)
    xdlg.later:SetSize(90, 20)
    QR.SkinFlat(xdlg.later, T.bar, T.cardBorder)
    xdlg.later.text = xdlg.later:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    xdlg.later.text:SetPoint("CENTER"); xdlg.later.text:SetText("Not now")
    xdlg.later:SetScript("OnClick", function() QR.UISound("click"); xdlg:Hide() end)
    xdlg.back = CreateFrame("Button", nil, xdlg, BackdropTemplateMixin and "BackdropTemplate" or nil)
    xdlg.back:SetSize(90, 20)
    QR.SkinFlat(xdlg.back, T.bar, T.cardBorder)
    xdlg.back.text = xdlg.back:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    xdlg.back.text:SetPoint("CENTER"); xdlg.back.text:SetText("< Back")
    xdlg.back:SetScript("OnClick", function(self)
      QR.UISound("click"); xdlg:Hide()
      QR.ShowSessionPicker(self.result)
    end)
    tinsert(UISpecialFrames, "QuestRouteExplorePicker")
  end
  QR.SkinFlat(xdlg, T.winBg, T.gold, 0.97)
  QR.SetIcon(xdlg.icon, "explore")
  local L = QR.LegacyData and QR.LegacyData()
  xdlg.sub:SetText("Level " .. (st.level or "?") .. ". Best fits first (your level, your faction's zones), then the ones you're closest to finishing, then the nearest. " ..
    "The route takes the shortest way through the one you pick; your questing route waits. Times are as the crow flies, on foot." ..
    (L and ("  Explorer: " .. L.explore.done .. " of " .. L.explore.total .. " zones done.") or ""))

  local top = -14 - 30 - 8 - math.max(12, xdlg.sub:GetStringHeight() or 24) - 10
  local cw = W - 52
  local y = 0
  local shownRange = nil
  for i, z in ipairs(list) do
    local c = Card(xdlg.child, i, xcards)
    c:SetWidth(cw)
    c:ClearAllPoints()
    -- a gap between the zones for your level and the rest
    if shownRange ~= nil and z.tier ~= shownRange then y = y - 8 end
    shownRange = z.tier
    c:SetPoint("TOPLEFT", 0, y)
    QR.SetIcon(c.icon, "explore")
    local tags = {}
    if z.here then tags[#tags + 1] = "|cff7fd97fYou're here|r"
    elseif z.distance then
      local secs = z.distance / ((QR.TravelSpeed and QR.TravelSpeed(st.level or 1)) or 7)
      tags[#tags + 1] = "|cff9ad0ff" .. (secs < 60 and "<1 min away" or ("~" .. QR.FormatTime(secs) .. " away")) .. "|r"
    elseif z.otherCont then
      tags[#tags + 1] = "|cff9ad0ffOther continent|r"
    end
    if z.relation == 2 then tags[#tags + 1] = "|cffff8040Enemy territory|r"
    elseif z.relation == 1 then tags[#tags + 1] = "|cff9a9484Contested|r" end
    if z.tooHigh then tags[#tags + 1] = "|cffff8040Well above your level|r" end
    c.title:SetText(z.name .. (z.min and ("|cff9a9484  " .. (z.min == z.max and z.min or (z.min .. "-" .. z.max)) .. "|r") or "") ..
      (#tags > 0 and ("  " .. table.concat(tags, "  ")) or ""))
    local names = {}
    for k = 1, math.min(3, #z.names) do names[k] = z.names[k] end
    c.desc:SetText(z.cont .. ". Left: " .. table.concat(names, ", ") .. (#z.names > 3 and (" and " .. (#z.names - 3) .. " more") or "") .. ".")
    c.stats:SetText((z.inRange and "|cffffd100" or "|cff9a9484") .. z.left .. " of " .. z.total .. "|r\n|cff9a9484left|r")
    local border = z.here and T.gold or T.cardBorder
    c:SetBackdropBorderColor(border[1], border[2], border[3], 1)
    for _, chip in ipairs(c.chips) do chip:Hide() end
    local name = z.name
    c:SetScript("OnClick", function() QR.UISound("click"); xdlg:Hide(); QR.BeginExplore(name) end)
    local rightW = c.stats:GetStringWidth() or 0
    c.desc:SetWidth(math.max(140, cw - 50 - 12 - rightW - 16))
    c.title:SetWidth(math.max(140, cw - 50 - 12 - rightW - 16))
    local h = math.max(48, (c.title:GetStringHeight() or 14) + 3 + (c.desc:GetStringHeight() or 12) + 16)
    c:SetHeight(h)
    c:Show()
    y = y - h - 5
  end
  for i = #list + 1, #xcards do xcards[i]:Hide() end
  xdlg.child:SetHeight(-y)
  local viewH = math.min(-y, 430)
  xdlg.scroll:ClearAllPoints()
  xdlg.scroll:SetPoint("TOPLEFT", 16, top)
  xdlg.scroll:SetSize(cw, viewH)
  local by = top - viewH - 10
  xdlg.later:ClearAllPoints(); xdlg.later:SetPoint("TOPRIGHT", -16, by)
  xdlg.back:ClearAllPoints(); xdlg.back:SetPoint("TOPLEFT", 16, by)
  xdlg.back.result = result
  if fromSession then xdlg.back:Show() else xdlg.back:Hide() end
  xdlg:SetHeight(-by + 34)
  xdlg.scroll:SetVerticalScroll(0)
  local base = (QR.UIScale and QR.UIScale()) or 1
  xdlg:SetScale(base * (QR.checkInScale or 1.3) * 0.85)
  xdlg:SetAlpha(0)
  xdlg:Show()
  if QR.FadeTo then QR.FadeTo(xdlg, 1, 0.25) else xdlg:SetAlpha(1) end
  QR.UISound("open")
end

------------------------------------------------------------------------------------------
-- Choosing how to quest: Standard, Chill, Group, Legacy leveling. Each shows a preview of its
-- route, worked out in the background so the menu opens at once.
------------------------------------------------------------------------------------------

local qdlg
local qcards = {}

function QR.ShowQuestingPicker(result, fromSession)
  result = result or QR.last or {}
  local st = result.st or {}
  local T = QR.Theme
  if not qdlg then
    qdlg = CreateFrame("Frame", "QuestRouteQuestingPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    qdlg:SetWidth(516)
    qdlg:SetPoint("TOP", UIParent, "TOP", 0, -120)
    qdlg:SetFrameStrata("DIALOG")
    qdlg:SetMovable(true); qdlg:EnableMouse(true); qdlg:RegisterForDrag("LeftButton")
    qdlg:SetScript("OnDragStart", qdlg.StartMoving)
    qdlg:SetScript("OnDragStop", qdlg.StopMovingOrSizing)
    qdlg.icon = qdlg:CreateTexture(nil, "ARTWORK")
    qdlg.icon:SetSize(30, 30); qdlg.icon:SetPoint("TOPLEFT", 14, -14)
    qdlg.title = qdlg:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    qdlg.title:SetPoint("TOPLEFT", qdlg.icon, "TOPRIGHT", 10, -1); qdlg.title:SetJustifyH("LEFT")
    qdlg.title:SetText("Questing: pick a style")
    qdlg.sub = qdlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    qdlg.sub:SetPoint("TOPLEFT", qdlg.title, "BOTTOMLEFT", 0, -4); qdlg.sub:SetJustifyH("LEFT")
    qdlg.sub:SetWidth(440)
    if qdlg.sub.SetWordWrap then qdlg.sub:SetWordWrap(true) end
    qdlg.close = QR.IconButton(qdlg, "close", "Not now", function() qdlg:Hide() end, 14)
    qdlg.close:SetPoint("TOPRIGHT", -8, -8)
    local function flat(label, fn)
      local b = CreateFrame("Button", nil, qdlg, BackdropTemplateMixin and "BackdropTemplate" or nil)
      b:SetSize(90, 20)
      QR.SkinFlat(b, T.bar, T.cardBorder)
      b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      b.text:SetPoint("CENTER"); b.text:SetText(label)
      b:SetScript("OnClick", fn)
      return b
    end
    qdlg.later = flat("Not now", function() QR.UISound("click"); qdlg:Hide() end)
    qdlg.back = flat("< Back", function(self) QR.UISound("click"); qdlg:Hide(); QR.ShowSessionPicker(self.result) end)
    qdlg:SetScript("OnHide", function() pv.queue = {} end) -- closed: no need to finish the previews
    tinsert(UISpecialFrames, "QuestRouteQuestingPicker")
  end
  QR.SkinFlat(qdlg, T.winBg, T.gold, 0.97)
  QR.SetIcon(qdlg.icon, "trend")
  qdlg.sub:SetText("Level " .. (st.level or "?") .. ". Each style plans the route differently; the numbers are a preview of " ..
    "each one's route from where you are now.")

  local cur = (QR.Opt and QR.Opt("routeStyle")) or "efficient"
  local list = {
    { kind = "efficient", icon = "trend", title = "Standard", tag = "Recommended", desc = "The most XP for your time." },
    { kind = "chill", icon = "star", title = "Chill", desc = "No long grinds or hard quests, fewer pick-ups." },
    { kind = "group", icon = "party", title = "Group", desc = "Playing with friends: elite quests go on the route, dungeons rank higher." },
  }
  if QR.LegacyData and QR.LegacyData() then
    list[#list + 1] = { kind = "legacy", icon = "explore", title = "Legacy leveling",
      desc = "Standard questing that also works toward Legacy points: quests in subzones you haven't discovered go first, nearby subzones join the route, and Spelunker dungeons rank higher." }
  end

  local y = -14 - 30 - 8 - math.max(12, qdlg.sub:GetStringHeight() or 24) - 10
  for i, ch in ipairs(list) do
    local c = Card(qdlg, i, qcards)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", 16, y)
    QR.SetIcon(c.icon, ch.icon)
    c.title:SetText(ch.title .. (ch.tag and ("  |cff7fd97f" .. ch.tag .. "|r") or "") ..
      ((ch.kind == cur) and (GREYC .. "  (now)|r") or ""))
    c.desc:SetText(ch.desc)
    c.stats:SetText(GREYC .. "working\nit out...|r")
    local border = (ch.kind == cur) and T.gold or T.cardBorder
    c:SetBackdropBorderColor(border[1], border[2], border[3], 1)
    for _, chip in ipairs(c.chips) do chip:Hide() end
    local kind = ch.kind
    c:SetScript("OnClick", function() QR.UISound("click"); qdlg:Hide(); Choose(kind, nil, result) end)
    -- the preview numbers get a fixed column on the right; the text gets the rest
    local colW = 96
    c.stats:SetWidth(colW)
    if c.stats.SetWordWrap then c.stats:SetWordWrap(true) end
    local w = 484 - 50 - 12 - colW - 14
    c.desc:SetWidth(w); c.title:SetWidth(w)
    local h = math.max(62, (c.title:GetStringHeight() or 14) + 3 + (c.desc:GetStringHeight() or 12) + 18)
    c:SetHeight(h)
    c:Show()
    y = y - h - 6
    -- the preview: this style's route, worked out in the background
    local budget0 = (cur == kind) and (QR.Opt("budget") or 0) or 0
    if cur == kind and budget0 == 0 and result.route then
      c.stats:SetText(ShortStats(Summarize(result)))
    else
      QR.PreviewRouteAsync(kind, 0, function(sum)
        if c:IsShown() and qdlg:IsShown() then c.stats:SetText(sum and ShortStats(sum) or (GREYC .. "no preview|r")) end
      end)
    end
  end
  for i = #list + 1, #qcards do qcards[i]:Hide() end
  y = y - 6
  qdlg.later:ClearAllPoints(); qdlg.later:SetPoint("TOPRIGHT", -16, y)
  qdlg.back:ClearAllPoints(); qdlg.back:SetPoint("TOPLEFT", 16, y)
  qdlg.back.result = result
  if fromSession then qdlg.back:Show() else qdlg.back:Hide() end
  qdlg:SetHeight(-y + 34)
  local base = (QR.UIScale and QR.UIScale()) or 1
  qdlg:SetScale(base * (QR.checkInScale or 1.3) * 0.85)
  qdlg:SetAlpha(0)
  qdlg:Show()
  if QR.FadeTo then QR.FadeTo(qdlg, 1, 0.25) else qdlg:SetAlpha(1) end
  QR.UISound("open")
end
