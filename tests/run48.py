exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local orig = QR.RewardUpgrade
  QR.RewardUpgrade = function(qid) return { gs = true, item = 5425, name = 'Kolkar Hammer', pct = 0.2, slot = 'main hand', later = 8 } end
  local seen
  GameTooltip.SetHyperlink = function(_, l) seen = l end
  local view = { rows = {}, cards = {}, parent = CreateFrame('Frame') }
  local rows = { { kind = 'note', icon = 'reward', text = 'Reward: Kolkar Hammer', item = 'item:5425' },
                 { kind = 'note', text = 'plain note' },
                 { kind = 'note', icon = 'chain', text = 'Leads to: Burning Blade Medallion', tip = { 'Leads to', '[5] Burning Blade Medallion  +650 xp', '[6] Report to Senjin  +200 xp', 'Total: ~850 xp' } } }
  QR.LayoutRows(view, rows, 400)
  local n, found = 0
  for _, row in ipairs(view.rows) do if row.item then n = n + 1; found = row end end
  TL[#TL+1] = 'reward rows with an item: ' .. n
  if found then
    found.scripts.OnEnter(found)
    TL[#TL+1] = 'plain note has item: ' .. tostring(view.rows[2].item)
    TL[#TL+1] = 'tooltip link: ' .. tostring(seen)
  end
  local lines = {}
  GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
  local c = view.rows[3]
  tl2 = 'chain row mouse: ' .. tostring(c.mouse or c.mouseEnabled)
  c.scripts.OnEnter(c)
  TL[#TL+1] = 'leads-to tooltip: ' .. table.concat(lines, ' | ')
  QR.RewardUpgrade = orig
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
