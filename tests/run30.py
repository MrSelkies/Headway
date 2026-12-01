exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  UnitClass = function() return "Warlock", "WARLOCK" end
  UnitLevel = function() return 18 end
  -- trainer: everything listed, shown filters only "available"
  local svc = {
    { "Shadow Bolt", "Rank 3", 12, 600 }, { "Shadow Bolt", "Rank 4", 18, 1500 },
    { "Curse of Weakness", "Rank 2", 12, 600 }, { "Curse of Weakness", "Rank 3", 18, 1500 },
    { "Health Funnel", "Rank 2", 18, 1500 }, { "Ritual of Summoning", "", 20, 2000 },
    { "Corruption", "Rank 3", 24, 3000 },
  }
  local filt = { available = 1, unavailable = 0, used = 0 }
  GetNumTrainerServices = function() return #svc end
  GetTrainerServiceInfo = function(i) return svc[i][1], svc[i][2], "available" end
  GetTrainerServiceLevelReq = function(i) return svc[i][3] end
  GetTrainerServiceCost = function(i) return svc[i][4] end
  GetTrainerServiceTypeFilter = function(k) return filt[k] end
  SetTrainerServiceTypeFilter = function(k, v) filt[k] = v end
  IsTradeskillTrainer = function() return false end
  -- spellbook
  local book = { { "Shadow Bolt", "Rank 3" }, { "Curse of Weakness", "Rank 2" }, { "Health Funnel", "Rank 1" }, { "Corruption", "Rank 2" } }
  GetNumSpellTabs = function() return 1 end
  GetSpellTabInfo = function() return "General", nil, 0, #book end
  GetSpellBookItemName = function(i) return book[i][1], book[i][2] end
  -- casts: lots of Shadow Bolt, some Health Funnel, never Curse of Weakness
  local ids = { [686] = "Shadow Bolt", [755] = "Health Funnel", [172] = "Corruption" }
  GetSpellInfo = function(id) return ids[id] end
  for i = 1, 140 do QR.NoteCast(686) end
  for i = 1, 20 do QR.NoteCast(755) end
  for i = 1, 40 do QR.NoteCast(172) end
  QR.ScanTrainer()
  tl('filters restored: ' .. filt.available .. filt.unavailable .. filt.used .. '; recorded ' .. #QuestRouteCharDB.trainer.list)
  local adv = QR.TrainingAdvice()
  tl('train: ' .. tostring(QR.TrainingText(adv)) .. ' | skip: ' .. tostring(QR.TrainingSkipText(adv)))
  for _, l in ipairs(QR.TrainerPanelLines(adv)) do tl('  panel: ' .. QR.StripColors(l)) end
  tl('needs training now: ' .. tostring(QR.NeedsTraining(18)) .. ', at 20: ' .. tostring(QR.NeedsTraining(20)) .. ', at 22: ' .. tostring(QR.NeedsTraining(22)) .. ', at 24: ' .. tostring(QR.NeedsTraining(24)))
  local toast
  local st = QR.ShowToast
  QR.ShowToast = function(t, s) toast = t .. ' | ' .. QR.StripColors(s):gsub('\\n', ' / ') end
  QR.OnLevelUp(24)
  QR.ShowToast = st
  tl('level 24 toast: ' .. tostring(toast))
  QR.last = QR.Compute()
  for _, s in ipairs(QR.last.route.stops) do if s.kind == 'trainer' then tl('trainer stop: ' .. s.why) end end
  for _, l in ipairs(QR.CheckInLines(QR.last)) do if l:find('Training') then tl('check-in: ' .. QR.StripColors(l)) end end
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
