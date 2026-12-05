# A brand-new character has an empty quest log, but the route still names its zone, so the zone
# chooser is one click away (a fresh Human in Northshire had no "Questing in" line; Sam, 4 Dec).
# Empty log with a pick-up: the pick-up's zone. Nothing at all: the zone you're standing in.
# In a city with nothing: no plan yet.
exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QuestRouteDB.planEnabled = true
  local function spot(ui, x, y) local c, wx, wy = QR.ToWorld(ui, x / 100, y / 100); return { uiMap = ui, zx = x, zy = y, cont = c, x = wx, y = wy } end
  local function at(ui) local p = { mapID = ui }; p.cont, p.x, p.y = QR.ToWorld(ui, 0.5, 0.5); return p end
  local pickup = { q = { id = 301, title = 'A Threat Within', bucket = 'pickup' }, spot = spot(1411, 44, 50), value = 1 }
  local function try(label, items, ui)
    QuestRouteCharDB.plan = nil
    local st = { player = at(ui), level = 1 }
    QR.PlanSplit(items, st)
    tl(label .. ': ' .. (st.plan and ('Questing in ' .. st.plan.name .. ', ' .. st.plan.quests .. ' quests, ' ..
      ((st.plan.pickups or {})[st.plan.uiMap] or 0) .. ' to pick up, chosen ' .. tostring(st.plan.chosen or false)) or 'no plan'))
    return st
  end
  try('empty log, one pick-up', { pickup }, 1411)
  try('empty log, pick-up in another zone', { pickup }, 1413)
  try('nothing at all, in a zone', {}, 1413)
  try('nothing at all, in a city', {}, 1454)
  -- the same empty zone again: kept as it is, not reset every refresh
  QuestRouteCharDB.plan = nil
  local st = { player = at(1413), level = 1 }
  QR.PlanSplit({}, st)
  QuestRouteCharDB.plan.kept = { zone = 1411, at = time() }
  QR.PlanSplit({}, st)
  tl('refresh in the same empty zone keeps the plan: ' .. tostring(QuestRouteCharDB.plan.kept ~= nil))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
