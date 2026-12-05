-- Mocks for v1.2: dungeons, available quests, guild roster, quest log / map opening.
DUNGEONS = {
  [718] = { "Wailing Caverns", nil, 17, { { 17, 46, 36.5 } } },
  [2437] = { "Ragefire Chasm", nil, 1637, { { 1637, 52.6, 49 } } },
  [491] = { "Razorfen Kraul", { 1717 }, 17, { { 17, 42.9, 90.2 } } },
  [209] = { "Shadowfang Keep", nil, 130, { { 130, 44.8, 67.8 } } },
  [2717] = { "Molten Core", nil, 51, { { 51, 34.9, 83.9 } } }, -- raid: ignored by the analysis
}
local zdb = QuestieLoader:ImportModule("ZoneDB")
zdb.private = { dungeons = DUNGEONS }
zdb.IsDungeonZone = function(a) return DUNGEONS[a] ~= nil or a == 1717 end
AREA_TO_UI[17] = 1413

-- Extra quests: dungeon quests you haven't picked up
local Q = {
  [30] = { name = "Leaders of the Fang", zoneOrSort = 718, requiredLevel = 18, questLevel = 22, startedBy = { { 210 } } },
  [31] = { name = "Serpentbloom", zoneOrSort = 718, requiredLevel = 14, questLevel = 18, startedBy = { { 211 } } },
  [32] = { name = "Deviate Hides", zoneOrSort = 718, requiredLevel = 13, questLevel = 17, startedBy = { { 211 } } },
  [33] = { name = "The Glowing Shard", zoneOrSort = 718, requiredLevel = 21, questLevel = 26, startedBy = { nil, nil, { 500 } } },
  [40] = { name = "Blueleaf Tubers", zoneOrSort = 1717, requiredLevel = 20, questLevel = 26, startedBy = { { 212 } } },
  [50] = { name = "Arugal Must Die", zoneOrSort = 209, requiredLevel = 18, questLevel = 27, startedBy = { { 213 } } },
  [60] = { name = "Searching for the Lost Satchel", zoneOrSort = 2437, requiredLevel = 11, questLevel = 16, startedBy = { { 214 } } },
  [70] = { name = "Old Deviate Quest", zoneOrSort = 718, requiredLevel = 8, questLevel = 10, startedBy = { { 211 } } },
}
local NPCX = {
  [210] = { name = "Nara Wildmane", spawns = { [1638] = { { 75, 31 } } }, friendlyToFaction = "H" },
  [211] = { name = "Ebru", spawns = { [17] = { { 46, 36 } } }, friendlyToFaction = "H" },
  [212] = { name = "Mebok Mizzyrix", spawns = { [17] = { { 62, 37 } } }, friendlyToFaction = "AH" },
  [213] = { name = "Dalar Dawnweaver", spawns = { [130] = { { 44, 39 } } }, friendlyToFaction = "H" },
  [214] = { name = "Rahauro", spawns = { [1638] = { { 70, 31 } } }, friendlyToFaction = "H" },
}
local qGet, nGet, iGet = LibQuestieDB.Quest.Get, LibQuestieDB.Npc.Get, LibQuestieDB.Item.Get
LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qGet(id, key) end
LibQuestieDB.Npc.Get = function(id, key) if NPCX[id] then return NPCX[id][key] end; return nGet(id, key) end
LibQuestieDB.Item.Get = function(id, key) if id == 500 then return key == "name" and "Glowing Shard" or nil end; return iGet(id, key) end
LibQuestieDB.Quest.GetAllIds = function()
  local ids = {}
  for i = 1, 24 do ids[#ids + 1] = i end
  for id in pairs(Q) do ids[#ids + 1] = id end
  table.sort(ids)
  return ids
end
-- Log quests 23/24 are WC quests in the log; give them names too
COMPLETED = { [60] = true }
local qdbMod = { IsDoable = function(id) return not COMPLETED[id] end, GetQuest = function(id) return { Id = id } end }
local tuMod = {
  ShowQuestOnMap = function(id) OPENED = "map:" .. id; return true end,
  ShowQuestLog = function(self, quest) OPENED = "log:" .. quest.Id end,
}
local oldImport = QuestieLoader.ImportModule
QuestieLoader.ImportModule = function(self, name)
  if name == "QuestieDB" then return qdbMod end
  if name == "TrackerUtils" then return tuMod end
  return oldImport(self, name)
end

-- Guild and group
GUILD = {
  { "Burnin-Realm", 18 }, { "Rogue-Realm", 20 }, { "Julie-Realm", 19 }, { "Tanky-Realm", 22 }, { "Alt-Realm", 60 },
}
function IsInGuild() return true end
function GetNumGuildMembers() return #GUILD end
function GetGuildRosterInfo(i) local g = GUILD[i]; return g[1], "Member", 1, g[2], "Warrior", "Barrens", "", "", true end
C_GuildInfo = { GuildRoster = function() ROSTER_REQUESTS = (ROSTER_REQUESTS or 0) + 1 end }
GROUPED, GROUPSIZE = false, 0
function IsInGroup() return GROUPED end
function GetNumGroupMembers() return GROUPSIZE end
function InCombatLockdown() return false end
function IsShiftKeyDown() return SHIFT or false end
C_Map.HasUserWaypoint = function() return LAST_PIN ~= nil end
C_Map.ClearUserWaypoint = function() LAST_PIN = nil end
