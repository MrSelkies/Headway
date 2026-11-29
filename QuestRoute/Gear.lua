-- Quest Route: gear. Finds empty, white/grey and outdated slots, then weighs them against how
-- the questing is going to say whether gear or quests should come first.

local _, ns = ...
local QR = ns.QR
local floor = math.floor

-- weight = how much a weak item in this slot holds you back while leveling
QR.gearSlots = {
  { 16, "Main hand", 3 }, { 17, "Off hand", 1 },
  { 5, "Chest", 1.5 }, { 7, "Legs", 1.5 }, { 1, "Head", 1.5 },
  { 3, "Shoulder", 1 }, { 10, "Hands", 1 }, { 8, "Feet", 1 }, { 6, "Waist", 1 },
  { 9, "Wrist", 1 }, { 15, "Back", 1 },
  { 2, "Neck", 0.5 }, { 11, "Ring 1", 0.5 }, { 12, "Ring 2", 0.5 },
}

QR.gearRules = {
  emptyFactor = 1.0,    -- share of the slot weight lost when the slot is empty
  poorFactor = 0.75,    -- ...when the item is white/grey
  outdatedFactor = 0.5, -- ...when its required level is far below yours
  outdatedGap = 12,     -- levels below you before an item counts as outdated
  high = 5,             -- weighted score that means "gear first"
  medium = 2.5,         -- weighted score that means "upgrade at your next city stop"
  deathWindow = 3600,   -- seconds: deaths this recent count as a sign you're under-geared
  starterLevel = 10,    -- below this, starter gear is normal: never a gear priority
  whiteOkBelow = 12,    -- white/grey items are normal below this level
  ahMaxDistance = 2500, -- yards (about 6 minutes on foot): farther than this, no AH stop is added
}

-- Slots that usually stay empty (or white) until a certain level: don't count them before then.
QR.gearSlotFromLevel = {
  ["Back"] = 10, ["Head"] = 15, ["Shoulder"] = 15,
  ["Neck"] = 20, ["Ring 1"] = 20, ["Ring 2"] = 20,
}

QR.ahCities = {
  ["Orgrimmar"] = true, ["Thunder Bluff"] = true, ["Undercity"] = true,
  ["Stormwind City"] = true, ["Ironforge"] = true, ["Darnassus"] = true,
  ["Booty Bay"] = true, ["Gadgetzan"] = true, ["Everlook"] = true,
}

local function EquipLoc(link)
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if fn and link then
    local ok, _, _, _, loc = pcall(fn, link)
    if ok then return loc end
  end
  return nil
end

local function RequiredLevel(link)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if fn and link then
    local ok, _, _, _, _, req = pcall(fn, link)
    if ok and type(req) == "number" then return req end
  end
  return nil
end

