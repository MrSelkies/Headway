exec(open("run20.py").read().split('if sc == "route":')[0])
# Sam's level 23 Tauren Druid, 3 Dec: the chooser put Stonetalon first on the 5 quests in his log.
# His leveling guide says Ashenvale at 22-25. With his numbers (from his screenshot), Ashenvale is
# the best pick: your log's quests count once (plus a little), next on your path x1.5, and
# Stonetalon is behind you on your path (an 18-22 stop).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local NAME = { [1442] = 'Stonetalon Mountains', [1413] = 'The Barrens', [1440] = 'Ashenvale', [1424] = 'Hillsbrad Foothills',
    [1421] = 'Silverpine Forest', [1441] = 'Thousand Needles' }
  local BYNAME = {}
  for id, n in pairs(NAME) do BYNAME[n] = id end
  local CONT = { [1442] = 1, [1413] = 1, [1440] = 1, [1441] = 1, [1424] = 0, [1421] = 0 }
  -- what his screenshot showed: open now, in the zone for you (easy), yours in your log, to pick up;
  -- "soon" and "weighed" (quests opening in 3 levels; XP-weighed worth) scaled from his saved zone
  -- index (QuestRouteDB.indexCache.zoneQuests2, 3 Dec) to his faction's counts
  local Z = {
    [1442] = { open = 1, good = 17, green = 11, soon = 2, weighed = 27.0, log = 5, pick = 1 },
    [1413] = { open = 4, good = 13, green = 8, soon = 0, weighed = 18.5, log = 6, pick = 0 },
    [1440] = { open = 2, good = 12, green = 1, soon = 3, weighed = 15.3, log = 2, pick = 0 },
    [1424] = { open = 0, good = 13, green = 1, soon = 4, weighed = 19.0, log = 1, pick = 0 },
    [1421] = { open = 0, good = 4, green = 4, soon = 0, weighed = 4.1, log = 2, pick = 0 },
    [1441] = { open = 0, good = 5, green = 0, soon = 5, weighed = 11.0, log = 0, pick = 0 },
  }
  local saved = { QR.MapName, QR.UiMapByName, QR.ToWorld, QR.ZoneAdvice, QR.ZoneQuestsForYou, UnitRace }
  QR.MapName = function(m) return NAME[m] end
  QR.UiMapByName = function(n) return BYNAME[n] end
  QR.ToWorld = function(m) return CONT[m], 0, 0 end
  UnitRace = function() return 'Tauren', 'Tauren', 6 end
  local all = {}
  for ui, z in pairs(Z) do all[#all + 1] = { uiMap = ui, good = z.open, green = 0 } end
  QR.ZoneAdvice = function() return { all = all, next = {} } end
  QR.ZoneQuestsForYou = function(ui) local z = Z[ui]; if z then return z.good, z.green, z.soon, z.weighed end return 0, 0 end
  -- runway at 23 from his saved zone index and completed quests (5 Dec; Alliance quests not filtered
  -- out there, so Ashenvale and Stonetalon run a little long)
  local RUN = { [1442] = 3.0, [1413] = 2.4, [1440] = 5.5, [1424] = 3.0, [1421] = 0.6, [1441] = 3.1 }
  local zr = QR.ZoneRunway
  QR.ZoneRunway = function(ui, st) local r = RUN[ui] or 0; return r, st.level + r, math.floor(r * 10) end
  local counts, picks = {}, {}
  for ui, z in pairs(Z) do counts[ui] = z.log; picks[ui] = z.pick end
  local st = { level = 23, faction = 'Horde', quests = {}, player = { cont = 1, mapID = 1442 },
    plan = { uiMap = 1442, name = 'Stonetalon Mountains', counts = counts, pickups = picks } }
  local list = QR.PlanZoneOptions({ st = st })
  for _, e in ipairs(list) do
    if e.current then tl(string.format('(best is %.2fx your zone)', list[1].score / e.score)) end
    tl(string.format('%s: %s (score %.1f) - %s', e.name, e.verdict, e.score, e.why))
  end
  QR.ZoneRunway = zr
  QR.MapName, QR.UiMapByName, QR.ToWorld, QR.ZoneAdvice, QR.ZoneQuestsForYou, UnitRace = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
