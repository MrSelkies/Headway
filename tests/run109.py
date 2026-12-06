exec(open("run20.py").read().split('if sc == "route":')[0])
# The tracker, Headway's main view (Sam, 5 Dec): now, then, the things not to miss while you're
# here (at most three, only what you can act on now), and the next level-up.
print(rt.eval("""function()
  local QR = QuestRouteCore
  local res = QR.Compute()
  local function show(label)
    local rows = QR.RenderCompact(res.st, res.route, res.travel, res.verdict, res.dungeons)
    local out = { '-- ' .. label }
    for _, row in ipairs(rows) do out[#out + 1] = QR.StripColors(row.text or '') end
    return table.concat(out, '\\n')
  end
  local a = show('as it is')
  -- an upgrade in your bags, bags nearly full, in town with spells to train
  local gs, bs, rest, tn = QR.GSBagUpgrades, QR.BagSlots, IsResting, QR.TrainingNotice
  QR.GSBagUpgrades = function() return { { name = 'Wood Chopper' } } end
  QR.BagSlots = function() return 18, 20, 2 end
  IsResting = function() return true end
  QR.TrainingNotice = function() return { text = 'Train: Healing Touch (rank 3)' } end
  local b = show('upgrade in bags, bags nearly full, in town with spells due')
  QR.GSBagUpgrades, QR.BagSlots, IsResting, QR.TrainingNotice = gs, bs, rest, tn
  return a .. '\\n' .. b
end""")())
