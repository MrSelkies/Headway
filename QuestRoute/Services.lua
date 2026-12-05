-- Headway: services and rewards.
-- Trainer, repair and vendor stops worked into the route, and quest rewards that would fill
-- an empty or weak gear slot. Read-only: it only looks things up.

local _, ns = ...
local QR = ns.QR

QR.serviceRules = {
  repairBelow = 0.3,    -- repair when your most-worn item is below this share of durability
  bagsFreeBelow = 3,    -- sell when you have fewer free bag slots than this
  bagsWarnAt = 5,       -- free bag slots: at or below this, the Bags line says to sell junk
  trainEvery = 2,       -- new spell ranks arrive every 2 levels in Classic-style games
}

------------------------------------------------------------------------------------------
-- Townsfolk (from Questie): nearest friendly NPC of a kind
------------------------------------------------------------------------------------------

local function QuestieModule(name)
  local loader = rawget(_G, "QuestieLoader")
  if not (loader and loader.ImportModule) then return nil end
  local ok, mod = pcall(loader.ImportModule, loader, name)
  return ok and mod or nil
end

local function TownsfolkIds(kind)
  local qdb = rawget(_G, "Questie") and Questie.db and Questie.db.char
  if qdb and qdb.townsfolk and qdb.townsfolk[kind] then return qdb.townsfolk[kind] end
  local mod = QuestieModule("Townsfolk")
  if mod and mod.townsfolk and mod.townsfolk[kind] then return mod.townsfolk[kind] end
  return nil
end

