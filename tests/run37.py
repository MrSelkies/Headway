exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  CharacterMicroButton = CreateFrame("Button", "CharacterMicroButton")
  QuestLogMicroButton = CreateFrame("Button", "QuestLogMicroButton")
  InCombatLockdown = function() return false end
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  local found = {}
  for _, f in ipairs(ALL_FRAMES) do
    if f.shown and rawget(f, 'text') and type(f.text) == 'table' and type(f.text.text) == 'string' then
      local t = QR.StripColors(f.text.text)
      for pat, key in pairs({ ['^Hearth:'] = 'hearth', ['^Quest log'] = 'questlog', ['^Level %d'] = 'character' }) do
        if t:find(pat) then found[key] = f; tl(key .. ' line: no addon click handler: ' .. tostring(f.onClick == nil)) end
      end
    end
  end
  QuestRouteScroll.GetTop = function() return 500 end
  QuestRouteScroll.GetBottom = function() return 100 end
  for _, f in pairs(found) do f.GetTop = function() return 450 end; f.GetBottom = function() return 435 end end
  QR.UpdateSecureButtons()
  for _, key in ipairs({ 'hearth', 'character', 'questlog' }) do
    local b = _G['QuestRouteSecure_' .. key]
    tl(key .. ' secure button shown: ' .. tostring(b and b.shown))
  end
  for _, f in ipairs(ALL_FRAMES) do local evs = rawget(f, 'evts'); if evs and evs.PLAYER_REGEN_DISABLED and f.scripts.OnEvent then f.scripts.OnEvent(f, 'PLAYER_REGEN_DISABLED') end end
  tl('combat: ' .. tostring(QuestRouteSecure_hearth.shown) .. ' ' .. tostring(QuestRouteSecure_character.shown) .. ' ' .. tostring(QuestRouteSecure_questlog.shown))
  for _, f in ipairs(ALL_FRAMES) do local evs = rawget(f, 'evts'); if evs and evs.PLAYER_REGEN_ENABLED and f.scripts.OnEvent then f.scripts.OnEvent(f, 'PLAYER_REGEN_ENABLED') end end
  tl('after combat: ' .. tostring(QuestRouteSecure_hearth.shown) .. ' ' .. tostring(QuestRouteSecure_character.shown) .. ' ' .. tostring(QuestRouteSecure_questlog.shown))
  QuestRouteFrame:Hide()
  tl('window closed: ' .. tostring(QuestRouteSecure_hearth.shown) .. ' ' .. tostring(QuestRouteSecure_character.shown) .. ' ' .. tostring(QuestRouteSecure_questlog.shown))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
