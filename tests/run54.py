exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  InCombatLockdown = function() return false end
  GearScoutAPI = GearScoutAPI or {}
  local got
  SLASH_GEARSCOUT1 = "/gearscout"; SLASH_GEARSCOUT2 = "/gs"
  SlashCmdList.GEARSCOUT = function(msg) got = msg end
  SlashCmdList.QUESTROUTE("full"); QuestRouteDB.cards = QuestRouteDB.cards or {}; QuestRouteDB.cards.zones = false; QR.Refresh(); QR.Relayout()
  local line
  for _, f in ipairs(ALL_FRAMES) do
    if f.shown and rawget(f, 'text') and type(f.text) == 'table' and type(f.text.text) == 'string' and QR.StripColors(f.text.text):find('you.re here') then line = f end
  end
  tl('line shown: ' .. tostring(line and QR.StripColors(line.text.text)))
  if line then line.scripts.OnClick(line, 'LeftButton'); tl('/gs got: ' .. tostring(got)) end
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
