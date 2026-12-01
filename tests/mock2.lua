-- Extra mocks for v1.1: travel, gear details, waypoints, townsfolk.
function GetMoney() return 123456 end
function UnitFactionGroup() return "Horde" end
function UnitName() return "Burnin" end
function UnitClass() return "Warlock" end
ZONE, SUBZONE = "Orgrimmar", "Valley of Strength"
function GetZoneText() return ZONE end
function GetSubZoneText() return SUBZONE end
function GetMinimapZoneText() return SUBZONE end
NOW = 100000
function GetTime() return NOW end
function time() return 1795400000 end
HEARTH_CD = { 0, 0 }
function GetItemCount(id) return id == 6948 and 1 or 0 end
function GetItemCooldown(id) return HEARTH_CD[1], HEARTH_CD[2] end
function GetItemInfo(link)
  for slot, g in pairs(GEAR) do if link:find(g[1], 1, true) then return g[1], link, g[2], 20, g[4] or 15 end end
end
Enum = { FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 } }
function UnitOnTaxi() return false end
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end PRINTED = (PRINTED or "") .. table.concat(t, " ") .. "\n" end
ChatFontNormal = {}
function hooksecurefunc() end

-- Map pins
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, x = x, y = y } end }
C_Map.CanSetUserWaypointOnMap = function(m) return m ~= 1454 end -- cities refuse pins
C_Map.SetUserWaypoint = function(p) LAST_PIN = p end
C_Map.GetMapPosFromWorldPos = function(cont, world, map)
  local m = MAPS[map]; return map, { x = (world.x - m.ox) / m.w, y = (world.y - m.oy) / m.h }
end
local gmi = C_Map.GetMapInfo
C_Map.GetMapInfo = function(map)
  local info = gmi(map); if info and map == 1454 then info.parentMapID = 1411 end; return info
end
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) SUPERTRACK = v end }

-- Auctioneers for the gear verdict (Orgrimmar AH)
LIBNPC = LibQuestieDB.Npc
local oldGet = LibQuestieDB.Npc.Get
LibQuestieDB.Npc.Get = function(id, key)
  if id == 900 then
    if key == "spawns" then return { [1637] = { { 54, 66 } } } end
    if key == "name" then return "Auctioneer Thathung" end
    if key == "friendlyToFaction" then return "H" end
    return nil
  end
  return oldGet(id, key)
end
Questie = { db = { char = { townsfolk = { Auctioneer = { 900 } } } } }
