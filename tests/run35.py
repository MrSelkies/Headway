exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.Compute()
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  local toasts = {}
  QR.ShowToast = function(t, s) toasts[#toasts+1] = QR.StripColors(t) .. ' | ' .. QR.StripColors(s or '') end
  QR.SetRouteStyle('chill')
  QR.last = QR.Compute()
  tl('chill route: ' .. #QR.last.route.stops .. ' stops')
  local function cards()
    local cs = {}
    for _, f in ipairs(ALL_FRAMES) do if f.shown and f.title and f.desc and f.stats and f.icon and rawget(f, 'chips') then cs[#cs+1] = f end end
    return cs
  end
  QR.ShowSessionPicker(QR.last)
  for _, c in ipairs(cards()) do tl('picker: ' .. QR.StripColors(c.title.text) .. ' - ' .. c.desc.text .. '  ' .. (c.stats.text or '')) end
  local sw = QR.SetWaypoint; QR.SetWaypoint = function() end
  for _, c in ipairs(cards()) do if c.title.text:find('Dungeon Run') then c.scripts.OnClick(c) end end
  tl('after the session card: style ' .. QR.Opt('routeStyle') .. ', chooser shown ' .. tostring(QuestRouteDungeonPicker and QuestRouteDungeonPicker.shown))
  local function chooser()
    local cs = {}
    for _, f in ipairs(ALL_FRAMES) do
      local st = f.stats and QR.StripColors(f.stats.text or '') or ''
      if f.shown and f.title and f.desc and rawget(f, 'chips') and rawget(f, 'chipPool') then cs[#cs+1] = f end
    end
    return cs
  end
  tl('chooser: ' .. QR.StripColors(QuestRouteDungeonPicker.title.text) .. ' / ' .. QuestRouteDungeonPicker.sub.text)
  for _, c in ipairs(chooser()) do
    local tags = {}
    for _, b in ipairs(c.chipPool) do if b.shown then tags[#tags+1] = b.text.text end end
    tl('  [' .. QR.StripColors(c.title.text) .. '] ' .. table.concat(tags, ' | '))
  end
  for _, c in ipairs(chooser()) do if c.title.text:find('Wailing') then c.scripts.OnClick(c) end end
  tl('picked in chooser: style ' .. QR.Opt('routeStyle') .. ', chooser shown ' .. tostring(QuestRouteDungeonPicker.shown) .. ', toast ' .. tostring(toasts[#toasts]))
  QR.SetWaypoint = sw
  QR.last = QR.Compute()
  local r = QR.last.route
  tl('picked Dungeon Run: style ' .. QR.Opt('routeStyle') .. ', ' .. #r.stops .. ' stops: ' ..
    table.concat((function() local t = {} for i, s in ipairs(r.stops) do t[#t+1] = (s.kind or 'quests') .. '@' .. tostring(s.label) end return t end)(), ' > '))
  for _, row in ipairs(QR.last.rows) do
    local t = QR.StripColors(row.text or row.title or '')
    if row.kind == 'card' then tl('card: ' .. tostring(row.title) .. ' | ' .. tostring(row.summary) .. (row.button and (' [button: ' .. row.button.text .. ' - ' .. row.button.tip .. ']') or '')) end
    if t:find('Dungeon Run under way') or t:find('Start a Dungeon Run') or t:find('waiting until') or t:find('Pick up its') or t:find('more stops') then tl('row: ' .. t) end
  end
  -- a preview of Standard while the run is on is a real Standard route
  local prev = QR.PreviewRoute('efficient', 0)
  tl('Standard preview during the run: ' .. prev.stops .. ' stops; style still ' .. QR.Opt('routeStyle'))
  -- in and out
  IsInInstance = function() return true, 'party' end
  GetInstanceInfo = function() return 'Wailing Caverns', 'party' end
  QR.CheckInstance()
  IsInInstance = function() return false, 'none' end
  QR.CheckInstance()
  QR.last = QR.Compute()
  tl('back out: style ' .. QR.Opt('routeStyle') .. ', ' .. #QR.last.route.stops .. ' stops, toast: ' .. tostring(toasts[#toasts]))
  -- from the title bar / options
  local okMenu = QR.SetRouteStyle('dungeon')
  tl('style menu Dungeon Run: opens chooser ' .. tostring(QuestRouteDungeonPicker.shown) .. ', style still ' .. QR.Opt('routeStyle') .. ' (returned ' .. tostring(okMenu) .. ')')
  QuestRouteDungeonPicker:Hide()
  QR.SetRouteStyle('dungeon', QR.last.dungeons[1])
  QR.last = QR.Compute()
  tl('style set with a dungeon: ' .. QR.Opt('routeStyle') .. ', target ' .. tostring(QR.DungeonRun() and QR.DungeonRun().name) .. ', ' .. #QR.last.route.stops .. ' stops')
  for _, row in ipairs(QR.last.rows) do if row.button and row.button.text == 'Switch' then row.button.onClick() end end
  tl('clicked End: style ' .. QR.Opt('routeStyle') .. ', run ' .. tostring(QR.DungeonRun()))
  -- from the Dungeons card
  QR.last = QR.Compute()
  for _, row in ipairs(QR.last.rows) do if row.onClick and QR.StripColors(row.text or ''):find('Start a Dungeon Run') then row.onClick(); break end end
  tl('Dungeons card button: style ' .. QR.Opt('routeStyle') .. ', target ' .. tostring(QR.DungeonRun() and QR.DungeonRun().name))
  QR.SetRouteStyle('group')
  tl('picked Group: style ' .. QR.Opt('routeStyle') .. ', run ' .. tostring(QR.DungeonRun()))
  -- group card in the picker
  QR.ShowSessionPicker(QR.last)
  for _, c in ipairs(cards()) do if c.title.text:find('Group questing') then c.scripts.OnClick(c) end end
  tl('Group card: style ' .. QR.Opt('routeStyle') .. ', toast ' .. tostring(toasts[#toasts]))
  -- nothing to run
  local savedD = QR.last.dungeons
  QR.last.dungeons = {}
  local okSet = QR.SetRouteStyle('dungeon', nil, true)
  tl('no dungeon available: set ' .. tostring(okSet) .. ', style ' .. QR.Opt('routeStyle'))
  QR.last.dungeons = savedD
  QR.SetRouteStyle('efficient')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
