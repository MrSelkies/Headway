-- Headway: class quests.
--
-- Questie marks which quests only your class can take. Some of them are core to the class
-- (Bear and Cat Form, your demons, stances, totems, poisons, a big weapon): the route puts
-- those first. Others are nice but minor (Aquatic Form, late extras): the route mentions
-- them and leaves them off unless you add them. Everything else is treated like any quest.
--
-- Which is which comes from Method's list of WoW Forever class quests and their rewards
-- (26 Nov 2026; checked 4 Dec 2026, see docs/DATA-REVIEW.md); the notes are our own words. A quest whose name isn't listed takes the tag of the
-- listed quest its chain leads to.

local _, ns = ...
local QR = ns.QR

QR.classQuestRules = {
  coreBonus = 3,      -- added to a core class quest's value, about three typical quests
  coreAnyDistance = true, -- core quests to pick up count as "near" anywhere on your continent
}

-- [quest name] = { "core" or "optional", what it gives }
QR.classQuestTiersAsOf = "2026-12-04"
QR.classQuestTiers = {
  DRUID = {
    ["Heeding the Call"] = { "core", "Bear Form" },
    ["The Great Ursera Spirit"] = { "core", "Bear Form" },
    ["Lessons Anew"] = { "core", "Cure Poison" },
    ["The Great Cat Spirit"] = { "core", "Cat Form and Prowl" },
    ["The Great Windborne Cat Spirit"] = { "core", "Cat Form and Prowl" },
    ["Aquatic Form"] = { "optional", "Aquatic Form: faster swimming" },
    ["Wisdom of the Guardians"] = { "optional", "an extra item" },
  },
  HUNTER = {
    ["Taming the Beast"] = { "core", "Tame Beast and your first pet" },
  },
  WARLOCK = {
    ["The Stolen Tome"] = { "core", "your Imp" },
    ["Beginnings"] = { "core", "your Imp" },
    ["Vile Familiars"] = { "core", "your Imp" },
    ["Piercing the Veil"] = { "core", "your Imp" },
    ["Gakin's Summons"] = { "core", "your Voidwalker" },
    ["Halgar's Summons"] = { "core", "your Voidwalker" },
    ["Gan'rul's Summons"] = { "core", "your Voidwalker" },
    ["Devourer of Souls"] = { "core", "your Succubus or Incubus" },
    ["Seeking Strahad"] = { "core", "your Felhunter" },
    ["The Binding"] = { "core", "your Felhunter" },
    ["Summon Felsteed"] = { "core", "your mount, the Felsteed" },
    ["Mor'zul Bloodbringer"] = { "core", "the Dreadsteed" },
    ["What Niby Commands"] = { "optional", "Inferno" },
    ["The Prison's Bindings"] = { "optional", "Ritual of Doom" },
  },
  WARRIOR = {
    ["A Warrior's Training"] = { "core", "Defensive Stance and Taunt" },
    ["Elanaria"] = { "core", "Defensive Stance and Taunt" },
    ["The Skybreaker Bulwark"] = { "core", "Defensive Stance and Taunt" },
    ["The Islander"] = { "core", "Berserker Stance" },
    ["The Windwatcher"] = { "core", "a Whirlwind weapon" },
  },
  PALADIN = {
    ["The Tome of Divinity"] = { "core", "Redemption" },
    ["A Lesson in Divinity"] = { "core", "Redemption" },
    ["The Test of Righteousness"] = { "core", "Verigan's Fist" },
    ["Diplomatic Incident"] = { "core", "Wolfsbane" },
    ["The Tome of Nobility"] = { "core", "your Warhorse" },
    ["A Paladin's Steed"] = { "core", "your Warhorse" },
  },
  SHAMAN = {
    ["Call of Earth"] = { "core", "Earth totems" },
    ["Call of Fire"] = { "core", "Fire totems" },
    ["Call of Water"] = { "core", "Water totems" },
    ["Call of Air"] = { "core", "Air totems" },
    ["Elemental Aid"] = { "core", "a class weapon" },
  },
  ROGUE = {
    ["Mathias and the Defias"] = { "core", "Poisons" },
    ["The Shattered Salute"] = { "core", "Poisons" },
    ["The Eye of Bhossca"] = { "core", "the Ruby-Adorned Blade" },
    ["Junkboxes Needed"] = { "optional", "a throwing knife" },
  },
  PRIEST = {
    ["Divine Grace"] = { "core", "a racial spell" }, ["Arcane Feedback"] = { "core", "a racial spell" },
    ["Desperate Prayer"] = { "core", "a racial spell" }, ["Chastise"] = { "core", "a racial spell" },
    ["Confounding Flash"] = { "core", "a racial spell" }, ["Contingency Plan"] = { "core", "a racial spell" },
    ["Stars of Elune"] = { "core", "a racial spell" }, ["Elune's Grace"] = { "core", "a racial spell" },
    ["Hex of Weakness"] = { "core", "a racial spell" }, ["Shadowguard"] = { "core", "a racial spell" },
    ["Touch of Weakness"] = { "core", "a racial spell" }, ["Dark Sacrifice"] = { "core", "a racial spell" },
  },
  MAGE = {
    ["Research Access"] = { "optional", "Study: scrolls from Light Feathers" },
    ["Warlord Krellian"] = { "optional", "Polymorph: Pig" },
    ["Scalebeard"] = { "optional", "Polymorph: Pig" },
  },
}

