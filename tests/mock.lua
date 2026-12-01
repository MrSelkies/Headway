-- Mock WoW + Questie environment built from Sam's /jx export (Warlock, level 18, Orgrimmar).
-- World model: each map is a rectangle in "yards" on a continent.
MAPS = {
  [1454] = { cont = 1, ox = 5400, oy = 1000, w = 1100, h = 1000, name = "Orgrimmar", area = 1637 },
  [1411] = { cont = 1, ox = 4800, oy = 2000, w = 2400, h = 3600, name = "Durotar", area = 14 },
  [1413] = { cont = 1, ox = 1600, oy = 1200, w = 4200, h = 7800, name = "The Barrens", area = 17 },
  [1442] = { cont = 1, ox = -1400, oy = 600, w = 3000, h = 3200, name = "Stonetalon Mountains", area = 406 },
  [1456] = { cont = 1, ox = -600, oy = 4400, w = 800, h = 600, name = "Thunder Bluff", area = 1638 },
  [1421] = { cont = 0, ox = 0, oy = 0, w = 3500, h = 4000, name = "Silverpine Forest", area = 130 },
  [1458] = { cont = 0, ox = 3000, oy = -2000, w = 900, h = 800, name = "Undercity", area = 1497 },
}
AREA_TO_UI = {}
for ui, m in pairs(MAPS) do AREA_TO_UI[m.area] = ui end
AREA_TO_UI[718] = 1413 -- Wailing Caverns entrance resolves to the Barrens map

function CreateVector2D(x, y) return { x = x, y = y } end
C_Map = {
  GetBestMapForUnit = function() return PLAYER_MAP end,
  GetPlayerMapPosition = function(map) if PLAYER_POS then return { x = PLAYER_POS[1], y = PLAYER_POS[2] } end end,
  GetWorldPosFromMapPos = function(map, v)
    local m = MAPS[map]; if not m then return nil end
    return m.cont, { x = m.ox + v.x * m.w, y = m.oy + v.y * m.h }
  end,
  GetMapInfo = function(map) local m = MAPS[map]; return m and { name = m.name } end,
}
PLAYER_MAP, PLAYER_POS = 1454, { 0.516, 0.586 }

-- Quest log (classic API shape). {title, level, isHeader, id, complete, group, objectives}
LOG = {
  { "The Barrens", nil, true },
  { "Chen's Empty Keg", 15, false, 1, false, 0, { { "5/5 Savannah Lion Tusk", true }, { "5/5 Plainstrider Kidney", true }, { "0/1 Thunder Lizard Horn", false } } },
  { "Mura Runetotem", 15, false, 2, true, 0, {} },
  { "Stolen Booty", 16, false, 3, false, 0, { { "0/1 Shipment of Boots", false }, { "0/1 Telescopic Lens", false } } },
  { "The Angry Scytheclaws", 17, false, 4, false, 0, { { "Visit Blue Raptor Nest", false } } },
  { "Miner's Fortune", 18, false, 5, true, 0, {} },
  { "Rilli Greasygob", 18, false, 6, true, 0, {} },
  { "Stolen Silver", 18, false, 7, false, 0, { { "0/1 Stolen Silver", false } } },
  { "Hezrul Bloodmark", 19, false, 8, false, 0, { { "0/1 Hezrul's Head", false } } },
  { "Report to Kadrak", 19, false, 9, true, 0, {} },
  { "Consumed by Hatred", 20, false, 10, false, 0, { { "0/60 Bristleback Quilboar Tusk", false } } },
  { "Deepmoss Spider Eggs", 20, false, 11, false, 0, { { "0/15 Deepmoss Egg", false } } },
  { "Her Name Is Olgra", 20, false, 12, false, 0, { { "0/4 Olgra's Adornments", false } } },
  { "Serena Bloodfeather", 20, false, 13, false, 0, { { "0/1 Serena's Head", false } } },
  { "The Guns of Northwatch", 20, false, 14, false, 0, { { "0/1 Captain Fairmount slain", false } } },
  { "WANTED: Bruuz", 20, false, 15, false, 0, { { "0/1 Bruuz's Dorsal Fin", false } } },
  { "Chol'aruk the Ravener", 21, false, 16, false, 0, { { "0/1 Chol'aruk's Head", false } } },
  { "Ziz Fizziks", 21, false, 17, true, 0, {} },
  { "Egg Hunt", 22, false, 18, false, 0, { { "0/12 Silithid Egg", false } } },
  { "Ragefire Chasm", nil, true },
  { "Returning the Lost Satchel", 16, false, 19, true, 0, {} },
  { "The Power to Destroy...", 16, false, 20, true, 0, {} },
  { "Stonetalon Mountains", nil, true },
  { "The Spirits of Stonetalon", 17, false, 21, true, 0, {} },
  { "Wailing Caverns", nil, true },
  { "Hamuul Runetotem", 16, false, 22, true, 0, {} },
  { "Smart Drinks", 18, false, 23, false, 0, { { "0/6 Wailing Essence", false } } },
  { "Trouble at the Docks", 18, false, 24, false, 0, { { "0/1 99-Year-Old Port", false } } },
}
function GetNumQuestLogEntries() return #LOG end
function GetQuestLogTitle(i)
  local e = LOG[i]; if not e then return nil end
  return e[1], e[2], e[6] or 0, e[3], false, e[5] and 1 or nil, 0, e[4]
