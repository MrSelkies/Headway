exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.Compute()
  SlashCmdList.QUESTROUTE("full")
  QR.Refresh()
  -- XP bar
  for _, r in ipairs(QR.last.rows) do
    if r.kind == 'xp' then tl(string.format('xp row: at %.0f%%, route adds %.0f%% of a level', r.pct * 100, r.proj * 100)) end
  end
  -- focus view: count what's drawn in the route card
  local function drawn()
    local stopsBig, briefs, details = 0, 0, 0
    for _, f in ipairs(ALL_FRAMES) do
      if f.shown and f.stop then
        if tostring(f.text.text):find('\\n') then briefs = briefs + 1 else stopsBig = stopsBig + 1 end
      end
    end
    return stopsBig, briefs
  end
  local full, brief = drawn()
  tl('focus view: stops in full ' .. full .. ', one-line stops ' .. brief)
  -- open stop 2
  local s2 = QR.last.route.stops[2]
  QR.focusOpen[s2.sig] = true; QR.Relayout()
  full, brief = drawn()
  tl('after opening stop 2: in full ' .. full .. ', one-line ' .. brief)
  QR.focusOpen = {}
  QR.SetOpt('focusView', false); QR.Relayout(); full, brief = drawn()
  tl('focus view off: in full ' .. full .. ', one-line ' .. brief)
  QR.SetOpt('focusView', true)

  -- toasts
  local shown = {}
  QR.ShowToast = function(title, sub) shown[#shown+1] = QR.StripColors(title) .. ' | ' .. sub end
  local first = QR.last.route.stops[1]
  local names = {}
  for _, it in ipairs(first.items) do names[#names+1] = it.q.bucket .. ':' .. it.q.title end
  tl('next stop: ' .. (first.kind or table.concat(names, ', ')))
  -- skip it: no toast
  QR.SkipStop(first)
  tl('after skipping it: toasts ' .. #shown)
  QR.UnskipAll()
  -- now do the work of the next quest stop for real
  local stop
  for _, s in ipairs(QR.last.route.stops) do if not s.kind then stop = s break end end
  while QR.last.route.stops[1] ~= stop and QR.last.route.stops[1].kind do QR.SkipStop(QR.last.route.stops[1]) end
  stop = QR.last.route.stops[1]
  local ids = {}
  for _, it in ipairs(stop.items) do ids[it.q.id] = it.q.bucket end
  QR.sessionXP = (QR.sessionXP or 0) + 1450
  for i, entry in ipairs(LOG) do
    if type(entry) == 'table' and entry[4] and ids[entry[4]] then
      if ids[entry[4]] == 'turnin' then QR.NoteTurnIn(entry[4]); table.remove(LOG, i) else entry[5] = true end
    end
  end
  QR.ClearCache(); QR.Refresh()
  tl('after finishing it: ' .. (shown[1] or 'no toast'))
  local done
  for _, r in ipairs(QR.last.rows) do if r.kind == 'card' and r.key == 'route' then done = r.summary .. ' | progress ' .. tostring(r.progress) end end
  tl('route card: ' .. tostring(done))
  QR.OnLevelUp(19)
  tl('level up: ' .. shown[#shown])
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
L = G.TL
print("\n".join(L[i] for i in range(1, len(L) + 1)))
