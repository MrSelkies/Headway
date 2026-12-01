-- Headway: class supplies.
--
-- Spells that use up an item (Ankh for Reincarnation, Soul Shards, Rune of Teleportation...)
-- say so on their own tooltip. For each such spell you know, Headway reads the
-- "Reagents:" line from the game and checks your bags, so it follows whatever Forever
-- changed. Hunters also get an ammo check. Read-only: you buy (or farm) them yourself.

local _, ns = ...
local QR = ns.QR

QR.supplyRules = {
  ammoLow = 400,       -- arrows or bullets left (about two stacks): warn before you run out
  -- spells worth checking, by class (only the ones you know are checked)
  spells = {
    SHAMAN = { "Reincarnation" },
    PALADIN = { "Divine Intervention" },
    DRUID = { "Rebirth", "Gift of the Wild" },
    PRIEST = { "Prayer of Fortitude", "Levitate" },
    MAGE = { "Arcane Brilliance", "Slow Fall", "Teleport: Stormwind", "Teleport: Ironforge", "Teleport: Darnassus",
      "Teleport: Orgrimmar", "Teleport: Undercity", "Teleport: Thunder Bluff" },
    ROGUE = { "Vanish", "Blind" },
    WARLOCK = { "Summon Voidwalker", "Create Healthstone", "Create Soulstone", "Ritual of Summoning" },
  },
  -- items you make yourself rather than buy
  farmed = { ["Soul Shard"] = "Drain Soul as a mob dies" },
}

local function ClassFile() return UnitClass and select(2, UnitClass("player")) end

local scanner
-- What a spell needs doesn't change, so each answer is kept (until you learn something new).
local reagentCache = {}
function QR.ClearReagentCache() reagentCache = {} end
local ReagentsUncached
local function Reagents(spellName)
  local hit = reagentCache[spellName]
  if hit then return hit end
  local out = ReagentsUncached(spellName)
  if out then reagentCache[spellName] = out end
  return out
end
ReagentsUncached = function(spellName)
  -- GetSpellInfo by name only answers for spells in your spellbook
  local ok, name, id, _
  if GetSpellInfo then
    ok, name, _, _, _, _, _, id = pcall(GetSpellInfo, spellName) -- name, rank, icon, cast, min, max, id
  elseif C_Spell and C_Spell.GetSpellInfo then
    local okC, info = pcall(C_Spell.GetSpellInfo, spellName)
    ok, name, id = okC, okC and type(info) == "table" and info.name, okC and type(info) == "table" and info.spellID
  end
  if not ok or not name or not id then return nil end
  if not scanner then
    scanner = CreateFrame("GameTooltip", "QuestRouteScanTip", nil, "GameTooltipTemplate")
    if not scanner then return nil end
  end
  if scanner.SetOwner then scanner:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE") end
  if scanner.ClearLines then scanner:ClearLines() end
  if not (scanner.SetSpellByID and pcall(scanner.SetSpellByID, scanner, id)) then return nil end
  local label = (SPELL_REAGENTS or "Reagents: "):gsub("%%s", ""):gsub("%s+$", "")
  for i = 1, (scanner.NumLines and scanner:NumLines() or 0) do
    local fs = _G["QuestRouteScanTipTextLeft" .. i]
    local text = fs and fs.GetText and fs:GetText()
    if text and text:find(label, 1, true) then
      local list = text:sub(text:find(label, 1, true) + #label):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      local out = {}
      for item in list:gmatch("[^,]+") do
        item = item:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s*%(%d+%)$", "")
        if item ~= "" then out[#out + 1] = item end
      end
      return out
    end
  end
  return {}
end

local function Count(itemName)
  if not GetItemCount then return nil end
  local ok, n = pcall(GetItemCount, itemName)
  return ok and n or nil
end

-- { { item = "Ankh", spell = "Reincarnation", have = 0, farmed = "..." }, ... }: reagents you're out of,
-- and ammo when it's running low.
function QR.SuppliesNeeded()
  local out, seen = {}, {}
  local classFile = ClassFile()
  for _, spell in ipairs(QR.supplyRules.spells[classFile or ""] or {}) do
    local ok, items = pcall(Reagents, spell)
    for _, item in ipairs(ok and items or {}) do
      if not seen[item] then
        seen[item] = true
        local have = Count(item)
        if have == 0 then
          out[#out + 1] = { item = item, spell = spell, have = 0, farmed = QR.supplyRules.farmed[item] }
        end
      end
    end
  end
  if classFile == "HUNTER" and GetInventoryItemCount and GetInventoryItemID then
    local okR, ranged = pcall(GetInventoryItemID, "player", 18)
    if okR and ranged then
      local okA, ammo = pcall(GetInventoryItemCount, "player", 0)
      ammo = okA and ammo or 0
      if ammo < QR.supplyRules.ammoLow then
        out[#out + 1] = { item = "ammo", spell = "Auto Shot", have = ammo }
      end
    end
  end
  return out
end

-- For the check-in: "out of Ankh (for Reincarnation); low on ammo (150 left)" or nil
function QR.SuppliesText(list)
  list = list or QR.SuppliesNeeded()
  if #list == 0 then return nil end
  local out, phrases = {}, {}
  for _, s in ipairs(list) do
    if s.item == "ammo" then
      phrases[#phrases + 1] = s.have > 0 and ("low on ammo (" .. s.have .. " left)") or "out of ammo"
    elseif s.farmed then out[#out + 1] = s.item .. " (" .. s.farmed .. ")"
    else out[#out + 1] = s.item .. " (for " .. s.spell .. ")" end
  end
  if #out > 0 then table.insert(phrases, 1, "out of " .. table.concat(out, ", ")) end
  return table.concat(phrases, "; ")
end

-- For the town toast: "Ankh, ammo"
function QR.SuppliesBuyText(list)
  local names = {}
  for _, s in ipairs(list or {}) do names[#names + 1] = s.item end
  return table.concat(names, ", ")
end
