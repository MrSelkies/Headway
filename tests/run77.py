exec(open("run20.py").read().split('if sc == "route":')[0])
# 4.0 zone chooser (#37): zones with your quests and zones for your level, the best first with why;
# "Show my best route" picks it; choosing one makes it the plan.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  -- runway (levels of questing, QR.ZoneRunway): the Barrens carries you further than Stonetalon
  RUNWAY = { [1413] = 3, [1442] = 1.5 }
  QR.ZoneRunway = function(ui, st) local r = RUNWAY[ui] or 0; return r, (st.level or 15) + r, math.floor(r * 10) end
  QuestRouteDB.planEnabled = true
  QuestRouteCharDB.plan = nil
  local refresh = QR.Refresh
  QR.Refresh = function() end
  local function spot(ui, x, y) local c, wx, wy = QR.ToWorld(ui, x / 100, y / 100); return { uiMap = ui, zx = x, zy = y, cont = c, x = wx, y = wy } end
  local function item(id, title, bucket, ui, x, y) return { q = { id = id, title = title, bucket = bucket }, spot = spot(ui, x, y), value = 10 } end
  -- a dungeon quest (filed under Ragefire Chasm, turned in in Thunder Bluff) is no zone to level in
  local gmi = C_Map.GetMapInfo
  C_Map.GetMapInfo = function(id) if id == 213 then return { name = 'Ragefire Chasm', mapType = 4, parentMapID = 0 } end return gmi and gmi(id) end
  local og = QR.dbGet
  QR.dbGet = function(kind, id, field) if kind == 'Quest' and id == 401 and field == 'zoneOrSort' then return 2437 end return og(kind, id, field) end
  local dfa = QR.DungeonForArea
  QR.DungeonForArea = function(a) if a == 2437 then return 'Ragefire Chasm' end return dfa and dfa(a) end
  local uma = QR.UiMapForArea
  QR.UiMapForArea = function(a) if a == 2437 then return 213 end return uma(a) end
  local items = {
    item(401, 'Returning the Lost Satchel', 'turnin', 213, 50, 50),
    item(101, 'Raptor Thieves', 'active', 1413, 55, 40), item(102, 'Kolkar Leaders', 'active', 1413, 45, 35),
    item(103, 'Fur Trade', 'active', 1413, 62, 30), item(201, 'Vile Familiars', 'active', 1411, 45, 55),
    item(301, 'Stonetalon pick-up', 'pickup', 1442, 50, 50),
    item(501, 'Mura Runetotem', 'turnin', 1421, 43, 42), -- one stray turn-in: not a place to level
  }
  local here = { mapID = 1413 }; here.cont, here.x, here.y = QR.ToWorld(1413, 0.5, 0.4)
  local st = { player = here, level = 15, faction = 'Horde', quests = {} }
  QR.PlanSplit(items, st)
  -- zone advice: Stonetalon has quests waiting at your level, and you're not done with the Barrens
  local za = QR.ZoneAdvice
  QR.ZoneAdvice = function() return { all = { { uiMap = 1442, good = 6, green = 0, min = 15, max = 25 }, { uiMap = 1413, good = 8, green = 2, min = 10, max = 25 } }, moveOn = false, next = {} } end
  local function show(label)
    local list = QR.PlanZoneOptions({ st = st })
    tl(label)
    for _, e in ipairs(list) do
      tl('  ' .. e.name .. ' ' .. tostring(e.min) .. '-' .. tostring(e.max) .. ' (' .. tostring(e.rangeColor) .. ') ' .. e.verdict .. (e.best and ' [best]' or '') .. (e.current and ' [your zone]' or '') .. ': ' .. e.why)
    end
  end
  show('in the Barrens with most quests there:')
  -- time to move on: the advice's next zone is the best
  -- like the real advice, it works from your current zone: always "move on" to the other one
  QR.ZoneAdvice = function(s2) local cur = s2.plan and s2.plan.uiMap; return { all = { { uiMap = 1442, good = 6, green = 0, min = 15, max = 25 }, { uiMap = 1413, good = 1, green = 9, min = 10, max = 25 } }, moveOn = true, next = { { uiMap = cur == 1413 and 1442 or 1413 } } } end
  RUNWAY[1413] = 0.4 -- the Barrens nearly done: little runway left there
  show('when the Barrens is nearly done:')
  -- picking the best never changes which zone is best (Sam: Stonetalon, then the Barrens, flip)
  local function bestName() local _, b = QR.PlanZoneOptions({ st = st }); return b and b.name end
  local before = bestName()
  QR.SetPlanZone(1442); QR.PlanSplit(items, st)
  local after = bestName()
  QR.SetPlanZone(1413); QR.PlanSplit(items, st)
  tl('best before picking: ' .. tostring(before) .. ', after picking Stonetalon: ' .. tostring(after) .. ', after the Barrens: ' .. tostring(bestName()))
  QR.BestPlan({ st = st })
  tl('Show my best route: plan ' .. QuestRouteCharDB.plan.name .. ', chosen ' .. tostring(QuestRouteCharDB.plan.chosen))
  -- picking a zone from the list makes it the plan, as your choice
  QR.SetPlanZone(1411)
  tl('picked Durotar: plan ' .. QuestRouteCharDB.plan.name .. ', chosen ' .. tostring(QuestRouteCharDB.plan.chosen))
  -- the window opens with the best route first
  QR.ShowZoneChooser({ st = st })
  local titles = {}
  for _, c in ipairs(QR.zoneChooserCards) do
    if c.shown then titles[#titles + 1] = QR.StripColors(rawget(c.title, 'text') or '?') end
  end
  tl('chooser cards: ' .. table.concat(titles, ' | '))
  -- nothing great anywhere: say what to do, and offer a dungeon
  QR.ZoneAdvice = function() return { all = { { uiMap = 1442, good = 2, green = 0, min = 15, max = 25 }, { uiMap = 1413, good = 1, green = 1, min = 10, max = 25 } }, moveOn = false, next = {} } end
  QuestRouteCharDB.plan = nil
  st = { player = here, level = 15, faction = 'Horde', quests = {} }
  QR.PlanSplit(items, st)
  local thin = { st = st, dungeons = { { name = 'Wailing Caverns', level = 'high', minL = 17, maxL = 24 } } }
  local _, _, advice = QR.PlanZoneOptions(thin)
  tl('thin: ' .. tostring(advice))
  QR.ShowZoneChooser(thin)
  titles = {}
  for _, c in ipairs(QR.zoneChooserCards) do
    if c.shown then titles[#titles + 1] = QR.StripColors(rawget(c.title, 'text') or '?') end
  end
  tl('chooser cards: ' .. table.concat(titles, ' | '))
  QR.ZoneAdvice = za
  QR.dbGet, QR.DungeonForArea, QR.UiMapForArea, C_Map.GetMapInfo = og, dfa, uma, gmi
  QR.Refresh = refresh
  QuestRouteDB.planEnabled = nil
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
