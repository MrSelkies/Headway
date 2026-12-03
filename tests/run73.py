exec(open("run20.py").read().split('if sc == "route":')[0])
# WoW Forever's trainer (Sam's level 6 paladin): GetTrainerServiceInfo returns name, type, icon,
# level, rank, and the list is still empty when the window opens. The panel should still list the
# three new spells and Holy Light 2.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  UnitClass = function() return "Paladin", "PALADIN" end
  UnitLevel = function() return 6 end
  local svc = {
    { "Divine Protection", 135954, "Rank 1" }, { "Holy Light", 135920, "Rank 2" },
    { "Holy Strike", 626003, "Rank 1" }, { "Seal of the Crusader", 135924, "Rank 1" },
  }
  local ready = false -- the list fills in after the window opens
  local filt = { available = true, unavailable = true, used = false }
  GetNumTrainerServices = function() return ready and #svc or 0 end
  GetTrainerServiceInfo = function(i) return svc[i][1], "available", svc[i][2], 6, svc[i][3], "" end
  GetTrainerServiceLevelReq = function(i) return 6 end
  GetTrainerServiceCost = function(i) return 100 end
  GetTrainerServiceTypeFilter = function(k) return filt[k] end
  SetTrainerServiceTypeFilter = function(k, v) filt[k] = v end
  IsTradeskillTrainer = function() return false end
  local book = { { "Holy Light", "Rank 1" }, { "Seal of Righteousness", "Rank 1" }, { "Devotion Aura", "Rank 1" } }
  GetNumSpellTabs = function() return 1 end
  GetSpellTabInfo = function() return "Holy", nil, 0, #book end
  GetSpellBookItemName = function(i) return book[i][1], book[i][2] end
  GetSpellBookItemInfo = function() return "SPELL", 0 end
  if QR.ClearKnownSpells then QR.ClearKnownSpells() end
  ClassTrainerFrame = CreateFrame("Frame", "ClassTrainerFrame"); ClassTrainerFrame:Show()
  local function fire(ev)
    for _, f in ipairs(ALL_FRAMES) do
      local evts = rawget(f, 'evts')
      if evts and evts[ev] and f.scripts.OnEvent then f.scripts.OnEvent(f, ev) end
    end
  end
  -- the window opens with an empty list; the list arrives later, with no event
  local after = C_Timer.After
  local waiting = {}
  C_Timer.After = function(d, fn) waiting[#waiting + 1] = fn end
  fire('TRAINER_SHOW')
  local panel = QuestRouteTrainerPanel
  tl('on open: ' .. (panel and QR.StripColors(panel.body.text or '') or 'no panel'))
  ready = true
  for _, fn in ipairs(waiting) do fn() end
  C_Timer.After = after
  tl('a moment later:')
  for l in QR.StripColors(panel.body.text or ''):gmatch('[^\\n]+') do tl('  ' .. l) end
  -- reading the list flips filters, which fires TRAINER_UPDATE: no loop, filters as they were
  fire('TRAINER_UPDATE')
  tl('filters after: ' .. tostring(filt.available) .. ' ' .. tostring(filt.unavailable) .. ' ' .. tostring(filt.used))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
