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
  SlashCmdList.QUESTROUTE('full'); QR.Refresh()
  local list = QR.ExploreZoneList(QR.last.st)
  tl('level ' .. QR.last.st.level .. ', ' .. #list .. ' zones with subzones left. First 12:')
  for i = 1, 14 do local z = list[i]; tl(string.format('  %2d. %-22s %s  %d/%d left  tier %d  %s%s%s%s', i, z.name, z.min and (z.min .. '-' .. z.max) or '?', z.left, z.total, z.tier, z.distance and (math.floor(z.distance) .. 'yd') or (z.otherCont and 'other cont' or '?'),
    z.inRange and '  [in range]' or '', z.here and '  [here]' or '', z.enemy and '  [enemy]' or '')) end
  -- choosing Explore from the style menu opens the chooser
  UnitLevel = function() return 7 end
  QR.LegacyDirty(); QR.ClearRouteCache(); QR.last = QR.Compute()
  local l7 = QR.ExploreZoneList(QR.last.st)
  local t = {} for i = 1, 8 do t[#t+1] = l7[i].name end tl('at level ' .. QR.last.st.level .. ': ' .. table.concat(t, ', '))
  local okSet = QR.SetRouteStyle('explore')
  tl('style menu Explore: chooser shown ' .. tostring(QuestRouteExplorePicker and QuestRouteExplorePicker.shown) .. ', style still ' .. QR.Opt('routeStyle') .. ' (returned ' .. tostring(okSet) .. ')')
  local cards = {}
  for _, f in ipairs(ALL_FRAMES) do if f.shown and f.title and f.desc and rawget(f, 'chips') and (QuestRouteSession == nil or f:GetParent() ~= QuestRouteSession) and f.title.text and f.icon then cards[#cards+1] = f end end
  local first
  for _, f in ipairs(cards) do if QR.StripColors(f.title.text):find('^Stonetalon') then first = f end end
  for _, f in ipairs(cards) do local t = QR.StripColors(f.title.text); if t:find('^Ashenvale') or t:find('^Durotar') or t:find('^Silverpine') or t:find('^The Barrens') or t:find('^Wetlands') then tl('  title: ' .. t) end end
  tl('card: ' .. tostring(first and QR.StripColors(first.title.text)) .. ' | ' .. tostring(first and first.desc.text) .. ' | ' .. tostring(first and QR.StripColors(first.stats.text)))
  local toast
  QR.ShowToast = function(t, sub) toast = t .. ' | ' .. tostring(sub) end
  QR.last.route.exploreRun = { left = 13, total = 18 } -- a stale previous run (Ashenvale)
  if first then first.scripts.OnClick(first) end
  tl('toast: ' .. tostring(toast))
  QR.last = QR.Compute()
  local r = QR.last.route
  tl('after picking: style ' .. QR.Opt('routeStyle') .. ', exploring ' .. tostring(r.exploreRun and r.exploreRun.zone) .. ', ' .. #r.stops .. ' stops, first: ' .. tostring(r.stops[1] and r.stops[1].label))
  for _, row in ipairs(QR.last.rows) do if row.kind == 'card' and row.key == 'route' then tl('route card: ' .. row.title .. ' | button: ' .. tostring(row.button and row.button.text)) end end
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
