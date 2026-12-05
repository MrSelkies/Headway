exec(open("run20.py").read().split('if sc == "route":')[0])
# New spells waiting, before Headway has ever seen your trainer's list: the spellbook lists them
# with the level they're learned at (Sam's druid at 24: Rake and Ferocious Bite, no trainer list
# recorded, and no word from Headway; 4 Dec). A spell for a later level isn't due yet.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  UnitClass = function() return "Druid", "DRUID" end
  local level = 24
  UnitLevel = function() return level end
  local db = QR.CharDB(); db.trainer = nil; db.lastTrained = nil
  local book = {
    { "Claw", "Rank 3", "SPELL", 1 }, { "Rip", "Rank 2", "SPELL", 2 }, { "Cat Form", "", "SPELL", 3 },
    { "Rake", "Rank 1", "FUTURESPELL", 1822 }, { "Ferocious Bite", "Rank 1", "FUTURESPELL", 22568 },
    { "Tiger's Fury", "Rank 1", "FUTURESPELL", 5217 },
  }
  local learnedAt = { [1822] = 24, [22568] = 24, [5217] = 26 }
  C_SpellBook = nil
  GetNumSpellTabs = function() return 1 end
  GetSpellTabInfo = function() return "Feral", nil, 0, #book end
  GetSpellBookItemName = function(i) return book[i][1], book[i][2] end
  GetSpellBookItemInfo = function(i) return book[i][3], book[i][4] end
  GetSpellLevelLearned = function(id) return learnedAt[id] end
  QR.ClearKnownSpells()
  local adv = QR.TrainingAdvice(level)
  tl('worth training at 24: ' .. tostring(QR.TrainingText(adv, 3)) .. ' (from the spellbook: ' .. tostring(adv.fromBook) .. ')')
  tl('a trainer stop is due: ' .. tostring(QR.NeedsTraining(level)))
  local r = QR.Compute()
  for i, s in ipairs(r.route.stops or {}) do if s.kind == 'trainer' then tl('on the route, stop ' .. i .. ' of ' .. #r.route.stops .. ': ' .. tostring(s.label) .. ': ' .. tostring(s.why)) end end
  for _, row in ipairs(r.rows) do local t = QR.StripColors(row.text or '') if t:find('Class trainer') or t:find('TRAIN') then tl('   row: ' .. t) end end
  level = 23; QR.ClearKnownSpells()
  tl('at 23, a stop is due: ' .. tostring(QR.NeedsTraining(level)))
  -- a spellbook that doesn't list unlearned spells (WoW Forever's, it turns out): at even levels,
  -- a stop that asks you to open the trainer once
  book = { { "Claw", "Rank 3", "SPELL", 1 }, { "Rip", "Rank 2", "SPELL", 2 } }
  for _, lv in ipairs({ 23, 24 }) do
    level = lv; QR.ClearKnownSpells()
    local r2 = QR.Compute()
    local why = 'no stop'
    for _, s in ipairs(r2.route.stops or {}) do if s.kind == 'trainer' then why = s.why end end
    tl('nothing in the spellbook, level ' .. lv .. ': ' .. tostring(why))
  end
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
