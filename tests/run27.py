exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  UnitClass = function() return "Warlock", "WARLOCK" end
  UnitLevel = function() return 18 end
  -- a mock Forever talent tree: 3 bands of columns; names via spells
  local talents = {
    -- name, column, maxRanks, purchased, canBuy
    { "Suppression", 1, 5, 0, true }, { "Improved Corruption", 2, 5, 5, true }, { "Improved Bane of Agony", 3, 2, 0, true },
    { "Improved Life Tap", 1, 2, 0, true }, { "Improved Drains", 2, 3, 0, false }, { "Nightfall", 3, 2, 0, false },
    { "Pandemic", 1, 3, 0, false }, { "Siphon Life", 2, 1, 0, false }, { "Soul Siphon", 3, 3, 0, false },
    { "Shadow Mastery", 2, 5, 0, false }, { "Wrack", 2, 1, 0, false }, { "Malevolence", 1, 5, 0, false },
    { "Fel Concentration", 3, 3, 0, false }, { "Amplify Curse", 1, 1, 0, false },
    { "Unholy Power", 6, 5, 0, true }, { "Demonic Energies", 7, 2, 0, true }, { "Fel Vitality", 8, 3, 0, true },
    { "Bane", 11, 5, 0, true },
  }
  local nodes = {}
  for i, t in ipairs(talents) do nodes[i] = i end
  C_ClassTalents = { GetActiveConfigID = function() return 7 end }
  C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 99 } } end,
    GetTreeNodes = function() return nodes end,
    GetNodeInfo = function(_, id) local t = talents[id]
      return { posX = t[2] * 100, maxRanks = t[3], ranksPurchased = t[4], canPurchaseRank = t[5],
               activeEntry = { entryID = id }, entryIDs = { id } } end,
    GetEntryInfo = function(_, id) return { definitionID = id } end,
    GetDefinitionInfo = function(id) return { spellID = 1000 + id } end,
    GetTreeCurrencyInfo = function() return { { quantity = 4 } } end,
  }
  C_Spell = { GetSpellName = function(id) return talents[id - 1000][1] end }
  QuestRouteCharDB = QuestRouteCharDB or {}
  QR.ClearTalentCache()

  local adv = QR.TalentAdvice()
  tl('build: ' .. adv.build.name .. ' (' .. adv.why .. '), unspent ' .. adv.unspent .. ', spent ' .. adv.spent .. ', checked ' .. tostring(adv.checked))
  tl('next: ' .. QR.TalentNextText(adv, 4))
  tl('missing: ' .. table.concat(adv.missing, ', '))
  tl('reminder: ' .. tostring((QR.TalentReminder())))
  for _, l in ipairs(QR.TalentPanelLines(adv)) do tl('  panel: ' .. QR.StripColors(l)) end
  local pts = QR.TalentTreePoints()
  tl('tree points: ' .. table.concat(pts, '/'))

  -- Suppression twice in the build: no double listing
  talents[1][4] = 3
  QR.ClearTalentCache()
  adv = QR.TalentAdvice()
  local supp = 0
  for _, p in ipairs(adv.next) do if p.name == 'Suppression' then supp = supp + 1 end end
  tl('after 3 Suppression: next ' .. QR.TalentNextText(adv, 2) .. '; Suppression points still listed: ' .. supp)

  -- locked row: lead with one that can be bought
  talents[3][5] = false; talents[4][5] = false
  QR.ClearTalentCache()
  adv = QR.TalentAdvice()
  tl('first two rows locked -> next: ' .. QR.TalentNextText(adv, 3))
  talents[1][5] = false; talents[4][5] = true
  QR.ClearTalentCache(); adv = QR.TalentAdvice()
  tl('only Life Tap open -> next: ' .. QR.TalentNextText(adv, 3))
  talents[3][5] = true; talents[4][5] = true

  -- Demonology points: auto picks the Demonology build
  talents[15][4] = 5; talents[16][4] = 2; talents[2][4] = 0; talents[1][4] = 0
  QR.ClearTalentCache()
  adv = QR.TalentAdvice()
  tl('demo talents -> ' .. adv.build.name .. ' (' .. adv.why .. '); next ' .. QR.TalentNextText(adv, 2))
  tl('demo missing: ' .. table.concat(adv.missing, ', '))

  -- choose a build, then off
  QR.SetTalentBuild('affliction')
  adv = QR.TalentAdvice()
  tl('chosen -> ' .. adv.build.name .. ' (' .. adv.why .. ')')
  QR.SetTalentBuild('off')
  tl('off -> ' .. tostring((QR.TalentAdvice())) .. ', reminder ' .. tostring((QR.TalentReminder())))
  QR.SetTalentBuild(nil)

  -- unreadable tree: go by points spent
  local saved = C_Traits
  C_Traits = nil
  UnitCharacterPoints = function() return 2 end
  QR.ClearTalentCache()
  adv = QR.TalentAdvice()
  tl('no tree: ' .. adv.build.name .. ', checked ' .. tostring(adv.checked) .. ', unspent ' .. adv.unspent .. ', next ' .. QR.TalentNextText(adv, 2))
  C_Traits = saved
  UnitCharacterPoints = nil
  QR.ClearTalentCache()

  -- check-in line, level toast, minimap tooltip
  QR.Compute()
  local lines = QR.CheckInLines(QR.last)
  for _, l in ipairs(lines) do if l:find('Talents') then tl('check-in: ' .. QR.StripColors(l)) end end
  local toast
  local st = QR.ShowToast
  QR.ShowToast = function(t, s) toast = t .. ' | ' .. QR.StripColors(s):gsub('\\n', ' / ') end
  QR.OnLevelUp(19)
  QR.ShowToast = st
  tl('level toast: ' .. tostring(toast))
  local tipLines = {}
  local tip = { AddLine = function(_, s) tipLines[#tipLines+1] = QR.StripColors(s or '') end,
                AddDoubleLine = function(_, a, b) tipLines[#tipLines+1] = QR.StripColors(a or '') .. ' || ' .. QR.StripColors(b or '') end }
  QR.FillMinimapTooltip(tip)
  for _, l in ipairs(tipLines) do if l:find('talent') then tl('tooltip: ' .. l) end end

  -- /qr talents
  local printed = {}
  local pr = print
  print = function(s) printed[#printed+1] = QR.StripColors(tostring(s)) end
  SlashCmdList.QUESTROUTE('talents')
  SlashCmdList.QUESTROUTE('talents demonology')
  SlashCmdList.QUESTROUTE('talents bogus')
  SlashCmdList.QUESTROUTE('talents auto')
  print = pr
  for _, l in ipairs(printed) do tl('slash: ' .. l) end

  -- the panel beside the talent window
  QR.ClearTalentCache()
  local hooks = {}
  PlayerSpellsFrame = { shown = false, IsShown = function(self) return self.shown end,
    HookScript = function(self, n, fn) hooks[n] = fn end }
  for _, f in ipairs(ALL_FRAMES) do
    local ev = rawget(f, 'evts')
    if ev and ev.TRAIT_CONFIG_UPDATED and f.scripts.OnEvent then f.scripts.OnEvent(f, 'ADDON_LOADED') end
  end
  PlayerSpellsFrame.shown = true; hooks.OnShow(PlayerSpellsFrame)
  local tp = QuestRouteTalentPanel
  tl('talent panel shown ' .. tostring(tp and tp.shown) .. ', build button "' .. tostring(tp.buildBtn.text.text) .. '"')
  for l in (tp.body.text .. '\\n' .. tp.foot.text):gmatch('[^\\n]+') do tl('  tp: ' .. QR.StripColors(l)) end
  local dd
  local od = QR.Dropdown
  QR.Dropdown = function(_, items, cur, fn) dd = items; fn('affliction') end
  tp.buildBtn.scripts.OnClick(tp.buildBtn)
  QR.Dropdown = od
  local labels = {}
  for _, it in ipairs(dd) do labels[#labels+1] = it.label end
  tl('build menu: ' .. table.concat(labels, ' / ') .. ' -> now ' .. tp.buildBtn.text.text)
  PlayerSpellsFrame.shown = false; hooks.OnHide(PlayerSpellsFrame)
  tl('hidden with the talent window: ' .. tostring(not tp.shown))
  QR.SetTalentBuild(nil)

  -- the role for the LFG line (warlock: no role word)
  tl('group role (warlock): ' .. tostring((QR.GroupRole())))
  UnitClass = function() return "Paladin", "PALADIN" end
  talents[2][4] = 0; talents[15][4] = 0; talents[16][4] = 0; talents[11+7][4] = 5
  QR.ClearTalentCache()
  tl('paladin tree points ' .. table.concat(QR.TalentTreePoints(), '/') .. ' -> role ' .. tostring((QR.GroupRole())) .. '; builds for class: ' .. (type((QR.ClassBuilds())) == 'table' and 'a list' or 'none'))
  -- every class's build: 51 points, and advice works by points spent
  C_Traits = nil; UnitCharacterPoints = function() return 3 end; UnitLevel = function() return 30 end
  for cls, builds in pairs(QR.talentBuilds) do
    UnitClass = function() return cls, cls end
    for _, b in ipairs(builds) do
      local total, seen = 0, {}
      for _, st in ipairs(b.steps) do
        total = total + (st[1] == "?" and st[2] or (st[2] - (seen[st[1]] or 0)))
        if st[1] ~= "?" then seen[st[1]] = st[2] end
      end
      QR.SetTalentBuild(b.key)
      local a = QR.TalentAdvice()
      tl(cls .. ' ' .. b.key .. ': ' .. total .. ' points; at 30 with 3 unspent -> ' .. tostring(QR.TalentNextText(a, 2)))
    end
  end
  QR.SetTalentBuild(nil)
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
rt.execute("""
  TL = {}
  local QR = QuestRouteCore
  UnitClass = function() return "Warrior", "WARRIOR" end
  C_Traits = nil; UnitCharacterPoints = function() return 0 end
  UnitLevel = function() return 36 end
  QR.SetTalentBuild(nil); QR.ClearTalentCache()
  local m = QR.TalentMilestones(36, 41)
  local t = {}
  for _, x in ipairs(m) do t[#t+1] = x.name .. '@' .. x.level end
  TL[1] = 'warrior milestones 36-41: ' .. table.concat(t, ', ')
""")
for l in rt.eval("TL").values(): print(l)
