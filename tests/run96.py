exec(open("run20.py").read().split('if sc == "route":')[0])
# Training from the class guides (SpellData.lua), before Headway has ever seen your trainer's list.
# Sam's feral druid reached 24 with Rake and Ferocious Bite waiting and no word (4 Dec). Now a line at
# the top of the window names them; its click adds the trainer to the route (early, in the first
# stops), and a right-click hides it until the next new spells (26).
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  UnitClass = function() return "Druid", "DRUID" end
  QuestRouteCharDB.talentBuild = "feral"
  local level = 24
  UnitLevel = function() return level end
  local db = QR.CharDB(); db.trainer = nil; db.lastTrained = nil; db.trainerStop = nil; db.trainNotice = nil
  -- the spellbook of a druid who trained everything up to 22 and did the class quests (no talents)
  local function bookTo(top)
    local best = {}
    for _, e in ipairs(QR.ClassSpellList("DRUID")) do
      if e.req <= top and e.how ~= "talent" and e.how ~= "tome" and (best[e.name] or 0) < e.rank then best[e.name] = e.rank end
    end
    local book = {}
    for name, rank in pairs(best) do book[#book + 1] = { name, "Rank " .. rank, "SPELL", #book + 1 } end
    table.sort(book, function(a, b) return a[1] < b[1] end)
    return book
  end
  local book = bookTo(22)
  C_SpellBook = nil
  GetNumSpellTabs = function() return 1 end
  GetSpellTabInfo = function() return "General", nil, 0, #book end
  GetSpellBookItemName = function(i) return book[i][1], book[i][2] end
  GetSpellBookItemInfo = function(i) return book[i][3], book[i][4] end
  GetSpellLevelLearned = function() return nil end
  QR.ClearKnownSpells()
  local function line(r)
    for _, row in ipairs(r.rows) do if row.training then return QR.StripColors(row.text or '') .. (row.warn and '  [stands out]' or '') end end
    return 'no training line'
  end
  local function trainerAt(r)
    for i, s in ipairs(r.route.stops or {}) do if s.kind == 'trainer' then return 'stop ' .. i .. ' of ' .. #r.route.stops .. ': ' .. tostring(s.why) end end
    return 'no trainer stop'
  end
  local adv = QR.TrainingAdvice(level)
  tl('worth training at 24: ' .. tostring(QR.TrainingText(adv, 8)) .. ' (from the guides: ' .. tostring(adv.fromGuide) .. ')')
  tl('skip: ' .. tostring(QR.TrainingSkipText(adv)))
  local r = QR.Compute()
  tl('line: ' .. line(r))
  tl('route: ' .. trainerAt(r))
  QR.ToggleTrainerStop()
  r = QR.Compute()
  tl('after click: ' .. line(r))
  tl('route: ' .. trainerAt(r))
  -- trained: the spellbook has them now, so the line goes
  book = bookTo(24); QR.ClearKnownSpells()
  QR.OnTrainerShow()
  r = QR.Compute()
  tl('after training: ' .. line(r) .. ' | ' .. trainerAt(r))
  -- dismissed: hidden at 24 and 25, back at 26
  book = bookTo(22); QR.ClearKnownSpells(); db.lastTrained = nil
  QR.DismissTrainingNotice()
  for _, lv in ipairs({ 24, 25, 26 }) do
    level = lv
    tl('dismissed, level ' .. lv .. ': ' .. line(QR.Compute()))
  end
  -- nothing the build plays around (Soothe Animal and ranks): a quiet line
  db.trainNotice = nil; level = 22; book = bookTo(20); QR.ClearKnownSpells()
  tl('level 22, nothing key for feral: ' .. line(QR.Compute()))
  -- a recorded trainer list still wins
  level = 24; book = bookTo(22); QR.ClearKnownSpells()
  db.trainer = { level = 24, list = { { name = "Rake", rank = 1, req = 24, cost = 4300 } } }
  tl('with a recorded list: ' .. line(QR.Compute()))
  db.trainer = nil
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
