exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  -- townsfolk: an inn in Ratchet, flight masters at the Crossroads (known) and Camp Taurajo (not known)
  local npcGet2 = LibQuestieDB.Npc.Get
  local more = {
    [410] = { name = "Innkeeper Wiley", spawns = { [17] = { { 62.0, 39.0 } } }, friendlyToFaction = "AH" },
    [411] = { name = "Omusa Thunderhorn", spawns = { [17] = { { 46.5, 78.5 } } }, friendlyToFaction = "H" },
    [412] = { name = "Devrak", spawns = { [17] = { { 51.5, 30.3 } } }, friendlyToFaction = "H" },
  }
  LibQuestieDB.Npc.Get = function(id, key) if more[id] then return more[id][key] end return npcGet2(id, key) end
  Questie.db.char.townsfolk["Innkeeper"] = { 410 }
  Questie.db.char.townsfolk["Flight Master"] = { 411, 412 }
  local c1, x1, y1 = QuestRouteCore.ToWorld(1413, 0.515, 0.303)
  QuestRouteCharDB.taxi = { ["Crossroads, The Barrens"] = { cont = c1, x = x1, y = y1, uiMap = 1413, zx = 51.5, zy = 30.3 } }
  -- bags: a usable quest item for Egg Hunt (#18)
  C_Container = C_Container or {}
  C_Container.GetContainerNumSlots = function(b) return b == 0 and 2 or 0 end
  C_Container.GetContainerItemID = function(b, s) if b == 0 and s == 1 then return 5000 elseif b == 0 and s == 2 then return 5001 end end
  C_Container.GetContainerItemQuestInfo = function(b, s) if s == 1 then return { isQuestItem = true, questID = 18 } end return { isQuestItem = false } end
  GetItemSpell = function(id) if id == 5000 then return "Use", 1234 end end
  GetItemInfo = function(id) if id == 5000 then return "Silithid Egg Collector" end end
  GetItemIcon = function(id) return 134400 end
  QuestRouteCore.ClearCache()
""")
QR.Compute(); res = QR.Compute()
print("hearth in the Barrens: suggestion", "yes" if res.route.hearthTip else "no")
rt.execute("""
  -- hearth in Orgrimmar while questing in the Barrens: a suggestion, no change to the route
  local c, x, y = QuestRouteCore.ToWorld(1454, 0.5, 0.5)
  QuestRouteCharDB.hearth = { name = GetBindLocation(), cont = c, x = x, y = y, uiMap = 1454, zx = 50, zy = 50, exact = true }
""")
before = len(QR.Compute().route.stops)
res = QR.Compute()
print("stops before/after the suggestion:", before, len(res.route.stops))
out = show(res.rows).splitlines()
for l in out:
    if "Suggestion:" in l or "New flight path" in l or "Use:" in l: print(l)
st = res.route.stops
for i in range(1, len(st) + 1):
    s = st[i]
    if s.hearthTip: print("hearth tip on stop", i)
    if s.fpTip: print("flight path tip on stop", i, s.fpTip.name)
print("route time:", QR.FormatTime(res.travel.routeTime))
print(rt.eval("""function(res)
  local QR = QuestRouteCore
  local st = QR.Gather()
  local inn = QR.TownsfolkList('Innkeeper', st)[1]
  local out = {}
  for k, s in ipairs(res.route.stops) do
    local d = QR.Dist(s, inn)
    if d and d < 600 then out[#out+1] = k .. ':' .. math.floor(d) end
  end
  local hs = res.travel.hearthStatus
  local proxies = {}
  for j, s in ipairs(res.route.stops) do proxies[j] = setmetatable({}, { __index = s }) end
  local best = ''
  for k = 1, #res.route.stops do
    local t2 = QR.AdviseLegs(proxies, st, { hearth = inn, hearthAfter = k })
    best = best .. k .. '=' .. math.floor((res.travel.routeTime - t2.routeTime) / 60) .. ' '
  end
  return 'stops near the inn: ' .. table.concat(out, ' ') .. ' | have hearth: ' .. tostring(hs.have) .. ' | current hearth known: ' .. tostring(res.travel.hearth ~= nil) .. ' | minutes saved if set after stop k: ' .. best
end""")(res))
print(rt.eval("""function()
  local QR = QuestRouteCore
  local st = QR.Gather()
  local function S(map, x, y, title) local c, wx, wy = QR.ToWorld(map, x / 100, y / 100)
    return { cont = c, x = wx, y = wy, uiMap = map, zx = x, zy = y, items = { { q = { title = title, bucket = 'turnin' }, value = 1 } }, value = 1 } end
  -- work by Ratchet, run far north to Mor'shan, then come back to Ratchet twice
  local org = S(1454, 50, 50, 'x')
  QuestRouteCharDB.hearth = { name = GetBindLocation(), cont = org.cont, x = org.x, y = org.y, uiMap = 1454, zx = 50, zy = 50, exact = true }
  local r = { stops = { S(1413, 62, 40, 'A'), S(1413, 48, 6, 'far north'), S(1413, 47, 8, 'far north 2'), S(1413, 63, 38, 'back at Ratchet'), S(1413, 64, 45, 'near Ratchet') } }
  local tinfo = QR.AdviseLegs(r.stops, st)
  QR.HearthTip(r, st, tinfo)
  local h = r.hearthTip
  if not h then return 'no suggestion' end
  local out = 'suggestion: set hearth in ' .. tostring(h.zone) .. ' with ' .. h.inn.name .. ', near stop ' .. tostring(h.stop)
  -- with the hearth already in that zone, no suggestion
  QuestRouteCharDB.hearth = { name = GetBindLocation(), cont = h.inn.cont, x = h.inn.x, y = h.inn.y, uiMap = h.inn.uiMap, zx = h.inn.zx, zy = h.inn.zy, exact = true }
  tinfo = QR.AdviseLegs(r.stops, st)
  QR.HearthTip(r, st, tinfo)
  return out .. ' | hearth set there: ' .. (r.hearthTip and 'still suggested' or 'no suggestion')
end""")())
print(rt.eval("""function()
  local QR = QuestRouteCore
  local st = QR.Gather()
  local function S(map, x, y) local c, wx, wy = QR.ToWorld(map, x / 100, y / 100)
    return { cont = c, x = wx, y = wy, uiMap = map, zx = x, zy = y, items = { { q = { title = 't', bucket = 'turnin' }, value = 1 } }, value = 1 } end
  local stops = { S(1413, 62, 40), S(1413, 48, 6), S(1413, 47, 8), S(1413, 63, 38), S(1413, 64, 45) }
  local t1 = QR.AdviseLegs(stops, st)
  local modes = {}
  for i, s in ipairs(stops) do modes[i] = (s.travel and s.travel.mode or '-') .. ':' .. math.floor(s.travel and s.travel.time or 0) end
  local inn = QR.TownsfolkList('Innkeeper', st)[1]
  local hs = QR.HearthStatus()
  local proxies = {}
  for j, s in ipairs(stops) do proxies[j] = setmetatable({}, { __index = s }) end
  local t2 = QR.AdviseLegs(proxies, st, { hearth = inn, hearthAfter = 1 })
  local m2 = {}
  for i, s in ipairs(proxies) do m2[i] = (rawget(s, 'travel') and s.travel.mode or '-') .. ':' .. math.floor(s.travel and s.travel.time or 0) end
  return 'now: ' .. table.concat(modes, ' ') .. ' (' .. math.floor(t1.routeTime) .. 's) | inn after 1: ' .. table.concat(m2, ' ') .. ' (' .. math.floor(t2.routeTime) .. 's) | hearth have/ready/rem ' .. tostring(hs.have) .. '/' .. tostring(hs.ready) .. '/' .. tostring(hs.remaining) .. ' speed ' .. QR.TravelSpeed(st.level)
end""")())
# Same zone, far away (Sam, 5 Dec: hearth at Valley of Trials while questing from Razor Hill, both
# in Durotar): a hearth across the zone from your quests gets the suggestion; one near them doesn't.
print(rt.eval("""function()
  local QR = QuestRouteCore
  local st = QR.Gather()
  local function S(map, x, y) local c, wx, wy = QR.ToWorld(map, x / 100, y / 100)
    return { cont = c, x = wx, y = wy, uiMap = map, zx = x, zy = y, items = { { q = { title = 't', bucket = 'turnin' }, value = 1 } }, value = 1 } end
  local r = { stops = { S(1413, 62, 40), S(1413, 60, 44), S(1413, 64, 45), S(1413, 61, 36) } }
  local out = {}
  for _, at in ipairs({ { 48, 6, 'far north of the Barrens' }, { 60, 42, 'by the quests' } }) do
    local h = S(1413, at[1], at[2])
    QuestRouteCharDB.hearth = { name = GetBindLocation(), cont = h.cont, x = h.x, y = h.y, uiMap = 1413, zx = at[1], zy = at[2], exact = true }
    local tinfo = QR.AdviseLegs(r.stops, st)
    QR.HearthTip(r, st, tinfo)
    out[#out + 1] = 'hearth ' .. at[3] .. ': ' .. (r.hearthTip and ('suggest ' .. r.hearthTip.inn.name .. (r.hearthTip.stop and (' at stop ' .. r.hearthTip.stop) or '')) or 'no suggestion')
  end
  return table.concat(out, ' | ')
end""")())
