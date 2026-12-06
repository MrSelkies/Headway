-- Headway: gear. Finds empty, white/grey and outdated slots and shows them as facts.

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
  deathWindow = 3600,   -- seconds: deaths in the export count back this far
  whiteOkBelow = 12,    -- white/grey items are normal below this level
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

-- Gear facts, no verdict (Sam, 5 Dec: facts, not a priority; no auction house stops). Deaths in
-- the last hour are kept for the export.
function QR.GearVerdict(st, route)
  local deaths = QR.RecentDeaths and QR.RecentDeaths(QR.gearRules.deathWindow) or 0
  return { deaths = deaths }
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
