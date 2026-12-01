-- Mocks for v2.0: available quests, XP data, townsfolk, durability, bags, rewards, party, pace.
local Q2 = {
  [102] = { name = "Orgrimmar Errand", requiredLevel = 14, questLevel = 17, startedBy = { { 302 } } },
  [103] = { name = "Old Gray Chore", requiredLevel = 5, questLevel = 8, startedBy = { { 302 } } },
  [104] = { name = "Way Too Hard", requiredLevel = 18, questLevel = 26, startedBy = { { 302 } } },
  [105] = { name = "Ratchet Delivery", requiredLevel = 15, questLevel = 18, startedBy = { { 305 } } },
  [106] = { name = "Deviate Business", requiredLevel = 15, questLevel = 18, zoneOrSort = 718, startedBy = { { 305 } } },
  [107] = { name = "Far Away Task", requiredLevel = 15, questLevel = 18, startedBy = { { 307 } } },
}
local N2 = {
  [302] = { name = "Grunt Errandgiver", spawns = { [1637] = { { 60, 40 } } } },
  [305] = { name = "Ratchet Dockhand", spawns = { [17] = { { 62.5, 38 } } } },
  [307] = { name = "Distant Farmer", spawns = { [406] = { { 20, 20 } } } },
  [400] = { name = "Repair Guy", spawns = { [1637] = { { 48, 70 } } }, friendlyToFaction = "H" },
  [401] = { name = "Zevrost", spawns = { [1637] = { { 48, 46 } } }, friendlyToFaction = "H" },
}
local qg, ng, ig = LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get, LibQuestieDB.Item.Get
LibQuestieDB.Quest.Get = function(id, key) if Q2[id] then return Q2[id][key] end; return qg(id, key) end
LibQuestieDB.Npc.Get = function(id, key) if N2[id] then return N2[id][key] end; return ng(id, key) end

-- Reward items: a cloth hood from Hezrul (fills the empty Head slot); a plate helm a Warlock can't wear
local ITEMS2 = {
  [600] = { name = "Apprentice's Hood", class = 4, subClass = 1, requiredLevel = 15, questRewards = { 8 }, loc = "INVTYPE_HEAD" },
  [601] = { name = "Iron Greathelm", class = 4, subClass = 4, requiredLevel = 15, questRewards = { 13 }, loc = "INVTYPE_HEAD" },
  [602] = { name = "Sturdy Leather Belt", class = 4, subClass = 2, requiredLevel = 15, questRewards = { 7 }, loc = "INVTYPE_WAIST" },
}
LibQuestieDB.Item.Get = function(id, key) if ITEMS2[id] then return ITEMS2[id][key] end; return ig(id, key) end
LibQuestieDB.Item.GetAllIds = function() return { 10, 12, 13, 600, 601, 602 } end
local gii = GetItemInfoInstant
GetItemInfoInstant = function(x)
  if type(x) == "number" then local it = ITEMS2[x]; if it then return x, "Armor", "", it.loc end; return nil end
  return gii(x)
end

-- XP data
XPDATA = { [6] = { 18, 1450 }, [8] = { 19, 1550 }, [13] = { 20, 1700 }, [7] = { 18, 1350 }, [9] = { 19, 900 },
  [5] = { 18, 1300 }, [102] = { 17, 1100 }, [105] = { 18, 1250 } }
LibQuestieDB.Support = { Get = function(name) if name == "QuestXP" then return { db = XPDATA } end end }

-- Questie available quests + townsfolk
local avail = { [102] = true, [103] = true, [104] = true, [105] = true, [106] = true, [107] = true }
local oldImport2 = QuestieLoader.ImportModule
QuestieLoader.ImportModule = function(self, name)
  if name == "AvailableQuests" then return { __availableQuests = avail } end
  if name == "Townsfolk" then return { townsfolk = { Repair = { 400 }, Auctioneer = { 900 } } } end
  return oldImport2(self, name)
end
Questie.db.char.townsfolk["Class Trainer"] = { 401 }

-- Durability and bags
DURABILITY = { [5] = { 20, 100 }, [7] = { 80, 100 } }
function GetInventoryItemDurability(slot) local d = DURABILITY[slot]; if d then return d[1], d[2] end end
FREE_SLOTS = 10
C_Container = { GetContainerNumFreeSlots = function(bag) return bag == 0 and FREE_SLOTS or 0, 0 end,
  GetItemCooldown = function(id) return HEARTH_CD[1], HEARTH_CD[2] end }
function IsTradeskillTrainer() return false end

-- Party
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
  SendAddonMessage = function(prefix, msg, ch) SENT = SENT or {}; SENT[#SENT + 1] = ch .. ":" .. msg end }
function IsInRaid() return false end
function UnitName(u) if u == "party1" then return "Julie" end; return "Burnin" end
function GetRealmName() return "Realm" end
function IsResting() return true end
function UnitClass() return "Warlock", "WARLOCK" end
function GetMaxPlayerLevel() return 60 end
Minimap = CreateFrame("Minimap")
Minimap.GetWidth = function() return 140 end
Minimap.GetCenter = function() return 500, 500 end
Minimap.GetEffectiveScale = function() return 1 end
function GetCursorPosition() return 600, 500 end
