exec(open("run20.py").read().split('if sc == "route":')[0])
# Steps and Now (Steps.lua), from Sam's Brill (4 Dec): a level 6 Undead arriving at a quest hub with
# five turn-ins, six pick-ups, a "report to" objective and the trainer, in four stops 0-70 yd apart.
# Rebuilt at the Crossroads (the mock knows the Barrens). Steps are people (everything you do with
# them), "Now" is the best next move from where you are, finishes in any order, doesn't flicker,
# and a click makes any step Now.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local M = 1413
  local function at(zx, zy, label)
    local c, x, y = QR.ToWorld(M, zx / 100, zy / 100)
    return { cont = c, x = x, y = y, uiMap = M, zx = zx, zy = zy, label = label }
  end
  local function item(id, title, bucket, npc, sp, extra)
    local it = { q = { id = id, title = title, bucket = bucket, npc = npc, level = 6, color = 'yellow', objectives = {},
      pickup = bucket == 'pickup' or nil, complete = bucket == 'turnin' or nil }, spot = sp, value = 1 }
    for k, v in pairs(extra or {}) do it.q[k] = v end
    return it
  end
  -- people of the Crossroads (10-65 yd apart; the mock's Barrens is about 43 yd per map percent)
  local johaan, holland, zygand = at(52.0, 30.0, 'Apothecary Johaan'), at(52.1, 30.2, 'Junior Apothecary Holland'), at(53.5, 30.1, 'Executor Zygand')
  local eleanor, renee, dillinger, shari = at(51.8, 29.7, 'Eleanor Shackleton'), at(52.3, 29.5, 'Innkeeper Renee'), at(51.6, 30.4, 'Deathguard Dillinger'), at(52.5, 30.6, 'Shari Stilwell')
  local report = item(9, 'Continue Your Training', 'active', nil, shari, { objectives = { { text = 'Report to Shari Stilwell in Brill', finished = false } } })
  local stop1 = { cont = johaan.cont, x = johaan.x, y = johaan.y, uiMap = M, zx = 52.0, zy = 30.0, value = 5, n = 1, items = {
    item(1, 'Fields of Grief', 'turnin', 'Apothecary Johaan', johaan), item(2, 'The Adventurer', 'turnin', 'Eleanor Shackleton', eleanor),
    item(3, "Gordo's Task", 'turnin', 'Junior Apothecary Holland', holland), item(4, 'Vital Intelligence', 'turnin', 'Executor Zygand', zygand),
    item(5, "A Rogue's Deal", 'turnin', 'Innkeeper Renee', renee), item(6, 'At War With The Scarlet Crusade', 'pickup', 'Executor Zygand', zygand),
    item(7, 'A New Plague', 'pickup', 'Apothecary Johaan', johaan), item(8, 'A Putrid Task', 'pickup', 'Deathguard Dillinger', dillinger), report } }
  local proj = item(9, 'Continue Your Training', 'turnin', 'Shari Stilwell', shari, { projected = true })
  proj.parent = report
  local stop2 = { cont = shari.cont, x = shari.x, y = shari.y, uiMap = M, zx = 52.5, zy = 30.6, value = 1, n = 1, items = { proj }, ding = 7 }
  local stop3 = { kind = 'trainer', label = 'Shari Stilwell', why = 'new spells at level 7', afterDing = true, cont = shari.cont, x = shari.x, y = shari.y, uiMap = M, zx = 52.5, zy = 30.6, items = {}, value = 2, n = 1 }
  local far = at(44.8, 24.1, 'The Forgotten Pools')
  local stop4 = { cont = far.cont, x = far.x, y = far.y, uiMap = M, zx = 44.8, zy = 24.1, value = 1, n = 1, items = { item(10, 'Plainstrider Menace', 'active', nil, far) } }
  local r = { stops = { stop1, stop2, stop3, stop4 } }
  tl('merged: ' .. tostring(QR.MergeNearbyStops(r)) .. ', stops left: ' .. #r.stops .. ', place: ' .. tostring(QR.PlaceName(r.stops[1])))
  tl('place summary: ' .. QR.PlaceSummary(r.stops[1]))
  local function show(label, p)
    local steps = QR.BuildSteps(r.stops[1], p)
    local now = QR.PickNow(steps, p)
    local names = {}
    for k, s in ipairs(steps) do names[#names + 1] = k .. ' ' .. s.name end
    tl(label .. ': Now = ' .. (now and now.name or '-') .. ' (' .. (now and QR.StepActions(now) or '') .. ')')
    tl('   steps: ' .. table.concat(names, ' | '))
    return steps, now
  end
  local p = at(51.95, 29.95) -- next to Johaan
  local steps, now = show('arrived by Johaan', p)
  -- the trainer comes last (new spells at 7), Shari's turn-in after her report
  -- finishing Eleanor out of order: Johaan stays Now
  for k, it in ipairs(r.stops[1].items) do if it.q.id == 2 then table.remove(r.stops[1].items, k) break end end
  show('Eleanor done out of order', p)
  -- walking a few yards about doesn't flicker
  show('a few yards away', at(52.05, 30.05))
  -- standing next to Zygand (and away from Johaan): you've gone for him
  show('next to Zygand', at(53.5, 30.1))
  -- a click makes Dillinger Now, wherever you stand
  QR.Refresh, QR.RequestRefresh = function() end, nil
  local dk
  for _, s in ipairs(QR.BuildSteps(r.stops[1], p)) do if s.name == 'Deathguard Dillinger' then dk = s.key end end
  QR.ChooseStep(dk)
  show('clicked Dillinger', at(53.5, 30.1))
  QR.nowState = {}
  -- a quest with no known spot: a step without a pin, after everything you can walk to
  table.insert(r.stops[1].items, item(11, 'Missing Data', 'active', nil, nil))
  local s2 = show('with a quest of unknown spot', p)
  tl('   last step kind: ' .. s2[#s2].kind)
  -- the route card: arriving from afar, then there
  QR.nowState = {}
  for k = #r.stops[1].items, 1, -1 do if r.stops[1].items[k].q.id == 11 then table.remove(r.stops[1].items, k) end end
  local st = QR.Gather()
  local function card(label, p, rest)
    QR.nowState = {}
    st.player = p
    r.steps = QR.BuildSteps(r.stops[1], p); r.now = QR.PickNow(r.steps, p)
    r.buckets = setmetatable({}, { __index = function() return {} end }); r.outOfWay = {}; r.elsewhere = {}; r.otherZones = {}
    QR.showRestOfPlace = rest or false
    local rows = QR.Render(st, r, { hearthStatus = {} }, { level = 'low', advice = 'Keep questing', reasons = {} }, {}, true, { entries = {} })
    tl(label .. ':')
    local on = false
    for _, row in ipairs(rows) do
      if row.kind == 'card' and row.title then on = tostring(row.title):find('Quest route') ~= nil end
      if on and row.kind ~= 'card' and row.kind ~= 'cardend' and row.kind ~= 'gap' then
        local t = QR.StripColors(row.title or row.text or ''):gsub('^%s+', '')
        if t ~= '' and not t:find('^Questing in') then tl('   | ' .. t) end
      end
    end
  end
  r.stops[1].travel = { mode = 'walk', time = 70 }; r.stops[1].leg = 300
  card('card, arriving', at(45.0, 30.0))
  card('card, there', at(51.95, 29.95))
  card('card, there, the rest open', at(51.95, 29.95), true)
  QR.showRestOfPlace = false
  -- a person with two spawns: the nearest one, never the middle
  local a, b = at(52.0, 30.0), at(54.0, 30.0)
  local near = QR.PickNearest({ a, b }, at(52.1, 30.0))
  tl(string.format('two spawns: nearest %.1f, %.1f (the average would be 53.0)', near.zx, near.zy))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
