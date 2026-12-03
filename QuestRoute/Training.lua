-- Headway: training advice.
--
-- When you open your class trainer, Headway notes everything it lists (spell, rank,
-- level, cost), now and for later levels. It also counts the spells you cast. Then:
--   worth training: new spells, and new ranks of spells you use;
--   can skip:       new ranks of spells you haven't cast lately.
-- It only reads the trainer's list; you choose what to buy.

local _, ns = ...
local QR = ns.QR

QR.trainingRules = {
  minCasts = 150,  -- casts tracked before "you haven't cast it" means anything
  decayAt = 2000,  -- halve the counts past this many, so recent play matters most
}

local function DB()
  local db = QR.CharDB and QR.CharDB()
  if not db then QuestRouteCharDB = QuestRouteCharDB or {}; db = QuestRouteCharDB end
  db.casts = db.casts or { total = 0, by = {} }
  return db
end

local function RankNum(text)
  return tonumber(tostring(text or ""):match("(%d+)")) or 0
end

------------------------------------------------------------------------------------------
-- What you cast
------------------------------------------------------------------------------------------

local function SpellNameOf(id)
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok and n then return n end
  end
  if GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, id)
    if ok and n then return n end
  end
end

function QR.NoteCast(spellID)
  local name = spellID and SpellNameOf(spellID)
  if not name then return end
  local c = DB().casts
  c.by[name] = (c.by[name] or 0) + 1
  c.total = (c.total or 0) + 1
  if c.total >= QR.trainingRules.decayAt then
    for k, v in pairs(c.by) do c.by[k] = math.floor(v / 2) end
    c.total = math.floor(c.total / 2)
  end
end

------------------------------------------------------------------------------------------
-- What you know (highest rank of each spell in your spellbook)
------------------------------------------------------------------------------------------

-- The spellbook only changes when you learn something, so it's read once and kept until then.
local knownCache
function QR.ClearKnownSpells() knownCache = nil end
-- The spellbook also lists spells you haven't learned yet (greyed out, "future" spells): those
-- aren't known, or a spell the trainer offers right now would look already learned.
local function Future(i, bank)
  if C_SpellBook and C_SpellBook.GetSpellBookItemType then
    local ok, kind = pcall(C_SpellBook.GetSpellBookItemType, i, bank)
    local future = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
    if ok and kind ~= nil and future ~= nil then return kind == future end
  end
  if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
    local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
    local future = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
    if ok and type(info) == "table" and info.itemType ~= nil and future ~= nil then return info.itemType == future end
  end
  if GetSpellBookItemInfo then
    local ok, kind = pcall(GetSpellBookItemInfo, i, type(bank) == "string" and bank or (BOOKTYPE_SPELL or "spell"))
    if ok and kind == "FUTURESPELL" then return true end
  end
  return false
end

local function KnownRanks()
  if knownCache then return knownCache end
  local known = {}
  local function add(name, sub)
    if name then
      local r = RankNum(sub)
      if r == 0 then r = 1 end
      if not known[name] or r > known[name] then known[name] = r end
    end
  end
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemName then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local okN, lines = pcall(C_SpellBook.GetNumSpellBookSkillLines)
    for l = 1, (okN and lines or 0) do
      local okL, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, l)
      if okL and type(info) == "table" and info.itemIndexOffset and info.numSpellBookItems then
        for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
          local ok, name, sub = pcall(C_SpellBook.GetSpellBookItemName, i, bank)
          if ok and not Future(i, bank) then add(name, sub) end
        end
      end
    end
  elseif GetNumSpellTabs and GetSpellTabInfo then
    local getName = GetSpellBookItemName or GetSpellName
    for tab = 1, (GetNumSpellTabs() or 0) do
      local ok, _, _, offset, num = pcall(GetSpellTabInfo, tab)
      if ok and offset and num then
        for i = offset + 1, offset + num do
          local okN, name, sub = pcall(getName, i, BOOKTYPE_SPELL or "spell")
          if okN and not Future(i, BOOKTYPE_SPELL or "spell") then add(name, sub) end
        end
      end
    end
  end
  knownCache = known
  return known
end

------------------------------------------------------------------------------------------
-- The trainer's list
------------------------------------------------------------------------------------------

local KINDS = { available = true, unavailable = true, used = true, header = true }

