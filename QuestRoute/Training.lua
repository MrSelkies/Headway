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
local bookCache -- the spellbook's spells you haven't learned yet (BookSpells below)
function QR.ClearKnownSpells() knownCache, bookCache = nil, nil end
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

-- The spellbook also lists your class's spells you haven't learned yet, each with the level it's
-- learned at. That's enough to know a new spell is waiting before Headway has ever seen your
-- trainer's list: Sam's druid reached 24 with Rake and Ferocious Bite waiting and no trainer list
-- recorded, and Headway said nothing (4 Dec). New ranks aren't listed this way; the trainer's list
-- still covers those.
local function BookSpellID(i, bank)
  if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
    local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
    if ok and type(info) == "table" then return info.spellID or info.actionID end
  end
  if GetSpellBookItemInfo then
    local ok, _, id = pcall(GetSpellBookItemInfo, i, type(bank) == "string" and bank or (BOOKTYPE_SPELL or "spell"))
    if ok then return id end
  end
end

local function LevelLearned(id)
  if not id then return nil end
  -- (three places it may live; ipairs would stop at the first missing one, so each is tried in turn)
  local fns = { C_Spell and C_Spell.GetSpellLevelLearned or false, C_SpellBook and C_SpellBook.GetSpellLevelLearned or false,
    rawget(_G, "GetSpellLevelLearned") or false }
  for _, f in ipairs(fns) do
    if f then
      local ok, lvl = pcall(f, id)
      if ok and tonumber(lvl) and tonumber(lvl) > 0 then return tonumber(lvl) end
    end
  end
end

