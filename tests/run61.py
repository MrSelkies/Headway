exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute(open('legacymock.lua').read())
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  InCombatLockdown = function() return false end
  local clock = 0
  debugprofilestop = function() clock = clock + 2; return clock end -- every call "takes" 2 ms
  QR.LegacyDirty()
  SlashCmdList.QUESTROUTE('full'); QR.Refresh()
  local computes = 0
  local realCompute = QR.Compute
  QR.Compute = function(...) computes = computes + 1; return realCompute(...) end
  local function cards(parentName)
    local out = {}
    local want = parentName == 'QuestRouteSession' and { 'Questing', 'Dungeon Run', 'Legacy: Explore', 'Short on time' } or { 'Standard', 'Chill', 'Group', 'Legacy leveling' }
    for _, f in ipairs(ALL_FRAMES) do
      if f.shown and f.title and f.desc and rawget(f, 'chips') and f.title.text then
        for _, w in ipairs(want) do if QR.StripColors(f.title.text):find('^' .. w:gsub('%p', '%%%0')) then out[#out+1] = f end end
      end
    end
    return out
  end
  QR.ShowSessionPicker(QR.last)
  tl('main menu opened with ' .. computes .. ' route computations')
  for _, c in ipairs(cards('QuestRouteSession')) do tl('  main: ' .. QR.StripColors(c.title.text) .. ' | ' .. QR.StripColors(c.stats.text or '')) end
  for _, c in ipairs(cards('QuestRouteSession')) do if c.title.text:find('^Questing') then c.scripts.OnClick(c) end end
  tl('questing menu shown ' .. tostring(QuestRouteQuestingPicker and QuestRouteQuestingPicker.shown) .. ', back ' .. tostring(QuestRouteQuestingPicker.back.shown) .. ', computations so far ' .. computes)
  for _, c in ipairs(cards('QuestRouteQuestingPicker')) do tl('  before: ' .. QR.StripColors(c.title.text) .. ' | ' .. QR.StripColors(c.stats.text or '')) end
  -- a refresh asked for while previews run waits
  QR.Refresh()
  -- run frames
  local frames, maxPerFrame = 0, 0
  for n = 1, 2000 do
    local any = false
    for _, f in ipairs(ALL_FRAMES) do
      if f.shown and f.scripts and f.scripts.OnUpdate and (f == nil or true) then
        local c0 = computes
        local t0 = clock
        f.scripts.OnUpdate(f, 0.016)
        any = true
      end
    end
    frames = frames + 1
    if not QR.previewBusy then break end
  end
  tl('previews done after ' .. frames .. ' frames; computations ' .. computes .. '; style still ' .. QR.Opt('routeStyle'))
  for _, c in ipairs(cards('QuestRouteQuestingPicker')) do tl('  after: ' .. QR.StripColors(c.title.text) .. ' | ' .. QR.StripColors(c.stats.text or ''):gsub('\\n', ' / ')) end
  for _, c in ipairs(cards('QuestRouteQuestingPicker')) do if c.title.text:find('^Chill') then c.scripts.OnClick(c) end end
  tl('picked Chill: style ' .. QR.Opt('routeStyle'))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
