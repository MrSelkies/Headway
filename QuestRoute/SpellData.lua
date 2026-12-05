-- Headway: class spells by level on WoW Forever (guide data).
--
-- Every new spell and rank your class learns, with the level and the trainer's price. Headway uses
-- it to say what's waiting at your trainer before it has ever seen your trainer's list: Sam's
-- feral druid reached 24 with Rake and Ferocious Bite waiting and no word, because no trainer list
-- was recorded (4 Dec 2026). A recorded trainer list still wins where there is one.
--
-- WoW Forever moved spells from Classic (Shred at 20, not 22; Ferocious Bite at 24, not 32), so
-- these come from Forever guides, never from Classic tables. Sources and review dates are in
-- docs/DATA-REVIEW.md.
--
-- Each entry: { level, name, rank, cost in copper, how }. `how` is nil for the class trainer,
-- "quest" for a class quest reward, "talent" for a talent (rank 1 comes with the talent; later
-- ranks are trained only if you have it) and "tome" for a tome. A cost of 0 means the guides
-- don't give one.

local _, ns = ...
local QR = ns.QR

local S, G = 100, 10000

QR.classSpellsAsOf = "2026-12-05"

QR.classSpells = {
  -- Method (all class spells, druid) and ConquestCapped (druid abilities), checked 5 Dec 2026.
  -- Shred at 20: Method lists it at the trainer (24s), ConquestCapped with the Cat Form quest
  -- (with Claw, Prowl and Rip). Taken as the quest, so Headway never sends you to the trainer
  -- for it.
  DRUID = {
    { 1, "Healing Touch", 1, 0 }, { 1, "Mark of the Wild", 1, 0 }, { 1, "Wrath", 1, 10 },
    { 4, "Moonfire", 1, 1 * S }, { 4, "Rejuvenation", 1, 1 * S },
    { 6, "Thorns", 1, 1 * S }, { 6, "Wrath", 2, 1 * S },
    { 8, "Entangling Roots", 1, 2 * S }, { 8, "Healing Touch", 2, 2 * S },
    { 10, "Bear Form", 1, 0, "quest" }, { 10, "Growl", 1, 0, "quest" }, { 10, "Maul", 1, 0, "quest" },
    { 10, "Demoralizing Roar", 1, 3 * S }, { 10, "Mark of the Wild", 2, 3 * S }, { 10, "Moonfire", 2, 3 * S },
    { 10, "Nature's Grasp", 1, 3 * S }, { 10, "Rejuvenation", 2, 3 * S }, { 10, "Teleport: Moonglade", 1, 0 },
    { 12, "Enrage", 1, 8 * S }, { 12, "Regrowth", 1, 8 * S }, { 12, "Revive", 1, 8 * S },
    { 14, "Bash", 1, 9 * S }, { 14, "Cure Poison", 1, 0, "quest" }, { 14, "Healing Touch", 3, 9 * S },
    { 14, "Thorns", 2, 9 * S }, { 14, "Wrath", 3, 9 * S },
    { 16, "Aquatic Form", 1, 0, "quest" }, { 16, "Moonfire", 3, 14 * S }, { 16, "Rejuvenation", 3, 14 * S },
    { 16, "Swipe", 1, 14 * S },
    { 18, "Entangling Roots", 2, 15 * S }, { 18, "Faerie Fire", 1, 15 * S }, { 18, "Maul", 2, 15 * S },
    { 18, "Nature's Grasp", 2, 15 * S }, { 18, "Regrowth", 2, 15 * S }, { 18, "Hibernate", 1, 15 * S },
    { 20, "Cat Form", 1, 0, "quest" }, { 20, "Claw", 1, 0, "quest" }, { 20, "Prowl", 1, 0, "quest" },
    { 20, "Rip", 1, 0, "quest" }, { 20, "Shred", 1, 0, "quest" }, { 20, "Feral Charge", 1, 0, "talent" },
    { 20, "Demoralizing Roar", 2, 24 * S }, { 20, "Healing Touch", 4, 24 * S }, { 20, "Mark of the Wild", 3, 24 * S },
    { 20, "Omen of Clarity", 1, 24 * S }, { 20, "Rebirth", 1, 24 * S }, { 20, "Starfire", 1, 24 * S },
    { 22, "Rejuvenation", 4, 33 * S }, { 22, "Soothe Animal", 1, 33 * S }, { 22, "Moonfire", 4, 33 * S },
    { 22, "Wrath", 4, 33 * S },
    { 24, "Ferocious Bite", 1, 43 * S }, { 24, "Rake", 1, 43 * S }, { 24, "Regrowth", 3, 43 * S },
    { 24, "Remove Curse", 1, 43 * S }, { 24, "Swipe", 2, 43 * S }, { 24, "Thorns", 3, 43 * S },
    { 24, "Revive", 2, 43 * S },
    { 25, "Insect Swarm", 1, 0, "talent" }, { 25, "Lacerate", 1, 0, "talent" }, { 25, "Swiftmend", 1, 0, "talent" },
    { 26, "Dash", 1, 44 * S }, { 26, "Healing Touch", 5, 44 * S }, { 26, "Maul", 3, 44 * S },
    { 26, "Abolish Poison", 1, 44 * S }, { 26, "Starfire", 2, 44 * S },
    { 28, "Challenging Roar", 1, 45 * S }, { 28, "Claw", 2, 45 * S }, { 28, "Entangling Roots", 3, 45 * S },
    { 28, "Nature's Grasp", 3, 45 * S }, { 28, "Rejuvenation", 5, 45 * S }, { 28, "Rip", 2, 45 * S },
    { 28, "Cower", 1, 45 * S }, { 28, "Moonfire", 5, 45 * S },
    { 30, "Bash", 2, 46 * S }, { 30, "Faerie Fire", 2, 46 * S }, { 30, "Mark of the Wild", 4, 46 * S },
    { 30, "Travel Form", 1, 46 * S }, { 30, "Nature's Swiftness", 1, 0, "talent" }, { 30, "Tranquility", 1, 46 * S },
    { 30, "Insect Swarm", 2, 46 * S, "talent" }, { 30, "Rebirth", 2, 46 * S }, { 30, "Regrowth", 4, 46 * S },
    { 30, "Shred", 2, 46 * S }, { 30, "Wrath", 5, 46 * S },
    { 32, "Demoralizing Roar", 3, 60 * S }, { 32, "Ferocious Bite", 2, 60 * S }, { 32, "Healing Touch", 6, 60 * S },
    { 32, "Poised", 1, 60 * S }, { 32, "Ravage", 1, 60 * S }, { 32, "Track Humanoids", 1, 60 * S },
    { 34, "Maul", 4, 70 * S }, { 34, "Rake", 2, 70 * S }, { 34, "Rejuvenation", 6, 70 * S },
    { 34, "Swipe", 3, 70 * S }, { 34, "Thorns", 4, 70 * S }, { 34, "Lacerate", 2, 70 * S, "talent" },
    { 34, "Moonfire", 6, 70 * S }, { 34, "Starfire", 3, 70 * S },
    { 36, "Frenzied Regeneration", 1, 80 * S }, { 36, "Regrowth", 5, 80 * S }, { 36, "Rip", 3, 80 * S },
    { 36, "Pounce", 1, 80 * S }, { 36, "Revive", 3, 80 * S },
    { 38, "Claw", 3, 90 * S }, { 38, "Entangling Roots", 4, 90 * S }, { 38, "Healing Touch", 7, 90 * S },
    { 38, "Nature's Grasp", 4, 90 * S }, { 38, "Hibernate", 2, 90 * S }, { 38, "Shred", 3, 90 * S },
    { 38, "Soothe Animal", 2, 90 * S }, { 38, "Wrath", 6, 90 * S },
    { 40, "Dire Bear Form", 1, 1 * G }, { 40, "Feline Grace", 1, 1 * G }, { 40, "Ferocious Bite", 3, 1 * G },
    { 40, "Innervate", 1, 1 * G }, { 40, "Mark of the Wild", 5, 1 * G }, { 40, "Prowl", 2, 1 * G },
    { 40, "Rejuvenation", 7, 1 * G }, { 40, "Shifting Power", 1, 0, "talent" }, { 40, "Hurricane", 1, 1 * G },
    { 40, "Moonkin Form", 1, 0, "talent" }, { 40, "Primal Bite", 1, 0, "talent" }, { 40, "Wild Growth", 1, 0, "talent" },
    { 40, "Cower", 2, 1 * G }, { 40, "Insect Swarm", 3, 1 * G, "talent" }, { 40, "Moonfire", 7, 1 * G },
    { 40, "Rebirth", 3, 1 * G }, { 40, "Tranquility", 2, 1 * G },
    { 42, "Demoralizing Roar", 4, 1 * G + 10 * S }, { 42, "Faerie Fire", 3, 1 * G + 10 * S }, { 42, "Maul", 5, 1 * G + 10 * S },
    { 42, "Ravage", 2, 1 * G + 10 * S }, { 42, "Regrowth", 6, 1 * G + 10 * S }, { 42, "Lacerate", 3, 1 * G + 10 * S, "talent" },
    { 42, "Starfire", 4, 1 * G + 10 * S },
    { 44, "Barkskin", 1, 1 * G + 40 * S }, { 44, "Healing Touch", 8, 1 * G + 40 * S }, { 44, "Rake", 3, 1 * G + 40 * S },
    { 44, "Rip", 4, 1 * G + 40 * S }, { 44, "Swipe", 4, 1 * G + 40 * S }, { 44, "Thorns", 5, 1 * G + 40 * S },
    { 46, "Bash", 3, 1 * G + 60 * S }, { 46, "Dash", 2, 1 * G + 60 * S }, { 46, "Rejuvenation", 8, 1 * G + 60 * S },
    { 46, "Moonfire", 8, 1 * G + 60 * S }, { 46, "Pounce", 2, 1 * G + 60 * S }, { 46, "Shred", 4, 1 * G + 60 * S },
    { 46, "Wrath", 7, 1 * G + 60 * S },
    { 48, "Claw", 4, 1 * G + 70 * S }, { 48, "Ferocious Bite", 4, 1 * G + 70 * S }, { 48, "Nature's Grasp", 5, 1 * G + 70 * S },
    { 48, "Entangling Roots", 5, 1 * G + 70 * S }, { 48, "Regrowth", 7, 1 * G + 70 * S }, { 48, "Revive", 4, 1 * G + 70 * S },
    { 50, "Gift of the Wild", 1, 0, "tome" }, { 50, "Mark of the Wild", 6, 1 * G + 80 * S }, { 50, "Maul", 6, 1 * G + 80 * S },
    { 50, "Ravage", 3, 1 * G + 80 * S }, { 50, "Healing Touch", 9, 1 * G + 80 * S }, { 50, "Hurricane", 2, 1 * G + 80 * S },
    { 50, "Insect Swarm", 4, 1 * G + 80 * S, "talent" }, { 50, "Lacerate", 4, 1 * G + 80 * S, "talent" },
    { 50, "Primal Bite", 2, 1 * G + 80 * S, "talent" }, { 50, "Rebirth", 4, 1 * G + 80 * S }, { 50, "Starfire", 5, 1 * G + 80 * S },
    { 50, "Tranquility", 3, 1 * G + 80 * S }, { 50, "Wild Growth", 2, 1 * G + 80 * S, "talent" },
    { 52, "Demoralizing Roar", 5, 2 * G + 30 * S }, { 52, "Rip", 5, 2 * G + 30 * S }, { 52, "Cower", 3, 2 * G + 30 * S },
    { 52, "Moonfire", 9, 2 * G + 30 * S }, { 52, "Rejuvenation", 9, 2 * G + 30 * S },
    { 54, "Faerie Fire", 4, 2 * G + 40 * S }, { 54, "Rake", 4, 2 * G + 40 * S }, { 54, "Thorns", 6, 2 * G + 40 * S },
    { 54, "Regrowth", 8, 2 * G + 40 * S }, { 54, "Shred", 5, 2 * G + 40 * S }, { 54, "Soothe Animal", 3, 2 * G + 40 * S },
    { 54, "Swipe", 5, 2 * G + 40 * S }, { 54, "Wrath", 8, 2 * G + 40 * S },
    { 56, "Ferocious Bite", 5, 2 * G + 50 * S }, { 56, "Healing Touch", 10, 2 * G + 50 * S }, { 56, "Pounce", 3, 2 * G + 50 * S },
    { 58, "Claw", 5, 2 * G + 60 * S }, { 58, "Maul", 7, 2 * G + 60 * S }, { 58, "Ravage", 4, 2 * G + 60 * S },
    { 58, "Entangling Roots", 6, 2 * G + 60 * S }, { 58, "Hibernate", 3, 2 * G + 60 * S }, { 58, "Lacerate", 5, 2 * G + 60 * S, "talent" },
    { 58, "Moonfire", 10, 2 * G + 60 * S }, { 58, "Nature's Grasp", 6, 2 * G + 60 * S }, { 58, "Rejuvenation", 10, 2 * G + 60 * S },
    { 58, "Starfire", 6, 2 * G + 60 * S },
    { 60, "Ferocious Bite", 6, 0, "tome" }, { 60, "Gift of the Wild", 2, 0, "tome" }, { 60, "Healing Touch", 11, 0, "tome" },
    { 60, "Mark of the Wild", 7, 2 * G + 80 * S }, { 60, "Regrowth", 9, 2 * G + 80 * S }, { 60, "Rejuvenation", 11, 0, "tome" },
    { 60, "Rip", 6, 2 * G + 80 * S }, { 60, "Hurricane", 3, 2 * G + 80 * S }, { 60, "Insect Swarm", 5, 2 * G + 80 * S, "talent" },
    { 60, "Primal Bite", 3, 2 * G + 80 * S, "talent" }, { 60, "Prowl", 3, 2 * G + 80 * S }, { 60, "Rebirth", 5, 2 * G + 80 * S },
    { 60, "Revive", 5, 2 * G + 80 * S }, { 60, "Starfire", 7, 0, "tome" }, { 60, "Tranquility", 4, 2 * G + 80 * S },
    { 60, "Wild Growth", 3, 2 * G + 80 * S, "talent" },
  },
}

