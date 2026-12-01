exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  InCombatLockdown = function() return false end
  local orig = QR.QuestUseItem
  QR.QuestUseItem = function(q) return { id = 16114, name = 'Foreman\\'s Blackjack' } end
  QR.focusOpen = setmetatable({}, { __index = function() return true end })
  SlashCmdList.QUESTROUTE("full"); QR.Refresh(); QuestRouteDB.routeAll = true; QR.Relayout()
  local useRow, chainRow
  for _, f in ipairs(ALL_FRAMES) do
    if f.shown and rawget(f, 'text') and type(f.text) == 'table' and type(f.text.text) == 'string' then
      local t = QR.StripColors(f.text.text)
      if t:find('Use: Foreman') then useRow = useRow or f; f.GetTop = function() return 450 end; f.GetBottom = function() return 435 end end
      if t:find('Leads to:') then chainRow = chainRow or f end
    end
  end
  tl('use line found: ' .. tostring(useRow ~= nil) .. ', item: ' .. tostring(useRow and useRow.item))
  QuestRouteScroll.GetTop = function() return 500 end
  QuestRouteScroll.GetBottom = function() return 100 end
  if useRow then useRow.GetTop = function() return 450 end; useRow.GetBottom = function() return 435 end end
  QR.UpdateSecureButtons()
  local b = _G['QuestRouteSecure_use_16114']
  tl('secure use button shown: ' .. tostring(b and b.shown) .. ', item attr: ' .. tostring(b and b.attrs and b.attrs.item))
  for _, f in ipairs(ALL_FRAMES) do local evs = rawget(f, 'evts'); if evs and evs.PLAYER_REGEN_DISABLED and f.scripts.OnEvent then f.scripts.OnEvent(f, 'PLAYER_REGEN_DISABLED') end end
  tl('in combat shown: ' .. tostring(b and b.shown))
  if chainRow then
    local lines = {}
    GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
    chainRow.scripts.OnEnter(chainRow)
    tl('leads-to tooltip: ' .. table.concat(lines, ' | '))
  else tl('no leads-to line on screen') end
  QR.QuestUseItem = orig
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