function QR.ScanTrainer()
  if IsTradeskillTrainer and IsTradeskillTrainer() then return end
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return end
  -- read every entry, including ones for later levels, then put your filters back
  local filters = {}
  if GetTrainerServiceTypeFilter and SetTrainerServiceTypeFilter then
    for _, kind in ipairs({ "available", "unavailable", "used" }) do
      local ok, on = pcall(GetTrainerServiceTypeFilter, kind)
      filters[kind] = ok and on
      -- some builds use true/false, older ones 1/0: answer in the same form
      pcall(SetTrainerServiceTypeFilter, kind, type(on) == "boolean" and true or 1)
    end
  end
  local list = {}
  local n = GetNumTrainerServices() or 0
  for i = 1, n do
    local ok, name, sub, category, d4, d5 = pcall(GetTrainerServiceInfo, i)
    -- Two layouts: (name, rank, type, ...) and, on WoW Forever, (name, type, icon, level, rank).
    local lvl
    if KINDS[sub] then
      category, lvl, sub = sub, d4, d5
    end
    if ok and name and category ~= "header" then
      local req = GetTrainerServiceLevelReq and select(2, pcall(GetTrainerServiceLevelReq, i)) or nil
      req = req or lvl
      local cost = GetTrainerServiceCost and select(2, pcall(GetTrainerServiceCost, i)) or nil
      list[#list + 1] = { name = name, rank = RankNum(sub), req = tonumber(req) or 0, cost = tonumber(cost) or 0 }
    end
  end
  if GetTrainerServiceTypeFilter and SetTrainerServiceTypeFilter then
    for kind, on in pairs(filters) do
      if type(on) == "boolean" then pcall(SetTrainerServiceTypeFilter, kind, on)
      else pcall(SetTrainerServiceTypeFilter, kind, (on and on ~= 0) and 1 or 0) end
    end
  end
  if #list > 0 then
    local db = DB()
    db.trainer = { list = list, level = UnitLevel and UnitLevel("player") or 0 }
  end
  return #list
end

-- /hw trainer: what the game reports at the trainer you have open, and what Headway makes of it,
-- for reporting a wrong "nothing to train".
function QR.TrainerDump()
  local out = {}
  local function add(s) out[#out + 1] = s end
  local function call(f, ...) if not f then return "n/a" end local r = { pcall(f, ...) } if not r[1] then return "error" end return tostring(r[2]) .. (r[3] ~= nil and ("/" .. tostring(r[3])) or "") end
  add("Headway trainer report, level " .. tostring(UnitLevel and UnitLevel("player")) .. ", build " .. tostring(GetBuildInfo and select(4, GetBuildInfo())))
  add("trainer frame shown: " .. tostring(ClassTrainerFrame and ClassTrainerFrame:IsShown()) .. ", tradeskill: " .. call(IsTradeskillTrainer))
  add("services: " .. call(GetNumTrainerServices) .. "  filters available/unavailable/used: " .. call(GetTrainerServiceTypeFilter, "available") ..
    " " .. call(GetTrainerServiceTypeFilter, "unavailable") .. " " .. call(GetTrainerServiceTypeFilter, "used"))
  local n = GetNumTrainerServices and select(2, pcall(GetNumTrainerServices)) or 0
  local function all(f, ...)
    if not f then return "n/a" end
    local r = { pcall(f, ...) }
    if not r[1] then return "error" end
    local t = {}
    for k = 2, math.max(2, table.maxn(r)) do t[#t + 1] = tostring(r[k]) end
    return table.concat(t, " | ")
  end
  for i = 1, math.min(tonumber(n) or 0, 60) do
    add(string.format("  %d. info: %s", i, all(GetTrainerServiceInfo, i)))
    add("     req " .. call(GetTrainerServiceLevelReq, i) .. ", cost " .. call(GetTrainerServiceCost, i) ..
      ", link " .. all(GetTrainerServiceItemLink, i) .. ", ability req " .. all(GetTrainerServiceAbilityReq, i, 1) ..
      ", skill req " .. all(GetTrainerServiceSkillReq, i))
    add("     description " .. tostring(GetTrainerServiceDescription and select(2, pcall(GetTrainerServiceDescription, i)) or "n/a"):sub(1, 60))
  end
  add("C_Trainer: " .. tostring(C_Trainer ~= nil) .. ", C_TrainerInfo: " .. tostring(C_TrainerInfo ~= nil) ..
    ", GetSpellSubtext: " .. tostring(GetSpellSubtext ~= nil) .. ", IsPlayerSpell: " .. tostring(IsPlayerSpell ~= nil))
  pcall(QR.ScanTrainer) -- read it now, as the panel would
  QR.ClearKnownSpells()
  local known = KnownRanks()
  local db = DB()
  local t = db.trainer
  add("saved trainer list: " .. (t and (#t.list .. " entries, recorded at level " .. tostring(t.level)) or "none"))
  for _, e in ipairs(t and t.list or {}) do
    add(string.format("  %s rank %d req %d cost %d  known rank %s", e.name, e.rank, e.req, e.cost, tostring(known[e.name])))
  end
  local adv = QR.TrainingAdvice()
  add("advice: train " .. #adv.train .. ", skip " .. #adv.skip .. ", casts recorded " .. tostring(db.casts and db.casts.total))
  add("spellbook API: " .. ((C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines) and "C_SpellBook" or "classic") ..
    ", FutureSpell enum " .. tostring(Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell))
  local names = {}
  for k, v in pairs(known) do names[#names + 1] = k .. " " .. v end
  table.sort(names)
  add("known: " .. table.concat(names, ", "))
  return table.concat(out, "\n")
end

------------------------------------------------------------------------------------------
-- Advice
------------------------------------------------------------------------------------------

-- { train = { entries }, skip = { entries }, cost = copper, known = true when the trainer was recorded }
-- Each entry: name, rank, req, cost, why. `level` defaults to yours; `exact` = only spells
-- that first become available at that level.
function QR.TrainingAdvice(level, exact)
  local db = DB()
  local t = db.trainer
  local out = { train = {}, skip = {}, cost = 0, known = t ~= nil }
  if not t then return out end
  level = level or (UnitLevel and UnitLevel("player")) or 1
  local known = KnownRanks()
  local casts = db.casts
  local enough = (casts.total or 0) >= QR.trainingRules.minCasts
  for _, e in ipairs(t.list) do
    local have = known[e.name] or 0
    local rank = e.rank > 0 and e.rank or 1 -- spells without ranks count as rank 1
    local due = exact and e.req == level or (not exact and e.req <= level)
    if due and rank > have and e.req > 0 then
      local entry = { name = e.name, rank = e.rank, req = e.req, cost = e.cost }
      if have == 0 then
        entry.why = "new"
        out.train[#out.train + 1] = entry
      elseif not enough or (casts.by[e.name] or 0) > 0 then
        entry.why = enough and "you use it" or "upgrade"
        out.train[#out.train + 1] = entry
      else
        entry.why = "you haven't cast it lately"
        out.skip[#out.skip + 1] = entry
      end
    end
  end
  table.sort(out.train, function(a, b) return a.req < b.req end)
  for _, e in ipairs(out.train) do out.cost = out.cost + e.cost end
  return out
end

function QR.FormatMoney(copper)
  copper = math.floor(copper or 0)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  if g > 0 then return g .. "g" .. (s > 0 and (" " .. s .. "s") or "") end
  if s > 0 then return s .. "s" .. (c > 0 and (" " .. c .. "c") or "") end
  return c .. "c"
end

local function Label(e) return e.name .. (e.rank > 0 and (" " .. e.rank) or "") end

-- "Shadow Bolt 4, Corruption 3 and 1 more (1g 20s)" or nil
function QR.TrainingText(adv, count)
  if not adv or #adv.train == 0 then return nil end
  count = count or 3
  local names = {}
  for i = 1, math.min(count, #adv.train) do names[i] = Label(adv.train[i]) end
  local more = #adv.train - #names
  return table.concat(names, ", ") .. (more > 0 and (" and " .. more .. " more") or "") ..
    (adv.cost > 0 and (" (" .. QR.FormatMoney(adv.cost) .. ")") or "")
end

function QR.TrainingSkipText(adv)
  if not adv or #adv.skip == 0 then return nil end
  local names = {}
  for i = 1, math.min(3, #adv.skip) do names[i] = Label(adv.skip[i]) end
  return table.concat(names, ", ") .. (#adv.skip > 3 and (" and " .. (#adv.skip - 3) .. " more") or "")
end

------------------------------------------------------------------------------------------
-- A small panel beside the trainer window
------------------------------------------------------------------------------------------

local panel, host
local function BuildPanel()
  panel = CreateFrame("Frame", "QuestRouteTrainerPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(250, 100)
  panel:SetFrameStrata("HIGH")
  panel.logo = panel:CreateTexture(nil, "ARTWORK")
  panel.logo:SetSize(16, 16); panel.logo:SetPoint("TOPLEFT", 10, -9)
  panel.logo:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\logo")
  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  panel.title:SetPoint("LEFT", panel.logo, "RIGHT", 6, 0)
  panel.title:SetText("Training")
  panel.body = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.body:SetPoint("TOPLEFT", 12, -34); panel.body:SetWidth(226)
  panel.body:SetJustifyH("LEFT"); panel.body:SetJustifyV("TOP")
  if panel.body.SetSpacing then panel.body:SetSpacing(3) end
  panel:Hide()
end

function QR.TrainerPanelLines(adv)
  local GREYC, WHITEC, GOLDC = "|cff9e9e9e", "|cffffffff", "|cffffd100"
  local lines = {}
  if #adv.train > 0 then
    lines[#lines + 1] = GOLDC .. "Worth training|r" .. (adv.cost > 0 and (GREYC .. "  " .. QR.FormatMoney(adv.cost) .. "|r") or "")
    for i = 1, math.min(8, #adv.train) do
      local e = adv.train[i]
      lines[#lines + 1] = WHITEC .. Label(e) .. "|r" .. GREYC .. "  " .. (e.why == "new" and "new spell" or e.why) .. "|r"
    end
    if #adv.train > 8 then lines[#lines + 1] = GREYC .. "and " .. (#adv.train - 8) .. " more|r" end
  end
  if #adv.skip > 0 then
    lines[#lines + 1] = GOLDC .. "Can skip for now|r"
    for i = 1, math.min(6, #adv.skip) do
      lines[#lines + 1] = GREYC .. Label(adv.skip[i]) .. "  (" .. adv.skip[i].why .. ")|r"
    end
  end
  if #lines == 0 then lines[1] = WHITEC .. "Nothing new to train right now.|r" end
  return lines
end

function QR.UpdateTrainerPanel()
  if not (panel and host and host.IsShown and host:IsShown()) then if panel then panel:Hide() end return end
  if IsTradeskillTrainer and IsTradeskillTrainer() then panel:Hide() return end
  local ok, adv = pcall(QR.TrainingAdvice)
  if not ok or not adv then panel:Hide() return end
  QR.SkinFlat(panel, QR.Theme.winBg, QR.Theme.winBorder, 0.95)
  panel.body:SetText(table.concat(QR.TrainerPanelLines(adv), "\n"))
  panel:SetHeight(34 + (panel.body:GetStringHeight() or 40) + 12)
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, -4)
  panel:Show()
end

local function TryHook()
  local f = ClassTrainerFrame
  if f and f.HookScript and not f.qrHooked then
    f.qrHooked = true
    if not panel then BuildPanel() end
    f:HookScript("OnShow", function(self) host = self; QR.UpdateTrainerPanel() end)
    f:HookScript("OnHide", function() if panel then panel:Hide() end end)
  end
end

local scanned, scannedAt = 0, -10 -- entries read on this trainer visit, and when
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "ADDON_LOADED", "TRAINER_SHOW", "TRAINER_UPDATE", "UNIT_SPELLCAST_SUCCEEDED",
  "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3)
  if event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB" then
    QR.ClearKnownSpells()
    if QR.ClearReagentCache then QR.ClearReagentCache() end
  end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if a1 == "player" then pcall(QR.NoteCast, a3) end
  elseif event == "TRAINER_SHOW" or (event == "TRAINER_UPDATE" and scanned == 0) then
    -- Some trainers fill in their list a moment after the window opens (TRAINER_SHOW comes with
    -- an empty list), so an update reads it again until it's been read once this visit. Only
    -- until then: reading flips the trainer's filters, which fires TRAINER_UPDATE again.
    local now = GetTime and GetTime() or 0
    if event == "TRAINER_UPDATE" and now - scannedAt < 0.5 then return end
    if event == "TRAINER_SHOW" then pcall(TryHook) end
    scannedAt = now
    local ok, count = pcall(QR.ScanTrainer)
    scanned = ok and tonumber(count) or 0
    host = ClassTrainerFrame
    pcall(QR.UpdateTrainerPanel)
    -- The list can also arrive without any event: look again a few times in the first second.
    if event == "TRAINER_SHOW" and scanned == 0 and C_Timer and C_Timer.After then
      for _, delay in ipairs({ 0.2, 0.5, 1 }) do
        C_Timer.After(delay, function()
          if scanned > 0 or not (ClassTrainerFrame and ClassTrainerFrame:IsShown()) then return end
          local ok2, c = pcall(QR.ScanTrainer)
          scanned = ok2 and tonumber(c) or 0
          if scanned > 0 then pcall(QR.UpdateTrainerPanel) end
        end)
      end
    end
  elseif event == "PLAYER_LOGIN" or event == "ADDON_LOADED" then
    pcall(TryHook)
  elseif panel and panel:IsShown() then
    pcall(QR.UpdateTrainerPanel)
  end
end)
