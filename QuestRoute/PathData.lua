-- Headway: the leveling path (4.0, #36). A map of connected stations, like a subway map, written by
-- people and reviewed by the team: where players level, from each starting zone, with the
-- alternatives along the way. Live quest data keeps it honest (ZonePlan.lua weighs both).
--
-- Station: a zone, or part of one, with a level band and its hubs. Big zones are split by quest
-- level (the Barrens' north at 10-18, its south at 25-30), not by drawn borders.
-- Line: { from, to, rec = true } is the usual way on; without rec it's an alternative.
--
-- First draft: Horde, from the leveling guides written for Sam in November 2026 (Tauren Druid's
-- "Route at a glance"), plus the Undead start through Silverpine and the Hillsbrad branch.
-- To do: Alliance; Zephras Isle (Skyborne). Please correct anything that's off from play.

local _, ns = ...
local QR = ns.QR

QR.pathData = {
  stations = {
    -- starting zones (start = the races that begin there; their race tokens from UnitRace)
    durotar    = { zone = "Durotar", min = 1, max = 10, hubs = "Valley of Trials, Razor Hill", faction = "H", start = { Orc = true, Troll = true } },
    mulgore    = { zone = "Mulgore", min = 1, max = 10, hubs = "Camp Narache, Bloodhoof Village", faction = "H", start = { Tauren = true } },
    tirisfal   = { zone = "Tirisfal Glades", min = 1, max = 10, hubs = "Deathknell, Brill", faction = "H", start = { Scourge = true, Undead = true } },
    -- the Horde road
    barrensN   = { zone = "The Barrens", min = 10, max = 18, hubs = "Crossroads, Ratchet", faction = "H" },
    silverpine = { zone = "Silverpine Forest", min = 10, max = 20, hubs = "The Sepulcher", faction = "H" },
    stonetalon = { zone = "Stonetalon Mountains", min = 18, max = 22, hubs = "Malaka'jin, Sun Rock Retreat" },
    ashenvale  = { zone = "Ashenvale", min = 22, max = 25, hubs = "Splintertree Post" },
    hillsbrad  = { zone = "Hillsbrad Foothills", min = 20, max = 30, hubs = "Tarren Mill" },
    barrensS   = { zone = "The Barrens", min = 25, max = 30, hubs = "Camp Taurajo", faction = "H" },
    needles    = { zone = "Thousand Needles", min = 25, max = 35, hubs = "Freewind Post, Mirage Raceway" },
    arathi     = { zone = "Arathi Highlands", min = 30, max = 35, hubs = "Hammerfall" },
    stv        = { zone = "Stranglethorn Vale", min = 30, max = 45, hubs = "Grom'gol, Booty Bay" },
    desolace   = { zone = "Desolace", min = 30, max = 40, hubs = "Shadowprey Village" },
    dustwallow = { zone = "Dustwallow Marsh", min = 35, max = 45, hubs = "Brackenwall Village" },
    riverglades = { zone = "Riverglades", alt = "The Riverglades", min = 35, max = 45, hubs = "Powderfuse Port, Rog'mar" },
    shendralas = { zone = "Shen'dralas", min = 38, max = 45 },
    tanaris    = { zone = "Tanaris", min = 45, max = 48, hubs = "Gadgetzan" },
    feralas    = { zone = "Feralas", min = 48, max = 51, hubs = "Camp Mojache" },
    ungoro     = { zone = "Un'Goro Crater", min = 51, max = 54, hubs = "Marshal's Refuge" },
    felwood    = { zone = "Felwood", min = 54, max = 57, hubs = "Emerald Sanctuary, Timbermaw Hold" },
    winterspring = { zone = "Winterspring", min = 57, max = 60, hubs = "Everlook" },
  },
  lines = {
    { "durotar", "barrensN", rec = true },
    { "mulgore", "barrensN", rec = true },
    { "tirisfal", "silverpine", rec = true },
    { "silverpine", "barrensN" },
    { "silverpine", "hillsbrad", rec = true },
    { "barrensN", "stonetalon", rec = true },
    { "stonetalon", "ashenvale", rec = true },
    { "stonetalon", "hillsbrad" },
    { "ashenvale", "barrensS", rec = true },
    { "ashenvale", "needles", rec = true },
    { "hillsbrad", "arathi", rec = true },
    { "hillsbrad", "barrensS" },
    { "barrensS", "needles", rec = true },
    { "needles", "riverglades", rec = true }, -- through Tanaris, by boat from Steamwheedle Port
    { "needles", "desolace" },
    { "needles", "stv" },
    { "arathi", "stv", rec = true },
    { "arathi", "riverglades" },
    { "stv", "riverglades" },
    { "desolace", "riverglades" },
    { "desolace", "shendralas" },
    { "riverglades", "shendralas" },
    { "riverglades", "dustwallow" },
    { "riverglades", "tanaris", rec = true },
    { "shendralas", "tanaris" },
    { "dustwallow", "tanaris" },
    { "tanaris", "feralas", rec = true },
    { "feralas", "ungoro", rec = true },
    { "ungoro", "felwood", rec = true },
    { "felwood", "winterspring", rec = true },
  },
}

-- The stations at your level on your path: walking the lines from your starting zone, every station
-- whose band fits your level, marked "next" when you get there by usual lines only, "alt" when an
-- alternative is on the way; "behind" for zones you've passed (all their stations on your path are
-- below your level). Returns [zone name] = { kind = "next" | "alt" | "behind", hubs = "..." }.
local cache = {}
function QR.PathStations(level, race, faction)
  local key = (level or 0) .. ":" .. tostring(race) .. ":" .. tostring(faction)
  if cache[key] then return cache[key] end
  local d = QR.pathData
  local mine = faction == "Alliance" and "A" or "H"
  local out = {}
  local starts = {}
  for id, s in pairs(d.stations) do
    if s.start and (s.faction == nil or s.faction == mine) and (race == nil or s.start[race]) then starts[#starts + 1] = id end
  end
  if #starts == 0 then -- an unknown race: any of your faction's starts
    for id, s in pairs(d.stations) do if s.start and (s.faction == nil or s.faction == mine) then starts[#starts + 1] = id end end
  end
  local links = {}
  for _, l in ipairs(d.lines) do
    links[l[1]] = links[l[1]] or {}
    table.insert(links[l[1]], { to = l[2], rec = l.rec and true or false })
  end
  -- best way to reach each station: all usual lines beats any alternative
  local best, queue = {}, {}
  for _, id in ipairs(starts) do best[id] = true; queue[#queue + 1] = id end
  local i = 1
  while i <= #queue do
    local id = queue[i]; i = i + 1
    for _, e in ipairs(links[id] or {}) do
      local s = d.stations[e.to]
      if s and (s.faction == nil or s.faction == mine) then
        local rec = best[id] and e.rec
        if best[e.to] == nil or (rec and best[e.to] == false) then
          best[e.to] = rec
          queue[#queue + 1] = e.to
        end
      end
    end
  end
  -- zones you've passed on your path: every station of theirs on your path is below your level
  local behind, ahead = {}, {}
  for id in pairs(best) do
    local s = d.stations[id]
    for _, name in ipairs({ s.zone, s.alt }) do
      if name then
        if s.max < level then behind[name] = true else ahead[name] = true end
      end
    end
  end
  for name in pairs(behind) do if not ahead[name] then out[name] = { kind = "behind" } end end
  for id, rec in pairs(best) do
    local s = d.stations[id]
    if level >= s.min - 1 and level <= s.max then
      for _, name in ipairs({ s.zone, s.alt }) do
        if name then
          local cur = out[name]
          local kind = rec and "next" or "alt"
          if not cur or (kind == "next" and cur.kind == "alt") then
            out[name] = { kind = kind, hubs = s.hubs, min = s.min, max = s.max }
          end
        end
      end
    end
  end
  cache[key] = out
  return out
end
