exec(open("run20.py").read().split('if sc == "route":')[0])
# 4.0's plan (#35): the route is about the zone you're leveling in. Barrens quests while standing in
# Orgrimmar (Remedy's case): the plan is the Barrens, the route stays there, Durotar's quest goes to
# "Other zones" (with a pick-up there, kept only if it turns out to be on the way), and a turn-in
# over the border stays with its quest.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  -- runway (levels of questing, QR.ZoneRunway): the Barrens carries you further than Stonetalon
  RUNWAY = { [1413] = 3, [1442] = 1.5 }
  QR.ZoneRunway = function(ui, st) local r = RUNWAY[ui] or 0; return r, (st.level or 15) + r, math.floor(r * 10) end
  QuestRouteDB.planEnabled = true
  local refresh = QR.Refresh
  QR.Refresh = function() end
  QuestRouteCharDB.plan = nil
  local function spot(ui, x, y) local c, wx, wy = QR.ToWorld(ui, x / 100, y / 100); return { uiMap = ui, zx = x, zy = y, cont = c, x = wx, y = wy } end
  local function item(id, title, bucket, ui, x, y, extra)
    local it = { q = { id = id, title = title, bucket = bucket }, spot = spot(ui, x, y), value = 10 }
    for k, v in pairs(extra or {}) do it.q[k] = v end
    return it
  end
  local function list(items)
    local t = {}
    for _, it in ipairs(items) do t[#t + 1] = (it.q.title or '?') .. (it.q.projected and ' (turn-in)' or '') end
    return table.concat(t, ', ')
  end
  local here = { mapID = 1454 }
  here.cont, here.x, here.y = QR.ToWorld(1454, 0.5, 0.5)
  local st = { player = here, level = 15 }
  local tiq = { id = 103, title = 'Fur Trade' }
  local items = {
    item(101, 'Raptor Thieves', 'active', 1413, 55, 40),
    item(102, 'Kolkar Leaders', 'active', 1413, 45, 35),
    item(103, 'Fur Trade', 'active', 1413, 62, 30),
    item(103, 'Fur Trade', 'turnin', 1411, 40, 20, { projected = true, parentQ = tiq }),
    item(104, 'Lost in Battle', 'turnin', 1413, 50, 30),
    item(201, 'Vile Familiars', 'active', 1411, 45, 55),
    item(202, 'A Peon Pick-up', 'pickup', 1411, 52, 40),
  }
  local mine, other = QR.PlanSplit(items, st)
  tl('plan: ' .. tostring(st.plan.name) .. ', ' .. st.plan.quests .. ' quests, away ' .. tostring(st.plan.away) .. ', chosen ' .. tostring(st.plan.chosen))
  tl('route: ' .. list(mine))
  tl('other zones: ' .. list(other))
  tl('suggest: ' .. tostring(st.plan.suggest and st.plan.suggest.text))
  local cont, from = QR.PlanStart(st)
  tl('route on the plan continent from: ' .. (from and from.uiMap and tostring(from.uiMap) or (from == here and 'where you are' or 'nowhere yet')))
  -- you get to the Barrens: that's where the route starts from later
  local there = { mapID = 1413 }; there.cont, there.x, there.y = QR.ToWorld(1413, 0.5, 0.4)
  st = { player = there, level = 15 }
  QR.PlanSplit(items, st)
  tl('in the Barrens: away ' .. tostring(st.plan.away) .. ', last position saved ' .. tostring(QuestRouteCharDB.plan.lastPos and QuestRouteCharDB.plan.lastPos.uiMap))
  -- two turn-ins in Durotar: Headway asks about switching
  C_Map.GetBestMapForUnit = function() return 1411 end
  QR.NotePlanActivity(); QR.NotePlanActivity()
  st = { player = here, level = 15 }
  QR.PlanSplit(items, st)
  tl('after questing in Durotar: ' .. tostring(st.plan.suggest and st.plan.suggest.text))
  -- you keep the Barrens: no question for a while
  QR.KeepPlan(1411)
  st = { player = here, level = 15 }
  QR.PlanSplit(items, st)
  tl('after keep: ' .. tostring(st.plan.suggest and st.plan.suggest.text))
  -- you switch to Durotar: it's your choice now; most of your quests are in the Barrens, so it asks
  QR.SetPlanZone(1411)
  st = { player = here, level = 15 }
  mine, other = QR.PlanSplit(items, st)
  tl('chose Durotar: ' .. st.plan.name .. ', chosen ' .. tostring(st.plan.chosen) .. ', route ' .. list(mine))
  tl('  suggest: ' .. tostring(st.plan.suggest and st.plan.suggest.text))
  -- only a pick-up left in Durotar: still a plan (you chose it)
  st = { player = here, level = 15 }
  QR.PlanSplit({ items[1], items[2], items[7] }, st)
  tl('only a pick-up there: plan ' .. st.plan.name)
  -- nothing left in Durotar at all: Headway picks again, quietly
  local l2 = {}
  for _, it in ipairs(items) do if it.spot.uiMap == 1413 then l2[#l2 + 1] = it end end
  st = { player = here, level = 15 }
  QR.PlanSplit(l2, st)
  tl('Durotar done: plan ' .. st.plan.name .. ', chosen ' .. tostring(st.plan.chosen))
  -- the whole pipeline with the plan on: no errors, and the route card says where you're questing
  QR.Refresh = refresh
  QuestRouteCharDB.plan = nil
  local r = QR.Compute()
  tl('compute ok: ' .. tostring(r and r.rows and #r.rows > 0))
  -- in Stonetalon (a few quests) while the chooser's best pick is clearly elsewhere: the route card asks, from the
  -- chooser's ranking (one answer everywhere)
  QuestRouteCharDB.plan = { uiMap = 1442, name = 'Stonetalon Mountains', chosen = true }
  r = QR.Compute()
  for _, row in ipairs(r.rows) do
    local t = QR.StripColors(row.text or '')
    if t:find('Questing in') or t:find('best pick') or t:find('questing in') then tl('card: ' .. t) end
  end
  -- right-click: stay. It doesn't ask again for a while.
  for _, row in ipairs(r.rows) do if row.onRightClick then row.onRightClick() end end
  r = QR.Compute()
  local asks = false
  for _, row in ipairs(r.rows) do if QR.StripColors(row.text or ''):find('best pick') then asks = true end end
  tl('after staying: still asks ' .. tostring(asks))
  QuestRouteDB.planEnabled = nil
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
