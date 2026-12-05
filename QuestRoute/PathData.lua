-- Headway: the leveling path (4.0, #36). A map of connected stations, like a subway map, written by
-- people and checked against the leveling guides: where players level, from each starting zone, with
-- the alternatives along the way. Live quest data keeps it honest (ZonePlan.lua weighs both).
--
-- Station: a zone, or part of one, with a level band and its hubs. Big zones are split by quest
-- level (the Barrens' north at 10-18, its south at 25-30), not by drawn borders. `faction` = only
-- that faction's path uses it; `hubs` can differ per faction ({ H = ..., A = ... }).
-- Line: { from, to, rec = true } is the usual way on; without rec it's an alternative. Lines are
-- per faction (lines.H, lines.A), then lines.both for the shared road from the mid 30s on.
--
-- Sources, checked 4 Dec 2026 (see docs/DATA-REVIEW.md): Icy Veins "Every zone from 1 to 60"
-- (Nov 2026), wow.gg "Where to level as Alliance / Horde" (updated 17 Nov 2026), Wowhead zone
-- ranges (via a 22 Nov 2026 summary), and the Horde guide written for Sam in November 2026 (Tauren
-- Druid's "Route at a glance", which picked Stonetalon then Ashenvale over the southern Barrens).
-- Only zone names, bands and order come from guides; Headway's notes are its own words.

local _, ns = ...
local QR = ns.QR

QR.pathDataAsOf = "2026-12-04"

QR.pathData = {
  stations = {
    -- starting zones (start = the races that begin there; their race tokens from UnitRace)
    durotar    = { zone = "Durotar", min = 1, max = 10, hubs = "Valley of Trials, Razor Hill", faction = "H", start = { Orc = true, Troll = true } },
    mulgore    = { zone = "Mulgore", min = 1, max = 10, hubs = "Camp Narache, Bloodhoof Village", faction = "H", start = { Tauren = true } },
    tirisfal   = { zone = "Tirisfal Glades", min = 1, max = 10, hubs = "Deathknell, Brill", faction = "H", start = { Scourge = true, Undead = true } },
    elwynn     = { zone = "Elwynn Forest", min = 1, max = 10, hubs = "Northshire, Goldshire", faction = "A", start = { Human = true } },
    dunmorogh  = { zone = "Dun Morogh", min = 1, max = 10, hubs = "Coldridge Valley, Kharanos", faction = "A", start = { Dwarf = true, Gnome = true } },
    teldrassil = { zone = "Teldrassil", min = 1, max = 10, hubs = "Shadowglen, Dolanaar", faction = "A", start = { NightElf = true } },
    -- Skyborne, either faction: airships to Mulgore (Horde) or Dalaran in Alterac (Alliance)
    zephras    = { zone = "Zephras Isle", min = 1, max = 12, start = { Skyborne = true } },

    -- the Horde road
    barrensN   = { zone = "The Barrens", label = "Northern Barrens", min = 10, max = 18, hubs = "Crossroads, Ratchet", faction = "H" },
    silverpine = { zone = "Silverpine Forest", min = 10, max = 20, hubs = "The Sepulcher", faction = "H" },
    stonetalon = { zone = "Stonetalon Mountains", min = 18, max = 22, hubs = { H = "Malaka'jin, Sun Rock Retreat", A = "Stonetalon Peak" } },
    ashenvale  = { zone = "Ashenvale", min = 22, max = 25, hubs = "Splintertree Post", faction = "H" },
    barrensS   = { zone = "The Barrens", label = "Southern Barrens", min = 25, max = 30, hubs = "Camp Taurajo", faction = "H" },

    -- the Alliance road
    westfall   = { zone = "Westfall", min = 10, max = 18, hubs = "Sentinel Hill", faction = "A" },
    lochmodan  = { zone = "Loch Modan", min = 10, max = 18, hubs = "Thelsamar", faction = "A" },
    darkshore  = { zone = "Darkshore", min = 11, max = 19, hubs = "Auberdine", faction = "A" },
    redridge   = { zone = "Redridge Mountains", min = 15, max = 25, hubs = "Lakeshire", faction = "A" },
    duskwood   = { zone = "Duskwood", min = 20, max = 30, hubs = "Darkshire", faction = "A" },
    wetlands   = { zone = "Wetlands", min = 20, max = 30, hubs = "Menethil Harbor", faction = "A" },
    ashenvaleA = { zone = "Ashenvale", min = 20, max = 28, hubs = "Astranaar", faction = "A" },

    -- shared (contested) zones
    hillsbrad  = { zone = "Hillsbrad Foothills", min = 20, max = 30, hubs = { H = "Tarren Mill", A = "Southshore" } },
    needles    = { zone = "Thousand Needles", min = 25, max = 35, hubs = { H = "Freewind Post, Mirage Raceway", A = "Mirage Raceway" } },
    arathi     = { zone = "Arathi Highlands", min = 30, max = 35, hubs = { H = "Hammerfall", A = "Refuge Pointe" } },
    stv        = { zone = "Stranglethorn Vale", min = 30, max = 45, hubs = { H = "Grom'gol, Booty Bay", A = "Rebel Camp, Booty Bay" } },
    desolace   = { zone = "Desolace", min = 30, max = 40, hubs = { H = "Shadowprey Village", A = "Nijel's Point" } },
    alterac    = { zone = "Alterac Mountains", min = 30, max = 40 },
    dustwallow = { zone = "Dustwallow Marsh", min = 35, max = 45, hubs = { H = "Brackenwall Village", A = "Theramore" } },
    badlands   = { zone = "Badlands", min = 35, max = 45, hubs = { H = "Kargath" } },
    swamp      = { zone = "Swamp of Sorrows", min = 35, max = 45, hubs = { H = "Stonard" } },
    riverglades = { zone = "Riverglades", alt = "The Riverglades", min = 35, max = 45, hubs = { H = "Rog'mar, Powderfuse Port", A = "Farholde Keep, Powderfuse Port" } },
    shendralas = { zone = "Shen'dralas", min = 38, max = 45 }, -- (no published range yet: guides say 35-45)
    tanaris    = { zone = "Tanaris", min = 43, max = 50, hubs = "Gadgetzan" },
    feralas    = { zone = "Feralas", min = 45, max = 50, hubs = { H = "Camp Mojache", A = "Feathermoon Stronghold" } },
    hinterlands = { zone = "The Hinterlands", min = 42, max = 50, hubs = { H = "Revantusk Village", A = "Aerie Peak" } },
    searing    = { zone = "Searing Gorge", min = 45, max = 50, hubs = "Thorium Point" },
    azshara    = { zone = "Azshara", min = 45, max = 55 },
    blasted    = { zone = "Blasted Lands", min = 46, max = 55, hubs = { A = "Nethergarde Keep" } },
    ungoro     = { zone = "Un'Goro Crater", min = 48, max = 55, hubs = "Marshal's Refuge" },
    felwood    = { zone = "Felwood", min = 50, max = 55, hubs = "Emerald Sanctuary, Timbermaw Hold" },
    steppes    = { zone = "Burning Steppes", min = 50, max = 58, hubs = { H = "Flame Crest", A = "Morgan's Vigil" } },
    wpl        = { zone = "Western Plaguelands", min = 51, max = 58, hubs = "Chillwind Camp, the Bulwark" },
    epl        = { zone = "Eastern Plaguelands", min = 53, max = 60, hubs = "Light's Hope Chapel" },
    silithus   = { zone = "Silithus", min = 55, max = 60, hubs = "Cenarion Hold" },
    winterspring = { zone = "Winterspring", min = 55, max = 60, hubs = "Everlook" },
    hyjal      = { zone = "Mount Hyjal", min = 60, max = 60 },
  },
  lines = {
    H = {
      { "durotar", "barrensN", rec = true },
      { "mulgore", "barrensN", rec = true },
      { "zephras", "barrensN", rec = true }, -- airship to Mulgore
      { "zephras", "silverpine" },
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
      { "hillsbrad", "alterac" },
      { "barrensS", "needles", rec = true },
      { "needles", "desolace", rec = true },
      { "needles", "riverglades" }, -- through Tanaris, by boat from Powderfuse Port
      { "needles", "stv" },
      { "needles", "dustwallow" },
      { "arathi", "stv", rec = true },
      { "arathi", "riverglades" },
      { "desolace", "riverglades", rec = true },
      { "desolace", "stv" },
      { "desolace", "badlands" },
      { "stv", "swamp" },
    },
    A = {
      { "elwynn", "westfall", rec = true },
      { "dunmorogh", "lochmodan", rec = true },
      { "teldrassil", "darkshore", rec = true },
      { "zephras", "lochmodan", rec = true }, -- airship to Dalaran, then the Southshore boat to Menethil
      { "zephras", "westfall" },
      { "zephras", "darkshore" },
      { "westfall", "redridge", rec = true },
      { "westfall", "duskwood" },
      { "lochmodan", "wetlands", rec = true },
      { "lochmodan", "redridge" },
      { "darkshore", "ashenvaleA", rec = true },
      { "darkshore", "wetlands" }, -- the Auberdine boat to Menethil
      { "redridge", "duskwood", rec = true },
      { "duskwood", "stv", rec = true },
      { "duskwood", "wetlands" },
      { "wetlands", "arathi", rec = true },
      { "wetlands", "hillsbrad" },
      { "wetlands", "duskwood" },
      { "ashenvaleA", "desolace", rec = true },
      { "ashenvaleA", "stonetalon" },
      { "ashenvaleA", "wetlands" },
      { "ashenvaleA", "needles" },
      { "hillsbrad", "arathi", rec = true },
      { "hillsbrad", "alterac" },
      { "arathi", "stv", rec = true },
      { "arathi", "riverglades" },
      { "desolace", "riverglades", rec = true },
      { "desolace", "stv" },
      { "desolace", "dustwallow" },
      { "stv", "riverglades", rec = true },
      { "stv", "badlands" },
      { "stv", "swamp" },
    },
    both = {
      { "desolace", "shendralas" },
      { "riverglades", "tanaris", rec = true },
      { "riverglades", "shendralas" },
      { "riverglades", "dustwallow" },
      { "riverglades", "feralas" },
      { "riverglades", "hinterlands" },
      { "shendralas", "tanaris" },
      { "dustwallow", "tanaris" },
      { "badlands", "searing" },
      { "swamp", "blasted" },
      { "tanaris", "feralas", rec = true },
      { "tanaris", "ungoro", rec = true },
      { "tanaris", "azshara" },
      { "feralas", "ungoro", rec = true },
      { "hinterlands", "searing" },
      { "hinterlands", "wpl" },
      { "searing", "steppes" },
      { "blasted", "steppes" },
      { "azshara", "felwood" },
      { "ungoro", "felwood", rec = true },
      { "ungoro", "silithus" },
      { "felwood", "winterspring", rec = true },
      { "felwood", "wpl" },
      { "steppes", "wpl" },
      { "wpl", "epl" },
      { "winterspring", "epl" },
      { "winterspring", "hyjal", rec = true }, -- through Darkwhisper Gorge, at 60
    },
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
  -- (Skyborne's race token isn't confirmed; any token naming them counts)
  if type(race) == "string" and race:lower():find("sky") then race = "Skyborne" end
  local out = {}
  local starts = {}
  for id, s in pairs(d.stations) do
    if s.start and (s.faction == nil or s.faction == mine) and (race == nil or s.start[race]) then starts[#starts + 1] = id end
  end
  if #starts == 0 then -- an unknown race: any of your faction's starts
    for id, s in pairs(d.stations) do if s.start and s.faction == mine then starts[#starts + 1] = id end end
  end
  local links = {}
  for _, list in ipairs({ d.lines[mine] or {}, d.lines.both or {} }) do
    for _, l in ipairs(list) do
      links[l[1]] = links[l[1]] or {}
      table.insert(links[l[1]], { to = l[2], rec = l.rec and true or false })
    end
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
  local function hubsOf(s)
    if type(s.hubs) == "table" then return s.hubs[mine] end
    return s.hubs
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
            out[name] = { kind = kind, hubs = hubsOf(s), min = s.min, max = s.max }
          end
        end
      end
    end
  end
  cache[key] = out
  return out
end

-- Your path around where you are, for a tooltip (Sam, 5 Dec: "Your Path"): the zone before the one
-- you're questing in, that zone, and the next one, each { zone, min, max, role }, following the
-- usual lines from your start. `cur` and `nxt` are zone names; either can be missing from the path.
function QR.PathAround(cur, nxt, level, race, faction)
  local d = QR.pathData
  local mine = faction == "Alliance" and "A" or "H"
  if type(race) == "string" and race:lower():find("sky") then race = "Skyborne" end
  local function ok(s) return s and (s.faction == nil or s.faction == mine) end
  local reach, queue = {}, {}
  for id, s in pairs(d.stations) do
    if s.start and ok(s) and (race == nil or s.start[race]) then reach[id] = true; queue[#queue + 1] = id end
  end
  local from = {} -- [station] = stations with a usual line to it
  local lines = {}
  for _, list in ipairs({ d.lines[mine] or {}, d.lines.both or {} }) do
    for _, l in ipairs(list) do if l.rec then lines[#lines + 1] = l end end
  end
  local i = 1
  while i <= #queue do
    local id = queue[i]; i = i + 1
    for _, l in ipairs(lines) do
      if l[1] == id and ok(d.stations[l[2]]) then
        from[l[2]] = from[l[2]] or {}
        table.insert(from[l[2]], id)
        if not reach[l[2]] then reach[l[2]] = true; queue[#queue + 1] = l[2] end
      end
    end
  end
  local function named(name)
    local s = d.stations
    return function(id) return name and (s[id].zone == name or s[id].alt == name) end
  end
  -- the station you're at: the zone you're questing in, the stretch of it for your level
  local here, hereGap
  local isCur = named(cur)
  for id in pairs(reach) do
    if isCur(id) then
      local s = d.stations[id]
      local gap = (level < s.min and s.min - level) or (level > s.max and level - s.max) or 0
      if not here or gap < hereGap then here, hereGap = id, gap end
    end
  end
  local out = {}
  local function add(id, role)
    local s = d.stations[id]
    -- (label: a zone the path visits twice, at different levels, says which part)
    out[#out + 1] = { zone = s.label or s.zone, min = s.min, max = s.max, role = role }
  end
  if here then
    -- before: a zone you'd finish before this one starts (Ashenvale 22-25 before Thousand Needles
    -- 25-35, not the Southern Barrens 25-30 beside it; Sam, 5 Dec), the latest of them
    local prev
    local hs = d.stations[here]
    for _, p in ipairs(from[here] or {}) do
      local ps = d.stations[p]
      local fits = ps.max <= hs.min
      local pf = prev and d.stations[prev].max <= hs.min
      if not prev or (fits and not pf) or (fits == pf and ps.max > d.stations[prev].max) then prev = p end
    end
    if prev then add(prev, "before") end
    add(here, "now")
  end
  local isNext = named(nxt)
  local nextId
  for id in pairs(reach) do
    if isNext(id) and id ~= here then
      local s = d.stations[id]
      local linked = false
      for _, p in ipairs(from[id] or {}) do if p == here then linked = true end end
      local score = (linked and 0 or 100) + math.abs((s.min + s.max) / 2 - level)
      if not nextId or score < nextId.score then nextId = { id = id, score = score } end
    end
  end
  if nextId then add(nextId.id, "next") end
  return out
end
