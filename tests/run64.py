exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local function at(z, s) local l = QuestRouteDB.subzoneSeen and QuestRouteDB.subzoneSeen[z] and QuestRouteDB.subzoneSeen[z][s]
    return l and string.format('%.1f,%.1f n=%d', l.x, l.y, l.n) or 'none' end
  -- no Wayfaring installed: nothing happens and the flag stays unset, so a later install still imports
  WayfaringDB = nil
  tl('without Wayfaring: ' .. QR.ImportWayfaringSpots() .. ' imported, flag ' .. tostring(QuestRouteDB.wayfaringImported))
  QuestRouteDB.subzoneSeen = { durotar = { ['drygulch ravine'] = { x = 40, y = 50, n = 2 } } }
  WayfaringDB = { locs = {
    durotar = { ['drygulch ravine'] = { x = 0.1, y = 0.2, n = 9 }, ['razor hill'] = { x = 0.5, y = 0.4, n = 12 }, ['echo isles'] = { x = 0.9, y = 0.9, n = 2 } },
    mulgore = { ['red cloud mesa'] = { x = 0.3, y = 0.6, n = 3 }, ['bad'] = { x = 5, y = 0.5, n = 9 } },
  } }
  tl('imported: ' .. QR.ImportWayfaringSpots())
  tl('drygulch (already learned, kept): ' .. at('durotar', 'drygulch ravine'))
  tl('razor hill: ' .. at('durotar', 'razor hill'))
  tl('echo isles (2 visits, skipped): ' .. at('durotar', 'echo isles'))
  tl('red cloud mesa: ' .. at('mulgore', 'red cloud mesa'))
  tl('out of range (skipped): ' .. at('mulgore', 'bad'))
  tl('flag: ' .. tostring(QuestRouteDB.wayfaringImported))
  WayfaringDB.locs.durotar['new place'] = { x = 0.2, y = 0.2, n = 5 }
  tl('second run imports: ' .. QR.ImportWayfaringSpots() .. ', new place ' .. at('durotar', 'new place'))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
