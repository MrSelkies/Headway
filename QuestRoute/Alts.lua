-- Quest Route: alt overview. Remembers each character's level, place, rested XP and next stop,
-- so switching characters means picking up where you left off.

local _, ns = ...
local QR = ns.QR
local floor = math.floor

local function Key()
  local name = UnitName and UnitName("player") or "?"
  local realm = GetRealmName and GetRealmName() or "?"
  return name .. "-" .. realm, name, realm
end

local lastSave = 0
function QR.SaveCharacter(force, result)
  local now = time and time() or 0
  if not force and now - lastSave < 30 then return end
  lastSave = now
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.chars = QuestRouteDB.chars or {}
  local key, name, realm = Key()
  local classFile
  if UnitClass then classFile = select(2, UnitClass("player")) end
  local c = QuestRouteDB.chars[key] or {}
  c.name, c.realm = name, realm
  c.class = UnitClass and UnitClass("player") or "?"
  c.classFile = classFile
  c.level = UnitLevel and UnitLevel("player") or 1
  c.xp = UnitXP and UnitXP("player") or 0
  c.xpMax = UnitXPMax and UnitXPMax("player") or 1
  c.rested = (GetXPExhaustion and GetXPExhaustion()) or 0
  c.resting = IsResting and IsResting() or false
  c.zone = GetZoneText and GetZoneText() or "?"
  c.money = GetMoney and GetMoney() or 0
  c.time = now
  result = result or QR.last
  if result and result.rows then
    for _, row in ipairs(result.rows) do
      local t = QR.StripColors(row.text or "")
      if t:match("^1%. ") then c.nextStop = t:gsub("^1%. ", ""):gsub("%s+%-%s+about.*$", "") break end
    end
    local first = result.route and result.route.stops and result.route.stops[1]
    if first and first.items and first.items[1] and first.items[1].q then
      c.nextQuest = first.items[1].q.title
    end
  end
  QuestRouteDB.chars[key] = c
end

-- Rested XP builds at 5% of a level per 8 hours in an inn or city (a quarter of that
-- elsewhere), up to 150% of a level.
local function RestedNow(c)
  local now = time and time() or 0
  local hours = math.max(0, (now - (c.time or now)) / 3600)
  local rate = (c.resting and 0.05 or 0.0125) * c.xpMax / 8
  return math.min(c.xpMax * 1.5, (c.rested or 0) + rate * hours)
end

local function Ago(t)
  local now = time and time() or 0
  local s = now - (t or now)
  if s < 3600 then return floor(s / 60) .. " min ago" end
  if s < 86400 then return floor(s / 3600) .. " h ago" end
  return floor(s / 86400) .. " days ago"
end

function QR.AltRows()
  local C = QR.Color
  local pal = QR.Palette()
  local rows = {}
  local list = {}
  for key, c in pairs((QuestRouteDB and QuestRouteDB.chars) or {}) do list[#list + 1] = c end
  table.sort(list, function(a, b) return (a.level or 0) > (b.level or 0) end)
  local me = Key()
  if #list == 0 then
    rows[#rows + 1] = { text = "No characters recorded yet. Each one is added the first time you open Quest Route on it." }
  end
  for _, c in ipairs(list) do
    local isMe = (c.name .. "-" .. c.realm) == me
    local pct = c.xpMax > 0 and floor(c.xp / c.xpMax * 100) or 0
    local rested = floor(RestedNow(c) / math.max(1, c.xpMax) * 100)
    rows[#rows + 1] = { text = C(pal.gold, c.name) .. "  level " .. c.level .. " " .. (c.class or "") ..
      "  (" .. pct .. "%)" .. (isMe and C(pal.dim, "  - this character") or "") }
    rows[#rows + 1] = { text = "   " .. (c.zone or "?") .. C(pal.dim, "  - last seen " .. (isMe and "now" or Ago(c.time))) }
    rows[#rows + 1] = { text = "   Rested: " .. (rested > 0 and (rested .. "% of a level" .. (isMe and "" or " (estimated now)")) or "none") ..
      (c.resting and C(pal.dim, "  - logged out resting") or "") }
    if c.nextStop then
      rows[#rows + 1] = { text = "   Next: " .. c.nextStop .. (c.nextQuest and ("  > " .. c.nextQuest) or "") }
    end
    rows[#rows + 1] = { text = "" }
  end
  return rows
end
