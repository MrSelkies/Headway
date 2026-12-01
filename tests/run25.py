exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.Compute()
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  -- quest log open with a quest selected
  QuestLogFrame = CreateFrame("Frame", "QuestLogFrame"); QuestLogFrame:Show()
  local sel = 7
  GetQuestLogSelection = function() return 1 end
  GetQuestLogTitle = function() return 'x', 18, nil, false, nil, nil, nil, sel end
  for _, id in ipairs({ 7, 23, 15, 12 }) do
    sel = id
    QR.UpdateQuestLogBar()
    tl('quest ' .. id .. ': ' .. tostring(QuestRouteQuestLogBar and QuestRouteQuestLogBar.shown and QR.StripColors(QuestRouteQuestLogBar.text.text)))
  end
  QuestLogFrame:Hide(); QR.UpdateQuestLogBar()
  tl('quest log closed: bar shown ' .. tostring(QuestRouteQuestLogBar.shown))

  -- hovering a stop on the world map
  local lines = {}
  local gt = GameTooltip
  GameTooltip = { SetOwner = function() end, AddLine = function(_, t) lines[#lines+1] = t end, AddDoubleLine = function(_, a, b) lines[#lines+1] = a .. ': ' .. b end, Show = function() end, Hide = function() end }
  QR.MapMarkEnter({ stop = QR.last.route.stops[2], index = 2 })
  GameTooltip = gt
  tl('map stop 2 hover: ' .. table.concat(lines, ' | '))

  -- the guide
  QR.ShowHelp()
  tl('guide window: ' .. tostring(QuestRouteHelp and QuestRouteHelp.shown))

  -- the tour (first time the window opens)
  QuestRouteDB.tourDone = nil
  QR.StartTour()
  local seen = {}
  for i = 1, 8 do
    if not (QuestRouteTour and QuestRouteTour.shown) then break end
    seen[#seen+1] = QuestRouteTour.title.text .. ' (' .. QuestRouteTour.count.text .. ')'
    QuestRouteTour.next.scripts.OnClick(QuestRouteTour.next)
  end
  tl('tour: ' .. table.concat(seen, ' -> '))
  tl('tour done saved: ' .. tostring(QuestRouteDB.tourDone))
  QuestRouteFrame:Hide(); QR.ShowMain()
  tl('opening the window again starts it: ' .. tostring(QuestRouteTour.shown))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
L = G.TL
print("\n".join(L[i] for i in range(1, len(L) + 1)))