local positions = {} -- [kind .. faction] = list of { name, cont, x, y, uiMap, zx, zy }
local function TownsfolkPositions(kind, faction)
  local key = kind .. ":" .. (faction or "?")
  if positions[key] then return positions[key] end
  local ids = TownsfolkIds(kind)
  if type(ids) ~= "table" then return nil end
  local mine = faction == "Alliance" and "A" or "H"
  local list = {}
  for _, id in pairs(ids) do
    local friendly = QR.dbGet("Npc", id, "friendlyToFaction")
    if friendly == nil or friendly == "AH" or friendly == mine then
      local raw = {}
      QR.AddSpawnPoints(raw, QR.dbGet("Npc", id, "spawns"), QR.dbGet("Npc", id, "name"))
      if raw[1] then
        local r = raw[1]
        local ui = QR.UiMapForArea(r.area)
        local cont, wx, wy = QR.ToWorld(ui, r.zx / 100, r.zy / 100)
        if wx then
          list[#list + 1] = { name = r.label, cont = cont, x = wx, y = wy, uiMap = ui, zx = r.zx, zy = r.zy }
        end
      end
    end
  end
  if #list > 0 then positions[key] = list end -- don't cache an empty list: Questie may not be ready
  return list
end

function QR.TownsfolkList(kind, st) return TownsfolkPositions(kind, st.faction) or {} end

function QR.NearestTownsfolk(kind, st, from)
  local list = TownsfolkPositions(kind, st.faction)
  if not list then return nil end
  from = from or ((st.player and st.player.x) and st.player or nil)
  local best, bd
  for _, p in ipairs(list) do
    if not from or p.cont == from.cont then
      local d = from and QR.Dist(from, p) or 0
      if d and (not bd or d < bd) then best, bd = p, d end
    end
  end
  if best then best = { name = best.name, cont = best.cont, x = best.x, y = best.y, uiMap = best.uiMap, zx = best.zx, zy = best.zy, distance = bd } end
  return best
end

-- The nearest NPC who'll buy your junk: any vendor Questie knows (repair, food, drink, innkeepers...).
QR.vendorKinds = { "Repair", "Food", "Drink", "Innkeeper", "Reagents", "Ammo", "Bags", "General Goods" }
function QR.NearestVendor(st)
  local best
  for _, kind in ipairs(QR.vendorKinds) do
    local ok, p = pcall(QR.NearestTownsfolk, kind, st)
    if ok and p and p.distance and (not best or p.distance < best.distance) then best = p end
  end
  return best
end

------------------------------------------------------------------------------------------
-- What does the character need?
------------------------------------------------------------------------------------------

function QR.LowestDurability()
  if not GetInventoryItemDurability then return nil end
  local lowest
  for slot = 1, 18 do
    local cur, max = GetInventoryItemDurability(slot)
    if cur and max and max > 0 then
      local share = cur / max
      if not lowest or share < lowest then lowest = share end
    end
  end
  return lowest
end

-- Regular bag slots (not ammo, soul or profession bags): used, total.
function QR.BagSlots()
  local freeFn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
  local numFn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not (freeFn and numFn) then return nil end
  local free, total = 0, 0
  for bag = 0, 4 do
    local ok, n, bagType = pcall(freeFn, bag)
    if ok and n and (bagType == nil or bagType == 0) then
      local ok2, size = pcall(numFn, bag)
      free, total = free + n, total + (ok2 and size or 0)
    end
  end
  if total == 0 then return nil end
  return total - free, total, free
end

function QR.FreeBagSlots()
  local fn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
  if not fn then return nil end
  local free = 0
  for bag = 0, 4 do
    local ok, n, bagType = pcall(fn, bag)
    if ok and n and (bagType == nil or bagType == 0) then free = free + n end
  end
  return free
end

function QR.NeedsTraining(level)
  local db = QR.CharDB and QR.CharDB()
  if not db then return false end
  -- once a trainer's list is recorded, or your spellbook lists spells you haven't learned:
  -- only when something there is worth training
  if QR.TrainingAdvice then
    local now = UnitLevel and UnitLevel("player") or level
    local ok, adv = pcall(QR.TrainingAdvice, level, level > now)
    if ok and adv and adv.known then return #adv.train > 0 end
  end
  local last = db.lastTrained
  if not last then
    -- Never seen you train, and no trainer list yet. A brand-new character: remind at level 2.
    -- Later, at each even level (when most classes get new spells and ranks): one visit records
    -- the trainer's list, and from then on the advice is exact. Staying quiet until then left
    -- Sam's druid at 24 with Rake and Ferocious Bite waiting and no word (4 Dec).
    return (level >= 2 and level <= 3) or level % 2 == 0
  end
  return level >= last + QR.serviceRules.trainEvery
end

function QR.OnTrainerShow()
  -- Profession trainers don't count; class trainers do.
  if IsTradeskillTrainer and IsTradeskillTrainer() then return end
  local db = QR.CharDB()
  db.lastTrained = UnitLevel and UnitLevel("player") or db.lastTrained
end

-- Returns a list of extra stops for the route optimizer.
-- `items`: the quest work on the route (each with a spot), to find a vendor you'll pass anyway.
function QR.ServiceStops(st, items)
  local stops = {}
  if not QR.Opt("serviceStops") then return stops end
  local function add(kind, npcKind, why, value)
    local p = QR.NearestTownsfolk(npcKind, st)
    if p then
      stops[#stops + 1] = {
        kind = kind, cont = p.cont, x = p.x, y = p.y, uiMap = p.uiMap, zx = p.zx, zy = p.zy,
        label = p.name, why = why, items = {}, value = value, n = 1,
      }
    end
  end
  if QR.NeedsTraining(st.level) then
    local db = QR.CharDB and QR.CharDB()
    local unseen = db and not db.trainer and not db.lastTrained
    local why = unseen and "new spells are likely; open the trainer once so Headway can tell you what's worth it"
      or "new spell ranks to learn"
    local brief = unseen and "new spells likely" or "new ranks"
    -- New spells change how you play (Sam's druid at 24: Rake and Ferocious Bite), so that stop
    -- comes early in the route (BuildRoute); new ranks of spells you have fit in wherever.
    local soon = unseen
    if QR.TrainingAdvice then
      local ok, adv = pcall(QR.TrainingAdvice, st.level)
      local text = ok and adv and QR.TrainingText(adv, 2)
      if text then why, brief = "worth training: " .. text, "train " .. text end
      for _, e in ipairs(ok and adv and adv.train or {}) do if e.why == "new" then soon = true end end
    end
    add("trainer", "Class Trainer", why, 2.0)
    local s = stops[#stops]
    if s and s.kind == "trainer" then s.brief, s.soon = brief, soon or nil end
  end
  local dur = QR.LowestDurability()
  local free = QR.FreeBagSlots()
  if dur and dur < QR.serviceRules.repairBelow then
    add("repair", "Repair", string.format("gear at %d%% durability%s", math.floor(dur * 100),
      (free and free < QR.serviceRules.bagsFreeBelow) and " and bags nearly full" or ""), 1.5)
  end
  -- Selling junk isn't a route stop: the Bags line at the top of the window warns when space runs low.
  st.durability, st.freeBags = dur, free
  return stops
end

------------------------------------------------------------------------------------------
-- Quest rewards that fill weak gear slots
------------------------------------------------------------------------------------------

local rewardIndex, building = nil, false

function QR.BuildRewardIndex(onDone)
  if rewardIndex or building then return end
  local L = rawget(_G, "LibQuestieDB")
  if not (L and L.Item and L.Item.GetAllIds) then return end
  local saved = QR.SavedIndex("rewardItems")
  if saved then rewardIndex = saved; if onDone then onDone() end return end
  local ok, ids = pcall(L.Item.GetAllIds)
  if not ok or type(ids) ~= "table" then return end
  building = true
  local idx, i, n = {}, 1, #ids
  -- A few milliseconds a frame (QR.indexBudgetMs), so logging in doesn't stutter.
  local function step()
    local clock = debugprofilestop or function() return 0 end
    local t0 = clock()
    local stop = i - 1
    while stop < n and clock() - t0 < QR.indexBudgetMs do
      stop = stop + 1
      local item = ids[stop]
      local quests = QR.dbGetRaw("Item", item, "questRewards")
      if type(quests) == "table" then
        local class = QR.dbGetRaw("Item", item, "class")
        if class == 2 or class == 4 then -- weapons and armour only
          for _, q in pairs(quests) do
            idx[q] = idx[q] or {}
            idx[q][#idx[q] + 1] = item
          end
        end
      end
    end
    i = stop + 1
    if i <= n then
      C_Timer.After(0, step)
    else
      rewardIndex, building = idx, false
      QR.SaveIndex("rewardItems", idx)
      if onDone then onDone() end
    end
  end
  step()
end

local SLOT_FOR = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
}

-- Armour: highest type you can wear. Weapons: weapon subclasses you can use.
local ARMOR = {
  WARLOCK = 1, MAGE = 1, PRIEST = 1, ROGUE = 2, DRUID = 2, HUNTER = 2, SHAMAN = 2, WARRIOR = 3, PALADIN = 3,
}
local WEAPONS = {
  WARLOCK = { [7] = true, [10] = true, [15] = true, [19] = true },
  MAGE = { [7] = true, [10] = true, [15] = true, [19] = true },
  PRIEST = { [4] = true, [10] = true, [15] = true, [19] = true },
  ROGUE = { [4] = true, [7] = true, [13] = true, [15] = true, [2] = true, [3] = true, [16] = true, [18] = true },
  DRUID = { [4] = true, [5] = true, [6] = true, [10] = true, [13] = true, [15] = true },
  HUNTER = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true },
  SHAMAN = { [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true },
  WARRIOR = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true },
  PALADIN = { [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true },
}

local function CanUse(item, classFile, level)
  local class = QR.dbGet("Item", item, "class")
  local sub = QR.dbGet("Item", item, "subClass")
  local req = QR.dbGet("Item", item, "requiredLevel") or 0
  if req > level + 2 then return false end
  if class == 4 then
    if sub == 0 or sub == 6 then return sub ~= 6 or classFile == "WARRIOR" or classFile == "PALADIN" or classFile == "SHAMAN" end
    local maxArmor = ARMOR[classFile] or 1
    if (classFile == "HUNTER" or classFile == "SHAMAN") and level >= 40 then maxArmor = 3 end
    if (classFile == "WARRIOR" or classFile == "PALADIN") and level >= 40 then maxArmor = 4 end
    return sub and sub <= maxArmor
  elseif class == 2 then
    local allowed = WEAPONS[classFile]
    return allowed == nil or (sub ~= nil and allowed[sub] == true)
  end
  return false
end

-- For one quest: the reward that fills your weakest matching slot, if any.
function QR.RewardUpgrade(qid, st)
  if QR.GSReward then
    local gs = QR.GSReward(qid)
    if gs ~= nil then return gs or nil end -- GearScout decides when it's installed
  end
  if not (rewardIndex and qid and st.gear) then return nil end
  local items = rewardIndex[qid]
  if not items then return nil end
  local classFile = st.classFile or "WARRIOR"
  local weak = {}
  for _, s in ipairs(st.gear.slots or {}) do
    if s.state ~= "ok" then weak[s.slot] = s end
  end
  if st.gear.twoHand then weak[17] = nil end
  local best
  for _, item in ipairs(items) do
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local loc
    if fn then
      local ok, _, _, _, l = pcall(fn, item)
      if ok then loc = l end
    end
    local slots = loc and SLOT_FOR[loc]
    if slots and CanUse(item, classFile, st.level) then
      for _, slot in ipairs(slots) do
        local w = weak[slot]
        if w and (not best or w.weight > best.weight) then
          best = { item = item, name = QR.dbGet("Item", item, "name") or "item", slot = w.label, state = w.state, weight = w.weight }
        end
      end
    end
  end
  return best
end

function QR.RewardIndexReady() return rewardIndex ~= nil end
