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
  QR.ShowSessionPicker(QR.last)
  local d = QuestRouteSession
  tl('dialog shown: ' .. tostring(d.shown))
  tl('  ' .. QR.StripColors(d.greet.text))
  tl('  ' .. QR.StripColors(d.status.text):gsub('\\n', ' / '))
  tl('  ' .. d.ask.text)
  local function cardsNow()
    local list = {}
    for _, f in ipairs(ALL_FRAMES) do
      if f.shown and f.title and f.desc and f.stats and f.icon and rawget(f, 'chips') then list[#list+1] = f end
    end
    return list
  end
  local cs = cardsNow()
  for _, c in ipairs(cs) do
    local chips = {}
    for _, ch in ipairs(c.chips) do if ch.shown then chips[#chips+1] = ch.text.text end end
    tl('  [' .. QR.StripColors(c.title.text) .. '] ' .. c.desc.text .. '  ' .. (c.stats.text or '') .. (#chips > 0 and ('  ' .. table.concat(chips, ' / ')) or ''))
  end
  -- choose Chill
  for _, c in ipairs(cs) do if c.title.text:find('Chill') then c.scripts.OnClick(c) end end
  tl('picked Chill: style ' .. QR.Opt('routeStyle') .. ', dialog shown ' .. tostring(d.shown) .. ' | toast: ' .. tostring(toasts[#toasts]))
  -- open again: last choice is marked
  QR.ShowSessionPicker(QR.last)
  cs = cardsNow()
  for _, c in ipairs(cs) do if c.title.text:find('last time') then tl('marked as last time: ' .. QR.StripColors(c.title.text)) end end
  -- short session, 45 min
  for _, c in ipairs(cs) do for _, ch in ipairs(c.chips) do if ch.shown and ch.text.text == '45 min' then ch.scripts.OnClick(ch) end end end
  tl('picked 45 min: style ' .. QR.Opt('routeStyle') .. ', budget ' .. QR.Opt('budget') .. ' | toast: ' .. tostring(toasts[#toasts]))
  -- dungeon
  QR.ShowSessionPicker(QR.last)
  cs = cardsNow()
  local pinned
  local sw = QR.SetWaypoint
  QR.SetWaypoint = function(p) pinned = p.label end
  for _, c in ipairs(cs) do if c.title.text:find('Dungeon') then c.scripts.OnClick(c) end end
  for _, f in ipairs(ALL_FRAMES) do
    local st = f.stats and QR.StripColors(f.stats.text or '') or ''
    if f.shown and f.title and rawget(f, 'chips') and st == 'GOOD' then f.scripts.OnClick(f) break end
  end
  QR.SetWaypoint = sw
  tl('picked the dungeon: style ' .. QR.Opt('routeStyle') .. ', budget ' .. QR.Opt('budget') .. ', pinned ' .. tostring(pinned) .. ', Dungeons card open ' .. tostring(QuestRouteDB.cards.dungeons == false))
  tl('LFG line: ' .. tostring(QuestRouteLFG and QuestRouteLFG.shown and QuestRouteLFG.edit.text))
  -- login: picker instead of the summary toast
  QR.sessionStats.goalShown = false
  local picked = false
  local sp = QR.ShowSessionPicker
  QR.ShowSessionPicker = function() picked = true end
  QR.MaybeShowGoal(QR.last)
  QR.ShowSessionPicker = sp
  tl('at login the picker opens: ' .. tostring(picked))
  QR.SetOpt('routeStyle', 'efficient')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
L = G.TL
print("\n".join(L[i] for i in range(1, len(L) + 1)))
