exec(open("run6.py").read().split('sc = sys.argv[1]')[0])
rt.execute("""
  TLOG = {}
  function tlog(s) TLOG[#TLOG+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.Compute(); QR.Compute()
  SlashCmdList.QUESTROUTE("full")
  QR.Refresh()
  local r = QR.last.route
  local n0 = #r.stops
  -- find the main-window stop rows and right-click the first one
  local first
  for _, f in ipairs(ALL_FRAMES) do if f.shown and f.stop and f.stop == r.stops[1] then first = f break end end
  tlog('stop rows carry their stop: ' .. tostring(first ~= nil))
  local s1 = r.stops[1]
  local desc = s1.kind or ((s1.items[1] and s1.items[1].q.title) or '?')
  first.scripts.OnClick(first, 'RightButton'); for _, r in ipairs(QuestRouteDropdown.rows) do if r.shown and r.label.text == 'Skip this stop' then r.scripts.OnClick(r) end end
  local r2 = QR.last.route
  local still = false
  for _, s in ipairs(r2.stops) do
    if s.kind and s.kind == s1.kind then still = true end
    for _, it in ipairs(s.items or {}) do for _, it0 in ipairs(s1.items or {}) do if it.q.id == it0.q.id then still = true end end end
  end
  tlog('right-click skipped "' .. desc .. '": stops ' .. n0 .. ' -> ' .. #r2.stops .. ', gone from route: ' .. tostring(not still) .. ', skipped count ' .. QR.skipped.count)
  local skipRow
  for _, row in ipairs(QR.last.rows) do if row.onClick and row.text:find('Your changes') then skipRow = row end end
  tlog('skipped row: ' .. tostring(skipRow and QR.StripColors(skipRow.text)))
  skipRow.onClick() -- opens Your changes; clicking a change undoes it
  local card = QR.changesCards[1]
  tlog('your changes: ' .. tostring(card and QR.StripColors(rawget(card.title, 'text') or '?')))
  card.scripts.OnClick(card)
  tlog('after bring-back: stops ' .. #QR.last.route.stops .. ', skipped count ' .. QR.skipped.count)

  -- tooltip details for a turn-in stop
  local ts
  local kinds = {}
  for i, s in ipairs(QR.last.route.stops) do
    local b = {}
    for _, it in ipairs(s.items or {}) do b[#b+1] = it.q.bucket .. ':' .. tostring(it.q.xp) end
    kinds[#kinds+1] = i .. '=' .. (s.kind or table.concat(b, ','))
  end
  tlog('route: ' .. table.concat(kinds, '  '))
  for _, s in ipairs(QR.last.route.stops) do
    for _, it in ipairs(s.items or {}) do if it.q.bucket == 'turnin' then ts = ts or s end end
  end
  for _, it in ipairs(ts.items) do if it.q.bucket == 'turnin' then it.q.xp = it.q.xp or 1450 end end
  tlog('turn-in stop xp: ' .. QR.TurninXP(ts))
  local parts = {}
  for _, l in ipairs(QR.StopDetails(ts)) do parts[#parts+1] = l.left and (l.left .. ': ' .. l.right) or l[1] end
  tlog('tooltip: ' .. table.concat(parts, ' | '))
  local okTip = pcall(first.scripts.OnEnter, first)
  tlog('hover on stop row ok: ' .. tostring(okTip))

  -- level-up marker: put the character a little short of the next level
  -- give every turn-in 1450 xp, then stand 2000 xp short of the next level
  local QuestXP = QR.QuestXP
  QR.QuestXP = function(...) return 1450 end
  local xpAt = 4000
  UnitXP = function() return UnitXPMax('player') - math.floor(xpAt / 2) end
  QR.Refresh()
  local dingAt
  for i, s in ipairs(QR.last.route.stops) do if s.ding then dingAt = dingAt or (i .. ' (level ' .. s.ding .. ')') end end
  local noteRow
  for _, row in ipairs(QR.last.rows) do if row.kind == 'note' and row.text:find('Level %d+ around here') then noteRow = QR.StripColors(row.text) end end
  tlog('level-up at stop ' .. tostring(dingAt) .. ' | note: ' .. tostring(noteRow))
  local tr
  for i, s in ipairs(QR.last.route.stops) do if s.afterDing then tr = i .. ': ' .. s.why end end
  tlog('trainer folded in after level-up: ' .. tostring(tr))
  -- trained at 17: level 19 brings new spells, and the trainer (Orgrimmar) is far from that Barrens stop
  QuestRouteCharDB.lastTrained = 17
  QR.Refresh()
  local far, fold
  for i, s in ipairs(QR.last.route.stops) do
    if s.dingTrainFar then far = i end
    if s.afterDing then fold = i end
  end
  local note
  for _, row in ipairs(QR.last.rows) do if row.kind == 'note' and row.text:find('Level %d+ around here') then note = QR.StripColors(row.text) end end
  tlog('trained at 17: folded=' .. tostring(fold) .. ' far-note at stop ' .. tostring(far) .. ' |' .. tostring(note))
  -- move the trainer next to that stop: now it should be folded in right after it
  local ntf = QR.NearestTownsfolk
  QR.NearestTownsfolk = function(kind, st, from)
    if kind == 'Class Trainer' and from then return { name = 'Field Trainer', cont = from.cont, x = from.x + 300, y = from.y, uiMap = from.uiMap, zx = from.zx, zy = from.zy, distance = 300 } end
    return ntf(kind, st, from)
  end
  QR.Refresh()
  for i, s in ipairs(QR.last.route.stops) do
    if s.ding then tlog('level-up stop ' .. i) end
    if s.afterDing then tlog('trainer folded in at stop ' .. i .. ': ' .. s.why) end
  end
  QR.NearestTownsfolk = ntf
  -- skip a quest stop
  local qs
  for i, s in ipairs(QR.last.route.stops) do if not s.kind and s.items[1].q.bucket == 'turnin' then qs = s break end end
  local title = qs.items[1].q.title
  QR.SkipStop(qs)
  local found = false
  for _, s in ipairs(QR.last.route.stops) do for _, it in ipairs(s.items or {}) do if it.q.title == title then found = true end end end
  tlog('skipped quest stop "' .. title .. '": still in route=' .. tostring(found))
  end)
  if not ok then TLOG[#TLOG+1] = 'ERROR: ' .. tostring(e) end
""")
L = G.TLOG
print("\n".join(L[i] for i in range(1, len(L) + 1)))
