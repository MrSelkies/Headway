exec(open("run20.py").read().split('if sc == "route":')[0])
# Where NPCs really stand (Learn.lua): talking to an NPC more than 30 yd from where Questie puts
# them (or that Questie has nowhere) keeps where you are, and that spot is used from then on;
# talking to them where Questie has them forgets it again.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local N = { [9301] = { name = 'Misplaced Mage', spawns = { [17] = { { 50, 50 } } } }, [9302] = { name = 'Nowhere Man' } }
  local ng = LibQuestieDB.Npc.Get
  LibQuestieDB.Npc.Get = function(id, k) if N[id] then return N[id][k] end return ng(id, k) end
  local function here(zx, zy) local c, x, y = QR.ToWorld(1413, zx / 100, zy / 100); return { cont = c, x = x, y = y, uiMap = 1413, zx = zx, zy = zy } end
  local function where(id)
    local pts = {}
    QR.AddNpcPoints(pts, id, 'npc', {})
    pts = QR.Finalize(pts)
    return pts[1] and string.format('%.1f, %.1f', pts[1].zx, pts[1].zy) or 'nowhere'
  end
  tl('Questie: misplaced mage at ' .. where(9301))
  tl('talked to him 10 yd away: kept? ' .. tostring(QR.CheckNpcSpot(9301, here(50.2, 50.0))) .. ', now at ' .. where(9301))
  tl('talked to him 2% east (~80 yd): kept? ' .. tostring(QR.CheckNpcSpot(9301, here(52.0, 50.0))) .. ', now at ' .. where(9301))
  tl('nowhere man in Questie: ' .. where(9302))
  tl('talked to him: kept? ' .. tostring(QR.CheckNpcSpot(9302, here(40.0, 40.0))) .. ', now at ' .. where(9302))
  tl('talked to the mage where Questie has him: kept? ' .. tostring(QR.CheckNpcSpot(9301, here(50.0, 50.0))) .. ', now at ' .. where(9301))
  LibQuestieDB.Npc.Get = ng
  QuestRouteDB.npcSpots = nil
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