end
function GetNumQuestLeaderBoards(i) return LOG[i][7] and #LOG[i][7] or 0 end
function GetQuestLogLeaderBoard(j, i) local o = LOG[i][7][j]; return o[1], "item", o[2] end
ELITE = { [15] = true, [16] = true }
function GetQuestTagInfo(id) if ELITE[id] then return 1, "Elite" end return nil, nil end
function ExpandQuestHeader() end

function UnitLevel() return 18 end
function UnitXP() return 13966 end
function UnitXPMax() return 19400 end
function GetXPExhaustion() return 11862 end
function GetBindLocation() return "The Crossroads" end

GEAR = {
  [3] = { "Canvas Shoulderpads", 1 }, [15] = { "Barkeeper's Cloak", 2 }, [5] = { "Aboriginal Vest of the Sorcerer", 2 },
  [9] = { "Pagan Bands of Magic", 2 }, [10] = { "Frayed Gloves", 1 }, [6] = { "Buccaneer's Cord of the Sorcerer", 2 },
  [7] = { "Colorful Kilt", 2 }, [8] = { "Buccaneer's Boots of the Sorcerer", 2 }, [11] = { "Depleted Ritual Band", 2 },
  [16] = { "Staff of Orgrimmar", 3, "INVTYPE_2HWEAPON" }, [18] = { "Greater Magic Wand", 2 },
}
function GetInventoryItemLink(_, slot) local g = GEAR[slot]; return g and ("|cff|Hitem:1|h[" .. g[1] .. "]|h|r") end
function GetInventoryItemQuality(_, slot) local g = GEAR[slot]; return g and g[2] end
function GetItemInfoInstant(link)
  for _, g in pairs(GEAR) do if link:find(g[1], 1, true) then return 1, "", "", g[3] or "INVTYPE_X" end end
end