local function BookSpells()
  if bookCache then return bookCache end
  local list = {}
  local function add(i, bank, name, sub)
    if name and Future(i, bank) then
      local lvl = LevelLearned(BookSpellID(i, bank))
      if lvl then list[#list + 1] = { name = name, rank = RankNum(sub), req = lvl, cost = 0, book = true } end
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
          if ok then add(i, bank, name, sub) end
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
          if okN then add(i, BOOKTYPE_SPELL or "spell", name, sub) end
        end
      end
    end
  end
  bookCache = list
  return list
end
QR.BookSpells = BookSpells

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
  -- what the spellbook holds, by item type, with the first few that aren't plain spells
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local okN, lines = pcall(C_SpellBook.GetNumSpellBookSkillLines)
    local kinds, shown = {}, 0
    for l = 1, (okN and lines or 0) do
      local okL, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, l)
      if okL and type(info) == "table" and info.itemIndexOffset and info.numSpellBookItems then
        add(string.format("  line %d %s: %d items", l, tostring(info.name), info.numSpellBookItems))
        for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
          local okI, it = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
          local kind = okI and type(it) == "table" and tostring(it.itemType) or "?"
          kinds[kind] = (kinds[kind] or 0) + 1
          if kind ~= "1" and shown < 8 then
            shown = shown + 1
            local id = okI and type(it) == "table" and (it.spellID or it.actionID)
            add(string.format("    %s type %s id %s learned at %s/%s/%s", tostring(okI and type(it) == "table" and it.name),
              kind, tostring(id), call(C_Spell and C_Spell.GetSpellLevelLearned, id),
              call(C_SpellBook.GetSpellLevelLearned, id), call(rawget(_G, "GetSpellLevelLearned"), id)))
          end
        end
      end
    end
    local k = {}
    for kind, n in pairs(kinds) do k[#k + 1] = kind .. "=" .. n end
    table.sort(k)
    add("  item types: " .. table.concat(k, ", ") .. "  (" .. tostring(Enum and Enum.SpellBookItemType and
      ("Spell " .. tostring(Enum.SpellBookItemType.Spell) .. ", Future " .. tostring(Enum.SpellBookItemType.FutureSpell))) .. ")")
  end
  local book = BookSpells()
  add("spellbook, not learned yet: " .. #book)
  for _, e in ipairs(book) do add(string.format("  %s rank %d at level %d", e.name, e.rank, e.req)) end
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
  level = level or (UnitLevel and UnitLevel("player")) or 1
  -- the trainer's list, plus new spells from your spellbook that it doesn't have (or all of
  -- them, before you've opened a trainer with Headway running)
  -- Without a recorded list, the guide data for your class (SpellData.lua) stands in for it.
  local guide = QR.ClassSpellList and QR.ClassSpellList() or nil
  local list, listed = {}, {}
  for _, e in ipairs(t and t.list or guide or {}) do list[#list + 1] = e; listed[e.name .. "#" .. e.rank] = true end
  local book = BookSpells()
  for _, e in ipairs(book) do
    if not listed[e.name .. "#" .. e.rank] and not listed[e.name .. "#1"] and not listed[e.name .. "#0"] then list[#list + 1] = e end
  end
  -- Spells whose first rank comes from a class quest, a talent or a tome: the trainer only teaches
  -- their later ranks, and only once you have the spell.
  local notTrainer = {}
  for _, e in ipairs(guide or {}) do if e.how and e.rank <= 1 then notTrainer[e.name] = e.how end end
  local out = { train = {}, skip = {}, cost = 0, known = t ~= nil or guide ~= nil or #book > 0,
    fromBook = not t and not guide or nil, fromGuide = not t and guide ~= nil or nil }
  if not out.known then return out end
  local known = KnownRanks()
  local keys = QR.KeySpellSet and QR.KeySpellSet() or {}
  local casts = db.casts
  local enough = (casts.total or 0) >= QR.trainingRules.minCasts
  for _, e in ipairs(list) do
    local have = known[e.name] or 0
    local rank = e.rank > 0 and e.rank or 1 -- spells without ranks count as rank 1
    local due = exact and e.req == level or (not exact and e.req <= level)
    local fromTrainer = e.how ~= "quest" and e.how ~= "tome" and not (have == 0 and (notTrainer[e.name] or e.how))
    if due and rank > have and e.req > 0 and fromTrainer then
      local entry = { name = e.name, rank = e.rank, req = e.req, cost = e.cost, key = keys[e.name] or nil }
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
  QR.TrainingBudget(out, GetMoney and GetMoney() or nil, casts)
  return out
end

-- Training on a budget (4.0, #33): when you can't afford everything worth training, what to train
-- now. New spells first (oldest first), then new ranks of the spells you cast most, each one you can
-- still afford with what's left. Sets adv.now, adv.nowCost, adv.later, adv.short (copper you still
-- need for the rest). Without your money, or with enough of it, adv.now is nil.
function QR.TrainingBudget(adv, money, casts)
  adv.now, adv.nowCost, adv.later, adv.short = nil, nil, nil, nil
  if not money or #adv.train == 0 or money >= adv.cost then return adv end
  local by = casts and casts.by or {}
  local order = {}
  for i, e in ipairs(adv.train) do order[i] = e end
  table.sort(order, function(a, b)
    local an, bn = a.why == "new", b.why == "new"
    if an ~= bn then return an end
    if an then
      if a.req ~= b.req then return a.req < b.req end
      return a.name < b.name
    end
    local ac, bc = by[a.name] or 0, by[b.name] or 0
    if ac ~= bc then return ac > bc end
    if a.req ~= b.req then return a.req < b.req end
    return a.name < b.name
  end)
  local now, later, left, spent, rest = {}, {}, money, 0, 0
  for _, e in ipairs(order) do
    if e.cost <= left then
      now[#now + 1] = e
      left, spent = left - e.cost, spent + e.cost
    else
      later[#later + 1] = e
      rest = rest + e.cost
    end
  end
  adv.now, adv.nowCost, adv.later, adv.money = now, spent, later, money
  adv.short = math.max(0, rest - left)
  return adv
end

function QR.FormatMoney(copper)
  copper = math.floor(copper or 0)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  if g > 0 then return g .. "g" .. (s > 0 and (" " .. s .. "s") or "") end
  if s > 0 then return s .. "s" .. (c > 0 and (" " .. c .. "c") or "") end
  return c .. "c"
end

-- "Shadow Bolt 4"; a new spell is just its name ("Rake", not "Rake 1").
local function Label(e) return e.name .. ((e.rank > 1 or (e.rank == 1 and e.why ~= "new")) and (" " .. e.rank) or "") end

-- "Shadow Bolt 4, Corruption 3 and 1 more (1g 20s)" or nil. Short of money: "Train 2 now (2s):
-- Shadow Bolt 4, Corruption 3. The rest when you have 1s 40c more".
function QR.TrainingText(adv, count)
  if not adv or #adv.train == 0 then return nil end
  count = count or 3
  if adv.now then
    if #adv.now == 0 then
      return "Nothing you can afford yet: " .. QR.FormatMoney(adv.short) .. " more for " .. Label(adv.later[1]) ..
        (#adv.later > 1 and (" and " .. (#adv.later - 1) .. " more") or "")
    end
    local names = {}
    for i = 1, math.min(count, #adv.now) do names[i] = Label(adv.now[i]) end
    local more = #adv.now - #names
    return "Train " .. #adv.now .. " now (" .. QR.FormatMoney(adv.nowCost) .. "): " .. table.concat(names, ", ") ..
      (more > 0 and (" and " .. more .. " more") or "") .. ". The rest when you have " .. QR.FormatMoney(adv.short) .. " more"
  end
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
-- The training line at the top of the main window
------------------------------------------------------------------------------------------

-- What's waiting at your trainer, as one line: { text, key, added, tip } or nil.
-- "New at your trainer: Rake, Ferocious Bite (+4 ranks, 3g)". A key spell for your build (new, or a
-- new rank) makes it stand out (key = true); ranks of other spells alone stay quiet. It hides once
-- you've trained (your spellbook has them) or dismissed it, until something new is due.
function QR.TrainingNotice(level)
  local db = DB()
  level = level or (UnitLevel and UnitLevel("player")) or 1
  local ok, adv = pcall(QR.TrainingAdvice, level)
  if not ok or not adv then return nil end
  local n = db.trainNotice
  local added = db.trainerStop ~= nil
  if not adv.known then
    -- No list for your class and none recorded: the old reminder, on the old timing.
    if not (QR.NeedsTraining and QR.NeedsTraining(level)) then return nil end
    if n and n.dismissed and n.dismissed >= level then return nil end
    return { text = "New spell ranks are likely at your trainer", added = added, top = level,
      tip = { "Training", "Open your trainer once with Headway running, and from then on this line says exactly what's worth training." } }
  end
  if #adv.train == 0 then return nil end
  local top, key, newNames, ranks = 0, false, {}, 0
  for _, e in ipairs(adv.train) do
    if e.req > top then top = e.req end
    if e.key then key = true end
    if e.why == "new" then newNames[#newNames + 1] = e else ranks = ranks + 1 end
  end
  -- your build's key spells first, then by level (the sort is stable enough: ties keep list order)
  for i, e in ipairs(newNames) do e.order = i end
  table.sort(newNames, function(a, b)
    if (a.key or false) ~= (b.key or false) then return a.key == true end
    if a.req ~= b.req then return a.req < b.req end
    return a.order < b.order
  end)
  for i, e in ipairs(newNames) do newNames[i] = e.name end
  -- dismissed: hidden until a spell or rank for a later level is due
  if n and n.dismissed and top <= n.dismissed then return nil end
  local cost = adv.cost > 0 and QR.FormatMoney(adv.cost) or nil
  local text
  if #newNames > 0 then
    local shown = {}
    for i = 1, math.min(3, #newNames) do shown[i] = newNames[i] end
    local extra = {}
    if #newNames > 3 then extra[#extra + 1] = "+" .. (#newNames - 3) .. " more" end
    if ranks > 0 then extra[#extra + 1] = "+" .. ranks .. " rank" .. (ranks == 1 and "" or "s") end
    if cost then extra[#extra + 1] = cost end
    text = "New at your trainer: " .. table.concat(shown, ", ") .. (#extra > 0 and (" (" .. table.concat(extra, ", ") .. ")") or "")
  else
    text = "New at your trainer: " .. ranks .. " spell rank" .. (ranks == 1 and "" or "s") .. (cost and (" (" .. cost .. ")") or "")
  end
  local tip = { "Training", QR.TrainingText(adv, 6) }
  local skip = QR.TrainingSkipText(adv)
  if skip then tip[#tip + 1] = "Can skip (you haven't cast these lately): " .. skip end
  if adv.fromGuide then tip[#tip + 1] = "From the class guides; opening your trainer once makes it exact." end
  return { text = text, key = key, added = added, top = top, tip = tip }
end

-- Click on the line: add the trainer to your route, or take it off again.
function QR.ToggleTrainerStop()
  local db = DB()
  if db.trainerStop then db.trainerStop = nil
  else db.trainerStop = UnitLevel and UnitLevel("player") or 1 end
  if QR.Refresh then QR.Refresh() end
end

-- Right-click: hide the line until something new is due. Also takes the trainer stop off.
function QR.DismissTrainingNotice()
  local db = DB()
  local n = QR.TrainingNotice()
  db.trainNotice = { dismissed = n and n.top or (UnitLevel and UnitLevel("player")) or 1 }
  db.trainerStop = nil
  if QR.Refresh then QR.Refresh() end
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
  if adv.now then
    -- short of money: what to train now, and what waits
    lines[#lines + 1] = GOLDC .. "Train now|r" .. GREYC .. "  " .. QR.FormatMoney(adv.nowCost) .. " of your " .. QR.FormatMoney(adv.money) .. "|r"
    for i = 1, math.min(8, #adv.now) do
      local e = adv.now[i]
      lines[#lines + 1] = WHITEC .. Label(e) .. "|r" .. GREYC .. "  " .. (e.why == "new" and "new spell" or e.why) .. "|r"
    end
    if #adv.now == 0 then lines[#lines + 1] = WHITEC .. "Nothing you can afford yet.|r" end
    lines[#lines + 1] = GOLDC .. "When you have " .. QR.FormatMoney(adv.short) .. " more|r"
    for i = 1, math.min(6, #adv.later) do
      local e = adv.later[i]
      lines[#lines + 1] = GREYC .. Label(e) .. "  " .. QR.FormatMoney(e.cost) .. "|r"
    end
    if #adv.later > 6 then lines[#lines + 1] = GREYC .. "and " .. (#adv.later - 6) .. " more|r" end
  elseif #adv.train > 0 then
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
  "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED", "PLAYER_MONEY" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3)
  if event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB" then
    QR.ClearKnownSpells()
    if QR.ClearReagentCache then QR.ClearReagentCache() end
  end
  -- (what you can afford, and what's left to learn, change as you train: keep the panel current)
  if event == "PLAYER_MONEY" or event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB" then
    if panel and panel:IsShown() then pcall(QR.UpdateTrainerPanel) end
    if event == "PLAYER_MONEY" then return end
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
