exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.last = QR.Compute()
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  QR.ShowSessionPicker(QR.last)
  for _, f in ipairs(ALL_FRAMES) do
    if f.shown and f.title and f.desc and rawget(f, 'chips') and f.title.text == 'Dungeon Run' then f.scripts.OnClick(f) break end
  end
  local D = QuestRouteDungeonPicker
  tl('from the session picker: chooser ' .. tostring(D.shown) .. ', session ' .. tostring(QuestRouteSession.shown) .. ', back button ' .. tostring(D.back.shown) .. ' "' .. D.back.text.text .. '"')
  D.back.scripts.OnClick(D.back)
  tl('after Back: chooser ' .. tostring(D.shown) .. ', session ' .. tostring(QuestRouteSession.shown) .. ', style ' .. QR.Opt('routeStyle'))
  QuestRouteSession:Hide()
  QR.SetRouteStyle('dungeon')
  tl('from the style menu: chooser ' .. tostring(D.shown) .. ', back button ' .. tostring(D.back.shown))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
