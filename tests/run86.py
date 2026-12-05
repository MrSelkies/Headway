exec(open("run20.py").read().split('if sc == "route":')[0])
# Training on a budget (#33): short of money, what to train now (new spells first, then new ranks
# of what you cast most), and how much more the rest needs.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local function adv()
    local a = { train = {
      { name = 'Shadow Bolt', rank = 4, req = 20, cost = 1800, why = 'you use it' },
      { name = 'Corruption', rank = 3, req = 20, cost = 1800, why = 'you use it' },
      { name = 'Health Funnel', rank = 2, req = 20, cost = 1800, why = 'you use it' },
      { name = 'Ritual of Summoning', rank = 0, req = 20, cost = 1500, why = 'new' },
    }, skip = {}, cost = 6900, known = true }
    return a
  end
  local casts = { by = { ['Shadow Bolt'] = 900, ['Corruption'] = 400, ['Health Funnel'] = 12 } }
  local function show(money)
    local a = QR.TrainingBudget(adv(), money, casts)
    tl(QR.FormatMoney(money) .. ': ' .. tostring(QR.TrainingText(a, 3)))
    if money == 4000 then
      for _, l in ipairs(QR.TrainerPanelLines(a)) do tl('   panel: ' .. QR.StripColors(l)) end
    end
  end
  show(10000) -- enough for everything
  show(4000)  -- new spell, then the most-cast rank; Corruption and Health Funnel wait
  show(1000)  -- nothing affordable
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
