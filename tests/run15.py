exec(open("run6.py").read().split('sc = sys.argv[1]')[0])
rt.execute("""
  LOG = {}
  local ok, err = pcall(function()
    SlashCmdList.QUESTROUTE("full")
    QuestRouteCore.Refresh()
  end)
  LOG[#LOG+1] = 'open+refresh ok: ' .. tostring(ok) .. ' ' .. tostring(err)
  local main = QuestRouteFrame
  LOG[#LOG+1] = 'main shown: ' .. tostring(main and main.shown)
  -- count shown rows and cards in the main view
  local function count()
    local rows, cards, stops, more = 0, 0, 0, false
    for _, f in ipairs(ALL_FRAMES) do
      if f.shown and f.kind == 'Button' and f.text and f.text.text then
        rows = rows + 1
        local t = f.text.text
        if f.badgeText and f.badgeText.shown then stops = stops + 1 end
        if type(t) == 'string' and t:find('more stop') then more = t end
      end
    end
    return rows, stops, more
  end
  local r, s, m = count()
  LOG[#LOG+1] = 'rows shown: ' .. r .. ' | numbered stops shown: ' .. s .. ' | fold row: ' .. tostring(m)
  QuestRouteDB.routeAll = true; QuestRouteCore.Relayout()
  r, s, m = count()
  LOG[#LOG+1] = 'route expanded: numbered stops shown ' .. s .. ' | stops in route ' .. #QuestRouteCore.last.route.stops
  QuestRouteDB.routeAll = false
  local before = select(1, count())
  QuestRouteCore.ToggleCard('route'); local after = select(1, count())
  LOG[#LOG+1] = 'fold route card: rows ' .. before .. ' -> ' .. after .. ' | saved collapsed: ' .. tostring(QuestRouteDB.cards.route)
  QuestRouteCore.ToggleCard('route')
  local ok2, err2 = pcall(function() SlashCmdList.QUESTROUTE("compact"); QuestRouteCore.Refresh() end)
  LOG[#LOG+1] = 'compact ok: ' .. tostring(ok2) .. ' ' .. tostring(err2)
  -- every kind the renderer used
  local kinds = {}
  for _, row in ipairs(QuestRouteCore.last.rows) do kinds[row.kind or 'text'] = (kinds[row.kind or 'text'] or 0) + 1 end
  local ks = {}
  for k, n in pairs(kinds) do ks[#ks+1] = k .. '=' .. n end
  table.sort(ks)
  LOG[#LOG+1] = 'row kinds: ' .. table.concat(ks, ' ')
  QuestRouteCore.SetOpt('fontSize', 'large'); QuestRouteCore.SetOpt('bgAlpha', 70)
  local ok3, err3 = pcall(QuestRouteCore.OnOptionsChanged)
  LOG[#LOG+1] = 'options change ok: ' .. tostring(ok3) .. ' ' .. tostring(err3)
""")
L = G.LOG
print("\n".join(L[i] for i in range(1, len(L) + 1)))
rt.execute("""
  local rows = { {kind='card', key='route', title='Route', summary='6 stops'} }
  for i = 1, 6 do rows[#rows+1] = {kind='stop', num=i, title='Stop '..i, right='100 yd', highlight = i==1, text='stop'} ; rows[#rows+1] = {kind='item', icon='turnin', label='Quest '..i, progress=0.5, text='q'} end
  rows[#rows+1] = {kind='cardend'}
  local view = { rows = {}, cards = {}, parent = CreateFrame('Frame') }
  QuestRouteDB.routeAll = false; QuestRouteDB.cards = {}
  local h = QuestRouteCore.LayoutRows(view, rows, 400, { routeLimit = true })
  local shown, more = 0, nil
  for _, r in ipairs(view.rows) do if r.shown then shown = shown + 1; if tostring(r.text.text):find('more') then more = r.text.text end end end
  LOG2 = 'folded: rows ' .. shown .. ', ' .. tostring(more) .. ', height ' .. h
  QuestRouteDB.routeAll = true
  h = QuestRouteCore.LayoutRows(view, rows, 400, { routeLimit = true })
  shown = 0; local fewer
  for _, r in ipairs(view.rows) do if r.shown then shown = shown + 1; if tostring(r.text.text):find('fewer') then fewer = true end end end
  LOG2 = LOG2 .. ' | expanded: rows ' .. shown .. ', show-fewer row: ' .. tostring(fewer)
""")
print(G.LOG2)
