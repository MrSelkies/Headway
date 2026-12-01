exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  SlashCmdList.QUESTROUTE("options")
  local slider
  for _, f in ipairs(ALL_FRAMES) do if f.kind == 'Slider' then slider = f end end
  tl('slider found: ' .. tostring(slider ~= nil) .. ', setting now ' .. tostring(QR.Opt('combatAlpha')))
  local fades = {}
  QR.FadeTo = function(f, a) fades[#fades+1] = string.format('%.2f', a) end
  QR.OnCombat(true)
  tl('combat starts: fade to ' .. table.concat(fades, ', '))
  fades = {}
  slider.scripts.OnValueChanged(slider, 47)
  tl('slider to 47 mid-fight: saved ' .. QR.Opt('combatAlpha') .. ', windows to ' .. table.concat(fades, ', '))
  fades = {}
  QR.SetOpt('fadeInCombat', false); QR.ApplyCombatFade()
  tl('fade switched off mid-fight: windows to ' .. table.concat(fades, ', '))
  fades = {}
  QR.SetOpt('fadeInCombat', true); QR.ApplyCombatFade()
  tl('switched back on: windows to ' .. table.concat(fades, ', '))
  fades = {}
  QR.OnCombat(false)
  tl('combat ends: windows to ' .. table.concat(fades, ', '))
  fades = {}
  slider.scripts.OnValueChanged(slider, 30)
  tl('slider out of combat: saved ' .. QR.Opt('combatAlpha') .. ', fades now: ' .. #fades)
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
