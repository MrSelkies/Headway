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
  local function chips()
    for _, r in ipairs(QR.Compute().rows) do
      if r.kind == "card" and r.key == "route" then
        local t = {}
        for _, c in ipairs(r.chips or {}) do t[#t+1] = c.text .. (c.active and '*' or '') end
        return table.concat(t, ' '), r
      end
    end
  end
  local txt, card = chips()
  tl('route card buttons: ' .. tostring(txt))
  for _, c in ipairs(card.chips or {}) do if c.kind == 'chill' then c.onClick() end end
  tl('after Chill: style ' .. tostring(QR.Opt('routeStyle')) .. ', session button ' .. QR.SessionLabel() .. ', buttons ' .. tostring((chips())))
  QR.SetOpt('budget', 45)
  tl('45-minute session: ' .. QR.SessionLabel() .. ', buttons ' .. tostring((chips())))
  local _, card2 = chips()
  for _, c in ipairs(card2.chips or {}) do if c.kind == 'efficient' then c.onClick() end end
  tl('after Standard: budget ' .. tostring(QR.Opt('budget')) .. ', ' .. QR.SessionLabel())
  QR.SetOpt('routeStyle', 'explore')
  SlashCmdList.QUESTROUTE('full')
  tl('title bar button: ' .. tostring(QR.styleButton and QR.styleButton.text.text))
  local _, card3 = chips()
  tl('exploring: route card buttons ' .. tostring(card3 and card3.chips and #card3.chips or 'none'))
  QR.SetOpt('routeStyle', 'efficient')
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
