exec(open("run6.py").read().split('sc = sys.argv[1]')[0])
import sys
sc = sys.argv[1] if len(sys.argv) > 1 else "all"
rt.execute("""
  -- extra Kalimdor zones, laid out roughly like the real map around the Barrens
  MAPS[1412] = { cont = 1, ox = -800, oy = 4200, w = 2400, h = 2800, name = "Mulgore", area = 215 }
  MAPS[1443] = { cont = 1, ox = -3600, oy = 3800, w = 2800, h = 3200, name = "Desolace", area = 405 }
  MAPS[1441] = { cont = 1, ox = 2400, oy = 9000, w = 3200, h = 2000, name = "Thousand Needles", area = 400 }
  MAPS[1445] = { cont = 1, ox = 5800, oy = 6000, w = 3000, h = 3500, name = "Dustwallow Marsh", area = 15 }
  -- continent map and "which zone is at this spot", like the game's
  local cont1414 = { cont = 1, ox = -4000, oy = -1000, w = 14000, h = 13000, name = "Kalimdor" }
  C_Map.GetMapPosFromWorldPos = function(cont, world, map)
    local m = (map == 1414) and cont1414 or MAPS[map]
    if not m then return nil end
    return map, { x = (world.x - m.ox) / m.w, y = (world.y - m.oy) / m.h }
  end
  C_Map.GetMapInfoAtPosition = function(map, x, y)
    local wx, wy = cont1414.ox + x * cont1414.w, cont1414.oy + y * cont1414.h
    local best, area
    for id, m in pairs(MAPS) do
      if m.cont == 1 and wx >= m.ox and wx <= m.ox + m.w and wy >= m.oy and wy <= m.oy + m.h and (not area or m.w * m.h < area) then
        best, area = id, m.w * m.h
      end
    end
    return best and { mapID = best } or nil
  end
  QuestRouteCore.ClearZoneGraph()
  function W(map, x, y) local c, px, py = QuestRouteCore.ToWorld(map, x / 100, y / 100); return { cont = c, x = px, y = py, uiMap = map, zx = x, zy = y } end
""")
QR = G.QuestRouteCore
def lua(s): return rt.execute(s)
if sc in ("dist", "all"):
    print(lua("""
      local tn, dw = W(1441, 80, 25), W(1445, 30, 70)
      local tb, des = W(1456, 50, 50), W(1443, 70, 37)
      return string.format('Thousand Needles -> Dustwallow: straight %d yd, walking %d yd | Thunder Bluff -> Desolace: straight %d yd, walking %d yd | same zone unchanged: %s',
        QuestRouteCore.StraightDist(tn, dw), QuestRouteCore.Dist(tn, dw), QuestRouteCore.StraightDist(tb, des), QuestRouteCore.Dist(tb, des),
        tostring(math.abs(QuestRouteCore.Dist(W(1413,40,40), W(1413,50,50)) - QuestRouteCore.StraightDist(W(1413,40,40), W(1413,50,50))) < 0.01))
    """))
    print(lua("""
      QuestRouteDB.zoneLinks = nil; QuestRouteCore.ClearZoneGraph()
      local a, b = W(1413, 40, 40), W(1442, 50, 50)
      local before = QuestRouteCore.Dist(a, b)
      QuestRouteCore.LearnZoneLink(1413, 1442, W(1413, 30, 42))
      local after = QuestRouteCore.Dist(a, b)
      QuestRouteDB.zoneLinks = nil; QuestRouteCore.ClearZoneGraph()
      return string.format('Barrens -> Stonetalon with the seed pass: %d yd; after walking through a closer pass: %d yd', before, after)
    """))
if sc in ("fly", "all"):
    print(lua("""
      local db = QuestRouteCharDB
      db.taxi = {
        ["Crossroads"] = W(1413, 51.5, 30.5), ["Thunder Bluff"] = W(1456, 47, 50),
        ["Sun Rock Retreat"] = W(1442, 45, 60),
      }
      -- the old Thunder Bluff entry has no zone saved: only world coordinates
      db.taxi["Thunder Bluff"].uiMap = nil
      PLAYER_MAP, PLAYER_POS = 1413, { 0.52, 0.31 }
      local st = QuestRouteCore.Gather()
      local stops = { { cont = 1, x = W(1443, 70, 37).x, y = W(1443, 70, 37).y, uiMap = 1443, zx = 70, zy = 37, items = {}, kind = 'trainer' } }
      local hs = QuestRouteCore.HearthStatus; QuestRouteCore.HearthStatus = function() return { have = false } end
      QuestRouteCore.AdviseLegs(stops, st)
      QuestRouteCore.HearthStatus = hs
      local t = stops[1].travel
      return 'Crossroads -> Desolace: ' .. t.mode .. ' ' .. tostring(t.from) .. ' > ' .. tostring(t.to) .. ', then ' .. math.floor(t.after or 0) .. ' yd'
    """))
if sc in ("hearth", "all"):
    print(lua("""
      local hearth = W(1454, 54, 68)
      local org = { cont = hearth.cont, x = hearth.x + 60, y = hearth.y, uiMap = 1454, zx = 56, zy = 68, items = { { q = { title = 'The Swarm Grows', bucket = 'turnin' }, value = 50 } }, value = 50 }
      local far = W(1413, 50, 80); far.items, far.value = {}, 10
      local r = { stops = { W(1413, 50, 30), far }, outOfWay = { org } }
      r.stops[1].items = {}; r.stops[2].travel = { mode = 'hearth' }
      local moved = QuestRouteCore.FoldHearthStops(r, { hearth = hearth })
      local names = {}
      for i, s in ipairs(r.stops) do names[i] = (s == org) and 'ORG TURN-IN' or ('stop' .. i) end
      local r2 = { stops = { W(1413, 50, 30) }, outOfWay = { org } }
      r2.stops[1].items = {}
      local moved2 = QuestRouteCore.FoldHearthStops(r2, { hearth = hearth })
      return 'route hearths: moved=' .. tostring(moved) .. ' order: ' .. table.concat(names, ', ') .. ' | out of the way left: ' .. #r.outOfWay ..
        ' || route does not hearth: moved=' .. tostring(moved2)
    """))
if sc in ("log", "all"):
    print(lua("""
      local quests = {}
      for i = 1, 39 do quests[i] = { id = 5000 + i, title = 'Q' .. i, objectives = {}, level = 18, color = 'yellow' } end
      local function P(n) local t = {} for i = 1, n do t[i] = { q = { title = 'pick' .. i, bucket = 'pickup' } } end return t end
      local route = { stops = {
        { items = P(1) },                                        -- 40/40
        { items = { { q = { bucket = 'turnin' } } } },           -- 39
        { items = P(3) },                                        -- 42 -> over by 2 at stop 3
      }, buckets = {} }
      local st = { quests = quests, level = 18 }
      local GetMax = C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept
      C_QuestLog = C_QuestLog or {}; C_QuestLog.GetMaxNumQuestsCanAccept = function() return 40 end
      local a = QuestRouteCore.AbandonAnalysis(st, route, {})
      local rows = {}
      QuestRouteCore.RenderAbandon(rows, a)
      local text = {}
      for _, r in ipairs(rows) do if r.kind == 'note' then text[#text+1] = QuestRouteCore.StripColors(r.text) end
        if r.kind == 'card' then text[#text+1] = 'card accent=' .. tostring(r.accent) end end
      route.stops[3].items = P(1)
      local b = QuestRouteCore.AbandonAnalysis(st, route, {})
      return table.concat(text, ' | ') .. ' || with only 1 pick-up there: overflow=' .. tostring(b.overflow)
    """))