function QR.GearCheck(level)
  level = level or (UnitLevel and UnitLevel("player")) or 1
  local slots, empty, poor, outdated = {}, {}, {}, {}
  local score = 0
  local mhLink = GetInventoryItemLink and GetInventoryItemLink("player", 16)
  local twoHand = EquipLoc(mhLink) == "INVTYPE_2HWEAPON"
  for _, s in ipairs(QR.gearSlots) do
    local slot, label, weight = s[1], s[2], s[3]
    if not (slot == 17 and twoHand) then
      local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
      local entry = { slot = slot, label = label, weight = weight, link = link }
      local notYet = level < (QR.gearSlotFromLevel[label] or 0)
      if notYet then
        entry.state = "ok" -- nothing to expect in this slot yet
        if link then entry.name = link:match("%[(.-)%]") or "?" end
      elseif not link then
        entry.state = "empty"
        empty[#empty + 1] = label
        score = score + weight * QR.gearRules.emptyFactor
      else
        entry.name = link:match("%[(.-)%]") or "?"
        entry.quality = GetInventoryItemQuality and GetInventoryItemQuality("player", slot)
        entry.req = RequiredLevel(link)
        if entry.quality and entry.quality <= 1 and level >= QR.gearRules.whiteOkBelow then
          entry.state = "poor"
          poor[#poor + 1] = label .. " (" .. entry.name .. ")"
          score = score + weight * QR.gearRules.poorFactor
        elseif entry.req and entry.req > 0 and level - entry.req >= QR.gearRules.outdatedGap then
          entry.state = "outdated"
          outdated[#outdated + 1] = label .. " (" .. entry.name .. ", level " .. entry.req .. ")"
          score = score + weight * QR.gearRules.outdatedFactor
        else
          entry.state = "ok"
        end
      end
      slots[#slots + 1] = entry
    end
  end
  return {
    slots = slots, empty = empty, poor = poor, outdated = outdated,
    weak = #empty + #poor, score = score, twoHand = twoHand,
  }
end

-- Nearest friendly auctioneer, from Questie's townsfolk list.
function QR.NearestAuctionHouse(st)
  local loader = rawget(_G, "QuestieLoader")
  local ids
  local qdb = rawget(_G, "Questie") and Questie.db and Questie.db.char
  if qdb and qdb.townsfolk and qdb.townsfolk["Auctioneer"] then ids = qdb.townsfolk["Auctioneer"] end
  if not ids and loader then
    local ok, mod = pcall(loader.ImportModule, loader, "Townsfolk")
    if ok and mod and mod.townsfolk then ids = mod.townsfolk["Auctioneer"] end
  end
  if type(ids) ~= "table" then return nil end
  local myFaction = st.faction == "Alliance" and "A" or "H"
  local raw = {}
  for _, id in pairs(ids) do
    local friendly = QR.dbGet("Npc", id, "friendlyToFaction")
    if friendly == nil or friendly == "AH" or friendly == myFaction then
      QR.AddSpawnPoints(raw, QR.dbGet("Npc", id, "spawns"), QR.dbGet("Npc", id, "name"))
    end
  end
  local pts = QR.Finalize(raw)
  local best, bd
  local from = (st.player and st.player.x) and st.player or nil
  for _, p in ipairs(pts) do
    if p.x then
      local d = from and QR.Dist(from, p) or 0
      if from and p.cont ~= from.cont then d = nil end
      if d and (not bd or d < bd) then best, bd = p, d end
    end
  end
  if best then best.distance = bd end
  return best
end

-- The verdict: should fixing gear come before more questing?
function QR.GearVerdict(st, route)
  local g = st.gear
  local rules = QR.gearRules
  local deaths = QR.RecentDeaths and QR.RecentDeaths(rules.deathWindow) or 0
  local atAH = QR.ahCities[st.zone] or QR.ahCities[st.subzone] or false
  local hard = 0
  for _, s in ipairs(route.stops or {}) do
    for _, it in ipairs(s.items or {}) do
      if it.q and it.q.color == "orange" then hard = hard + 1 end
    end
  end
  local heldBack = 0
  for _, q in ipairs((route.buckets or {}).later or {}) do
    if q.color == "orange" then heldBack = heldBack + 1 end
  end

  local level, reasons = "low", {}
  local starter = (st.level or 1) < rules.starterLevel
  if starter then
    level = "low"
  elseif g.score >= rules.high or (g.score >= rules.medium and deaths >= 2) then
    level = "high"
  elseif g.score >= rules.medium or deaths >= 2 then
    level = "medium"
  end

  local weakTotal = #g.empty + #g.poor + #g.outdated
  if weakTotal > 0 then
    reasons[#reasons + 1] = string.format("%d weak slot%s (weighted score %.1f; %.1f+ means gear first)",
      weakTotal, weakTotal == 1 and "" or "s", g.score, rules.high)
  end
  for _, s in ipairs(g.slots) do
    if s.slot == 16 and s.state ~= "ok" then
      reasons[#reasons + 1] = "your weapon is " .. (s.state == "empty" and "missing" or s.state) ..
        ", and that matters more than any other slot"
    end
  end
  if deaths > 0 then
    reasons[#reasons + 1] = deaths .. " death" .. (deaths == 1 and "" or "s") .. " in the last hour"
  end
  if heldBack > 0 then
    reasons[#reasons + 1] = heldBack .. " hard quest" .. (heldBack == 1 and " is" or "s are") .. " waiting on better gear"
  elseif hard > 0 then
    reasons[#reasons + 1] = hard .. " hard (orange) quest" .. (hard == 1 and "" or "s") .. " on the route"
  end

  -- Is an auction house close enough to be worth the trip? (Or does your hearth go to one?)
  local ah, ahFar
  if level == "high" and not atAH then
    ah = QR.NearestAuctionHouse(st)
    local hs = QR.HearthStatus and QR.HearthStatus() or {}
    local hearthToAH = st.bind and QR.ahCities[st.bind] and hs.ready
    if not ah or ((ah.distance or 1e9) > rules.ahMaxDistance and not hearthToAH) then
      ahFar, ah = true, nil
    end
  end

  local advice
  if starter then
    advice = "Starter gear is normal at this level. Quest rewards and vendors will cover it."
  elseif level == "high" and ahFar then
    advice = "Gear is your priority, but no auction house is close. Upgrade next time you're in a city; until then, pick quests with gear rewards."
  elseif level == "high" then
    advice = "Gear first: an auction house trip now will speed up everything after it."
  elseif level == "medium" then
    advice = "Keep questing, but buy upgrades at your next city stop."
  else
    advice = "Keep questing; quest rewards will cover your gear."
  end
  if atAH and weakTotal > 0 and not starter then
    if level == "high" then
      advice = "Gear first, and you're next to an auction house: upgrade before you leave."
    else
      advice = "You're at an auction house now, so upgrading costs no travel. Worth doing before you leave."
    end
  end

  if starter then reasons = {} end
  local verdict = { level = level, advice = advice, reasons = reasons, atAH = atAH, deaths = deaths }
  if level == "high" then verdict.ah = ah end
  return verdict
end

function QR.FormatMoney(copper)
  copper = copper or 0
  local g = floor(copper / 10000)
  local s = floor((copper % 10000) / 100)
  local c = copper % 100
  if g > 0 then return string.format("%dg %ds", g, s) end
  if s > 0 then return string.format("%ds %dc", s, c) end
  return string.format("%dc", c)
end
