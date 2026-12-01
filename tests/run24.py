exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.Compute()
  SlashCmdList.QUESTROUTE("compact"); QR.Refresh()
  local arrow = QuestRouteArrow
  tl('outside: arrow wanted ' .. tostring(QR.ArrowWanted()) .. ', tracker shown ' .. tostring(QuestRouteCompact.shown))

  -- walk into a dungeon
  IsInInstance = function() return true, 'party' end
  GetInstanceInfo = function() return 'Wailing Caverns', 'party' end
  QR.CheckInstance(); QR.Refresh()
  local rows = QR.RenderCompact(QR.last.st, QR.last.route, QR.last.travel, QR.last.verdict, QR.last.dungeons)
  local t = {}
  for _, r in ipairs(rows) do t[#t+1] = QR.StripColors(r.text) end
  tl('in Wailing Caverns: arrow wanted ' .. tostring(QR.ArrowWanted()) .. ', tracker: ' .. table.concat(t, ' | '))
  local banner
  for _, r in ipairs(QR.Compute().rows) do if r.text and r.text:find('Route paused') then banner = QR.StripColors(r.text) end end
  tl('full window: ' .. tostring(banner))
  IsInInstance = function() return false, 'none' end
  QR.CheckInstance()
  tl('back outside: arrow wanted ' .. tostring(QR.ArrowWanted()))

  -- a cutscene
  local fire = function(ev) for _, f in ipairs(ALL_FRAMES) do local s = rawget(f, 'scripts'); local evs = rawget(f, 'evts'); if evs and evs[ev] and s.OnEvent then s.OnEvent(f, ev) end end end
  fire('CINEMATIC_START')
  tl('cutscene: tracker shown ' .. tostring(QuestRouteCompact.shown) .. ', arrow wanted ' .. tostring(QR.ArrowWanted()))
  fire('CINEMATIC_STOP')
  tl('after: tracker shown ' .. tostring(QuestRouteCompact.shown) .. ', arrow wanted ' .. tostring(QR.ArrowWanted()))
  fire('MAIL_SHOW')
  tl('mailbox open: tracker shown ' .. tostring(QuestRouteCompact.shown))
  fire('MAIL_CLOSED')
  tl('mailbox closed: tracker shown ' .. tostring(QuestRouteCompact.shown))

  -- right-click menus
  QR.SetOpt('focusView', false)
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  local stopRow, questRow
  for _, f in ipairs(ALL_FRAMES) do
    if f.shown and f.stop and f.stop.items and #f.stop.items > 0 and not f.stop.kind and not stopRow then stopRow = f end
    if f.shown and f.quest and f.ownerStop and not questRow then questRow = f end
  end
  stopRow.scripts.OnClick(stopRow, 'RightButton')
  local labels = {}
  for _, r in ipairs(QuestRouteDropdown.rows) do if r.shown then labels[#labels+1] = r.label.text end end
  tl('stop menu: ' .. table.concat(labels, ', '))
  QR.CloseDropdown()
  questRow.scripts.OnClick(questRow, 'RightButton')
  labels = {}
  for _, r in ipairs(QuestRouteDropdown.rows) do if r.shown then labels[#labels+1] = r.label.text end end
  tl('quest menu: ' .. table.concat(labels, ', '))
  -- pick "Link in chat"
  local linked
  ChatFrame_OpenChat = function(t) linked = t end
  for _, r in ipairs(QuestRouteDropdown.rows) do if r.shown and r.label.text == 'Link in chat' then r.scripts.OnClick(r) end end
  tl('linked: ' .. tostring(linked))
  linked = nil
  IsShiftKeyDown = function() return true end
  questRow.scripts.OnClick(questRow, 'LeftButton')
  IsShiftKeyDown = function() return false end
  tl('shift-click links: ' .. tostring(linked ~= nil))

  -- game settings panel
  local registered
  Settings = { RegisterCanvasLayoutCategory = function(p, name) registered = name; return { panel = p } end, RegisterAddOnCategory = function() end }
  QR.RegisterSettingsPanel()
  tl('registered in game options as: ' .. tostring(registered))
  QuestRouteSettingsPanel.scripts.OnShow(QuestRouteSettingsPanel)
  tl('options shown inside it: ' .. tostring(QuestRouteOptions.shown) .. ', embedded ' .. tostring(QuestRouteOptions.embedded))
  QuestRouteSettingsPanel.scripts.OnHide(QuestRouteSettingsPanel)
  tl('settings closed: options window shown ' .. tostring(QuestRouteOptions.shown) .. ', embedded ' .. tostring(QuestRouteOptions.embedded))
  QR.ShowOptions()
  tl('/qr options still opens the window: ' .. tostring(QuestRouteOptions.shown))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
L = G.TL
print("\n".join(L[i] for i in range(1, len(L) + 1)))
