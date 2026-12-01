exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  MainMenuBarBackpackButton = CreateFrame("Button", "MainMenuBarBackpackButton")
  InCombatLockdown = function() return false end
  SlashCmdList.QUESTROUTE("full")
  local oset
  local function show(free)
    QR.BagSlots = function() return 64 - free, 64, free end
    QR.FreeBagSlots = function() return free end
    for _, f in ipairs(ALL_FRAMES) do if rawget(f,'icon') and type(f.icon)=='table' then local ic=f.icon; ic.SetTexture = function(self, t) self._tex = t end end end
    QR.Refresh()
    local line, vendor
    for _, f in ipairs(ALL_FRAMES) do
      if f.shown and rawget(f, 'text') and type(f.text) == 'table' and type(f.text.text) == 'string' then
        local t = QR.StripColors(f.text.text)
        if t:find('Flight') or t:find('Bag') then tl('   seen: ' .. t) end
        if t:find('^Bags:') then line = t .. '  [icon ' .. tostring(f.icon and f.icon._tex) .. ']' end
      end
    end
    for _, s in ipairs(QR.last.route.stops) do if s.kind == 'vendor' then vendor = true end end
    tl(free .. ' free: ' .. tostring(line) .. ' | vendor stop: ' .. tostring(vendor or false))
  end
  local made = 0
  CreateFont = function(n) made = made + 1; local o = { size = 0 }
    function o:CopyFontObject() end
    function o:SetFont(p, sz) self.size = sz end
    function o:GetFont() return 'f', self.size end
    _G[n] = o; return o end
  GameFontDisableSmall = GameFontDisableSmall or {}; GameFontDisableSmall.GetFont = function() return 'f', 10 end
  show(20); show(5); show(1); show(1); show(1)
  QR.NearestTownsfolk = function(kind, st) if kind == 'Flight Master' then local p = st.player; return { name = 'Burok', cont = p.cont, x = p.x - 900, y = p.y, uiMap = p.uiMap or 1411, zx = 50, zy = 10, distance = 900 } end
    if kind == 'Food' then local p = st.player; return { name = 'Trayexir', cont = p.cont, x = p.x + 120, y = p.y, uiMap = p.uiMap or 1411, zx = 55, zy = 74, distance = 120 } end end
  show(2)
  local pinRow
  for _, f in ipairs(ALL_FRAMES) do if f.shown and rawget(f,'pin') and type(f.pin)=='table' and f.pin.data and f.pin.data.kind == 'sellJunk' then pinRow = f end end
  tl('vendor pin: ' .. tostring(pinRow and pinRow.pin.data.label) .. ' shown ' .. tostring(pinRow and pinRow.pin.shown))
  if pinRow then
    local lines = {}
    GameTooltip.AddLine = function(_, l) lines[#lines+1] = l end
    pinRow.pin.scripts.OnEnter(pinRow.pin)
    tl('pin tooltip: ' .. table.concat(lines, ' | '))
    pinRow.pin.scripts.OnClick(pinRow.pin, 'LeftButton')
    tl('active pin: ' .. tostring(QR.activePin and QR.activePin.label) .. ' kind ' .. tostring(QR.activePin and QR.activePin.kind))
    local t = QR.ArrowTarget and QR.ArrowTarget()
    tl('arrow: ' .. tostring(t and t.label) .. ' / on arrival: ' .. tostring(t and t.arrive) .. ' icon ' .. tostring(t and t.arriveIcon))
  end
  local fRow
  for _, f in ipairs(ALL_FRAMES) do if f.shown and rawget(f,'pin') and type(f.pin)=='table' and f.pin.data and f.pin.data.kind == 'flightMaster' then fRow = f end end
  tl('flight line: ' .. tostring(fRow and QR.StripColors(fRow.text.text)))
  if fRow then
    local lines = {}
    GameTooltip.AddLine = function(_, l) lines[#lines+1] = l end
    fRow.pin.scripts.OnEnter(fRow.pin)
    tl('fm tooltip: ' .. lines[1])
    fRow.pin.scripts.OnClick(fRow.pin, 'LeftButton')
    local t = QR.ArrowTarget()
    tl('arrow: ' .. tostring(t and t.label) .. ' / on arrival: ' .. tostring(t and t.arrive))
  end
  tl('font objects made: ' .. made .. ', size ' .. tostring(QuestRouteFont_GameFontDisableSmall_2 and QuestRouteFont_GameFontDisableSmall_2.size))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
