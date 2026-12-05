# When the best zone changes on a level-up, the switch line says so (Sam's druid at 24: Ashenvale
# was recommended, then the Barrens with no word why; 4 Dec). A change between levels gets no
# reason. The zone ranking is stubbed: this pins the wording and when it shows.
exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QuestRouteDB.planEnabled = true
  QuestRouteCharDB.zoneLead = nil
  local leader = 'here'
  local real = QR.PlanZoneOptions
  QR.PlanZoneOptions = function(r)
    local plan = r.st and r.st.plan
    local here = plan and plan.uiMap
    local a = { uiMap = 1413, name = 'The Barrens', score = leader == 'here' and 10 or 6 }
    local b = { uiMap = 1411, name = 'Durotar', score = leader == 'here' and 6 or 8, hubs = 'Razor Hill' }
    a.current, b.current = here == a.uiMap, here == b.uiMap
    local best = a.score >= b.score and a or b
    return { a, b }, best
  end
  local function line(label)
    local r = QR.Compute()
    local t = '(no switch line)'
    for _, row in ipairs(r.rows) do
      local x = QR.StripColors(row.text or '')
      if x:find('better now') or x:find('best pick now') then t = x end
    end
    tl(label .. ': ' .. t)
  end
  UnitLevel = function() return 23 end
  line('level 23, your zone (the Barrens) leads')
  leader = 'other'
  UnitLevel = function() return 24 end
  line('level 24, Durotar leads')
  line('a refresh later')
  QuestRouteCharDB.zoneLead = nil
  line('the same lead without a level-up')
  QR.PlanZoneOptions = real
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