local function band(a, b)
  if bit and bit.band then return bit.band(a, b) end
  local r, p = 0, 1
  while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + p end
    a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
  end
  return r
end
local function bits(n) local c = 0 while n > 0 do c = c + n % 2; n = math.floor(n / 2) end return c end

local cache = {}
function QR.ClearClassQuestCache() cache = {} end

-- Is this a quest for your class only (or a few classes)? nil when Questie can't say.
function QR.IsClassQuest(qid)
  local rc = qid and QR.dbGet and QR.dbGet("Quest", qid, "requiredClasses")
  if type(rc) ~= "number" or rc <= 0 then return false end
  local classID = UnitClass and select(3, UnitClass("player"))
  if classID and band(rc, 2 ^ (classID - 1)) == 0 then return false end
  return bits(rc) <= 3
end

-- tier ("core", "optional" or "class"), what it gives, for a class quest; nil otherwise.
function QR.ClassQuestTier(qid, title)
  if not qid then return nil end
  local hit = cache[qid]
  if hit ~= nil then
    if hit == false then return nil end
    return hit[1], hit[2]
  end
  local tier, what
  if QR.IsClassQuest(qid) then
    local classFile = UnitClass and select(2, UnitClass("player"))
    local list = QR.classQuestTiers[classFile or ""] or {}
    local name = title or QR.dbGet("Quest", qid, "name")
    local e = name and list[name]
    -- not listed: follow the chain to a quest that is
    local id, steps = qid, 0
    while not e and id and steps < 15 do
      id = QR.dbGet("Quest", id, "nextQuestInChain")
      if type(id) ~= "number" or id == 0 then break end
      local n = QR.dbGet("Quest", id, "name")
      e = n and list[n]
      steps = steps + 1
    end
    tier, what = e and e[1] or "class", e and e[2] or nil
  end
  cache[qid] = tier and { tier, what } or false
  return tier, what
end

-- Optional class quests you chose to keep on the route (per character).
local function OptIns()
  QuestRouteCharDB = QuestRouteCharDB or {}
  QuestRouteCharDB.classOptIn = QuestRouteCharDB.classOptIn or {}
  return QuestRouteCharDB.classOptIn
end
function QR.ClassOptedIn(qid) return qid and OptIns()[qid] == true end
function QR.SetClassOptIn(qid, on)
  OptIns()[qid] = on and true or nil
  if QR.ClearRouteCache then QR.ClearRouteCache() end
  if QR.Refresh then QR.Refresh() end
end

-- Called while building the route: tag class quests, lift core ones, hold optional ones.
-- items: route items; st: state. Fills st.classQuests = { core = {...}, optional = {...} }.
function QR.ApplyClassQuests(items, st)
  local out = { core = {}, optional = {} }
  st.classQuests = out
  for i = #items, 1, -1 do
    local it = items[i]
    local q = it.q
    local id = q and (q.parentQ and q.parentQ.id or q.id)
    local tier, what = QR.ClassQuestTier(id, q and q.parentQ and q.parentQ.title or q and q.title)
    if tier then
      q.classTier, q.classWhat = tier, what
      if tier == "core" then
        it.value = (it.value or 0) + QR.classQuestRules.coreBonus
        if not q.projected then out.core[#out.core + 1] = { q = q, what = what } end
      elseif tier == "optional" and not QR.ClassOptedIn(id) and not q.complete then
        if not q.projected then out.optional[#out.optional + 1] = { q = q, what = what, id = id } end
        table.remove(items, i)
      elseif tier == "optional" and not q.projected then
        out.optional[#out.optional + 1] = { q = q, what = what, id = id, added = true }
      end
    end
  end
  return out
end