-- The spells each leveling build (TalentBuilds.lua) plays around. A new spell or rank of one of
-- these makes the training line stand out; anything else stays quiet.
QR.keySpells = {
  DRUID = {
    feral = { "Claw", "Rake", "Rip", "Shred", "Ferocious Bite", "Faerie Fire", "Omen of Clarity", "Maul", "Swipe" },
    balance = { "Wrath", "Moonfire", "Starfire", "Insect Swarm", "Hurricane", "Faerie Fire", "Omen of Clarity" },
  },
}

-- This class's spells as trainer-list entries ({ name, rank, req, cost, how }), or nil without data.
function QR.ClassSpellList(class)
  class = class or (UnitClass and select(2, UnitClass("player")))
  local data = class and QR.classSpells[class]
  if not data then return nil end
  local list = {}
  for i, e in ipairs(data) do
    list[i] = { req = e[1], name = e[2], rank = e[3], cost = e[4], how = e[5], guide = true }
  end
  return list
end

-- A set of the key spell names for your build, or an empty set.
function QR.KeySpellSet(class, buildKey)
  class = class or (UnitClass and select(2, UnitClass("player")))
  if not buildKey and QR.ActiveBuild then
    local ok, b = pcall(QR.ActiveBuild)
    buildKey = ok and b and b.key or nil
  end
  local set = {}
  local byBuild = class and QR.keySpells[class]
  for _, n in ipairs(byBuild and buildKey and byBuild[buildKey] or {}) do set[n] = true end
  return set
end