-- LibQuestieDB mock
local function sp(area, ...) local t = { ... }; local pts = {}; for i = 1, #t, 2 do pts[#pts + 1] = { t[i], t[i + 1] } end; return { [area] = pts } end
local NPC = {
  [100] = { name = "Savannah Lion", spawns = sp(17, 45, 40, 50, 42) },
  [102] = { name = "Thunder Lizard", spawns = sp(17, 58, 52, 60, 55, 62, 50) },
  [103] = { name = "Southsea Pirate", spawns = sp(17, 63, 47, 64, 49) },
  [104] = { name = "Venture Co. Foreman", spawns = sp(17, 56, 9, 57, 10) },
  [105] = { name = "Hezrul Bloodmark", spawns = sp(17, 38, 22) },
  [106] = { name = "Bristleback Quilboar", spawns = sp(17, 44, 82, 47, 85, 50, 86, 42, 88) },
  [107] = { name = "Serena Bloodfeather", spawns = sp(17, 38, 17) },
  [108] = { name = "Captain Fairmount", spawns = sp(17, 60, 54) },
  [109] = { name = "Bruuz", spawns = sp(17, 65, 44) },
  [110] = { name = "Deviate Creature", spawns = sp(718, -1, -1) },
  [200] = { name = "Mura Runetotem", spawns = sp(130, 44, 40) },
  [201] = { name = "Wharfmaster Dizzywig", spawns = sp(17, 62, 37) },
  [202] = { name = "Rilli Greasygob", spawns = sp(1637, 75, 25) },
  [203] = { name = "Kadrak", spawns = sp(17, 48, 5) },
  [204] = { name = "Ziz Fizziks", spawns = sp(406, 59, 62) },
  [205] = { name = "Rahauro", spawns = sp(1638, 70, 31) },
  [206] = { name = "Varimathras", spawns = sp(1497, 56, 92) },
  [207] = { name = "Tsunaman", spawns = sp(406, 47, 61) },
  [208] = { name = "Hamuul Runetotem", spawns = sp(1638, 78, 28) },
}
local OBJ = {
  [300] = { name = "Deepmoss Egg", spawns = sp(406, 52, 72, 54, 70, 53, 74) },
  [301] = { name = "Silithid Mound", spawns = sp(17, 45, 80, 46, 81) },
}
local ITEM = {
  [12] = { name = "Thunder Lizard Horn", npcDrops = { 102 } },
  [13] = { name = "Shipment of Boots", npcDrops = { 103 } },
  [14] = { name = "Telescopic Lens", npcDrops = { 103 } },
  [15] = { name = "Stolen Silver", npcDrops = { 104 } },
  [16] = { name = "Hezrul's Head", npcDrops = { 105 } },
  [17] = { name = "Bristleback Quilboar Tusk", npcDrops = { 106 } },
  [18] = { name = "Deepmoss Egg", objectDrops = { 300 } },
  [19] = { name = "Serena's Head", npcDrops = { 107 } },
  [20] = { name = "Bruuz's Dorsal Fin", npcDrops = { 109 } },
  [21] = { name = "Silithid Egg", objectDrops = { 301 } },
  [22] = { name = "Wailing Essence", npcDrops = { 110 } },
  [10] = { name = "Savannah Lion Tusk", npcDrops = { 100 } },
}
local QUEST = {
  [1] = { objectives = { nil, nil, { { 10 }, { 12 } } } },
  [2] = { finishedBy = { { 200 } } },
  [3] = { objectives = { nil, nil, { { 13 }, { 14 } } } },
  [4] = { triggerEnd = { "Visit Blue Raptor Nest", sp(17, 52, 46) } },
  [5] = { finishedBy = { { 201 } } },
  [6] = { finishedBy = { { 202 } } },
  [7] = { objectives = { nil, nil, { { 15 } } } },
  [8] = { objectives = { nil, nil, { { 16 } } } },
  [9] = { finishedBy = { { 203 } } },
  [10] = { objectives = { nil, nil, { { 17 } } } },
  [11] = { objectives = { nil, nil, { { 18 } } } },
  -- 12 (Olgra) deliberately missing: tests "no location data"
  [13] = { objectives = { nil, nil, { { 19 } } } },
  [14] = { objectives = { { { 108 } } } },
  [15] = { objectives = { nil, nil, { { 20 } } } },
  [16] = { objectives = {} },
  [17] = { finishedBy = { { 204 } } },
  [18] = { objectives = { nil, nil, { { 21 } } } },
  [19] = { finishedBy = { { 205 } } },
  [20] = { finishedBy = { { 206 } } },
  [21] = { finishedBy = { { 207 } } },
  [22] = { finishedBy = { { 208 } } },
  [23] = { objectives = { nil, nil, { { 22 } } }, zoneOrSort = 718 },
  [24] = { objectives = {}, zoneOrSort = 718 },
}
local function entity(tbl) return { Get = function(id, key) local e = tbl[id]; return e and e[key] end } end
LibQuestieDB = { Quest = entity(QUEST), Npc = entity(NPC), Object = entity(OBJ), Item = entity(ITEM) }

local ZoneDB = {
  GetUiMapIdByAreaId = function(self, a) return AREA_TO_UI[a] end,
  IsDungeonZone = function(a) return a == 718 end,
}
QuestieLoader = { ImportModule = function(self, name) if name == "ZoneDB" then return ZoneDB end end }
