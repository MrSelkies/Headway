exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute(open('legacymock.lua').read())
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  InCombatLockdown = function() return false end
  PLAYER_MAP, PLAYER_POS = 1411, { 0.40, 0.30 }
  QR.LegacyDirty()
  local L = QR.LegacyData()
  local parts = {}
  for _, c in ipairs(L.explore.byCont) do parts[#parts+1] = c.name .. ' ' .. c.done .. '/' .. c.total end
  tl('explorer: ' .. L.explore.done .. '/' .. L.explore.total .. ' zones (' .. table.concat(parts, ', ') .. ')')
  tl('Durotar left: ' .. L.explore.zones['durotar'].left .. ', Barrens left: ' .. L.explore.zones['the barrens'].left)
  tl('spelunker: Deadmines -> ' .. tostring(QR.SpelunkerNeed('The Deadmines')) .. ', Wailing Caverns -> ' .. tostring(QR.SpelunkerNeed('Wailing Caverns')) .. ', Ragefire -> ' .. tostring(QR.SpelunkerNeed('Ragefire Chasm')) .. ', Gnomeregan -> ' .. tostring(QR.SpelunkerNeed('Gnomeregan')))
  tl('class point at 25: ' .. tostring(QR.LegacyLevelPoint(25)) .. ', at 20: ' .. tostring(QR.LegacyLevelPoint(20)))
  local function route(label)
    QR.ClearRouteCache(); QR.last = QR.Compute()
    local r = QR.last.route
    local t = {}
    for i, s in ipairs(r.stops) do if i <= 6 then t[#t+1] = (s.kind == 'explore' and ('explore ' .. s.label) or (s.kind or (s.items[1] and s.items[1].q.title) or '?')) end end
    tl(label .. ': ' .. #r.stops .. ' stops: ' .. table.concat(t, ' > ') .. (#r.stops > 6 and ' ...' or ''))
    for _, row in ipairs(QR.last.rows) do
      local tx = QR.StripColors(row.text or row.title or '')
      if row.kind == 'card' and (row.key == 'route' or row.key == 'legacy' or row.key == 'questroute') then tl('   card ' .. row.key .. ': ' .. tostring(row.title) .. ' | ' .. tostring(row.summary)) end
      if tx:find('reveals') or tx:find('Legacy leveling') or tx:find('Explorer') or tx:find('Explore while') or tx:find('subzone') or tx:find('Spelunker') or tx:find('Novice') or tx:find('After this') then tl('   row: ' .. tx .. (row.onClick and ' [click]' or '')) end
    end
    return QR.last
  end
  SlashCmdList.QUESTROUTE('full')
  route('standard in Durotar')
  QR.ShowSessionPicker(QR.last)
  for _, f in ipairs(ALL_FRAMES) do if f.shown and f.title and f.desc and rawget(f, 'chips') then tl('   picker: ' .. QR.StripColors(f.title.text) .. ' - ' .. f.desc.text .. ' | ' .. tostring(f.stats.text)) end end
  for _, f in ipairs(ALL_FRAMES) do if f.shown and f.title and f.desc and rawget(f, 'chips') and f.title.text:find('Explore') then f.scripts.OnClick(f) end end
  tl('   after clicking the Explore card: style ' .. QR.Opt('routeStyle'))
  QR.SetRouteStyle('efficient', nil, true)
  QR.SetRouteStyle('explore', nil, true)
  route('explore in Durotar')
  -- walk into Drygulch Ravine: learned and counted at once
  GetSubZoneText = function() return 'Drygulch Ravine' end
  PLAYER_POS = { 0.53, 0.25 }
  for _, f in ipairs(ALL_FRAMES) do local ev = rawget(f, 'evts'); if ev and ev.ZONE_CHANGED and f.scripts.OnEvent then f.scripts.OnEvent(f, 'ZONE_CHANGED') end end
  tl('learned Drygulch Ravine at: ' .. tostring(QuestRouteDB.subzoneSeen and QuestRouteDB.subzoneSeen.durotar and QuestRouteDB.subzoneSeen.durotar['drygulch ravine'] and (QuestRouteDB.subzoneSeen.durotar['drygulch ravine'].x .. ',' .. QuestRouteDB.subzoneSeen.durotar['drygulch ravine'].y)))
  route('explore after Drygulch')
  -- back to questing, with explore while questing on, standing in the Barrens
  QR.SetRouteStyle('efficient', nil, true)
  PLAYER_MAP, PLAYER_POS = 1413, { 0.52, 0.31 }
  QR.SetExploreOnTheWay(true)
  route('standard in the Barrens, explore on the way')
  QR.SetExploreOnTheWay(false)
  local std = route('standard in the Barrens, off')
  QR.SetRouteStyle('legacy', nil, true)
  local lg = route('LEGACY leveling in the Barrens')
  for _, s in ipairs(lg.route.stops) do for _, it in ipairs(s.items or {}) do if it.q.legacySub then tl('   bonus: ' .. it.q.title .. ' -> ' .. it.q.legacySub) end end end
  for _, x in ipairs(lg.dungeons or {}) do tl('   dungeon ' .. x.name .. ': score ' .. string.format('%.1f', x.score or 0) .. ' spelunker ' .. tostring(x.spelunker)) end
  QR.SetRouteStyle('efficient', nil, true)
  for _, x in ipairs(QR.Compute().dungeons or {}) do tl('   (standard) dungeon ' .. x.name .. ': score ' .. string.format('%.1f', x.score or 0)) end
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
