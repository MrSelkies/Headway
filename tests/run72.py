# 3.4.4 window cleanup: the session button names the session, the route line keeps its detail in a
# tooltip, and Reload UI sits at the bottom of the options.
exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  for _, style in ipairs({ "efficient", "chill", "group", "legacy", "explore", "dungeon" }) do
    QR.SetOpt("routeStyle", style)
    tl(style .. ' -> ' .. QR.SessionLabel())
  end
  QR.SetOpt("routeStyle", "efficient")
  for _, r in ipairs(QR.Compute().rows) do
    if r.kind == "summary" then
      tl('line: ' .. QR.StripColors(r.text))
      for _, l in ipairs(r.tip or {}) do tl('  tip: ' .. l) end
    end
  end
  QR.ShowOptions()
  local found
  for _, f in ipairs(ALL_FRAMES) do
    local t = rawget(f, 'text') or (f.GetText and f:GetText())
    if t == 'Reload UI' then found = true end
  end
  tl('options has Reload UI: ' .. tostring(found))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
