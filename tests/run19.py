exec(open("run6.py").read().split('sc = sys.argv[1]')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local base = QR.Compute()
  -- pick an active quest that is NOT already flagged with a reward, on the route
  local target, tstop, tval
  for i, s in ipairs(base.route.stops) do
    for _, it in ipairs(s.items or {}) do
      if not target and it.q.bucket == 'active' and it.q.id then target, tstop, tval = it.q, i, it.value end
    end
  end
  tl('target quest: ' .. target.title .. ' (#' .. target.id .. ') at stop ' .. tstop .. ', value before ' .. string.format('%.2f', tval))
  local wcScoreBefore
  for _, d in ipairs(base.dungeons) do if d.name == 'Wailing Caverns' then wcScoreBefore = d.score end end

  -- a GearScout stand-in shaped like his API
  local ready = false
  local cb
  GearScoutAPI = {
    version = 1,
    IsReady = function() return ready end,
    GetUpgrades = function() return {
      { itemID = 6505, link = '|cff1eff00|Hitem:6505::|h[Crescent Staff]|h|r', slot = 16, delta = 20, pct = 25,
        source = { kind = 'quest', questID = target.id } },
      { itemID = 2041, link = '|cff1eff00|Hitem:2041::|h[Tunic of Westfall]|h|r', slot = 5, delta = 8, pct = 12,
        source = { kind = 'bag' } },
      { itemID = 9999, link = '|cff1eff00|Hitem:9999::|h[Tiny Thing]|h|r', slot = 2, delta = 1, pct = 1,
        source = { kind = 'bag' } },
      { itemID = 6460, link = '[Cobrahn\\'s Grasp]', slot = 6, pct = 30,
        source = { kind = 'dungeon', dungeonName = 'Wailing Caverns', areaID = 718, npcID = 3669 } },
    } end,
    GetDungeonUpgrades = function() return { { dungeonName = 'Wailing Caverns', areaID = 718, slots = 4, bestPct = 30 } } end,
    GetRole = function() return 'caster', 'WARLOCK_AFFLICTION' end,
    RegisterCallback = function(fn) cb = fn; return true end,
  }
  -- login: Quest Route registers for GearScout's scans
  for _, f in ipairs(ALL_FRAMES) do
    local s = rawget(f, 'scripts'); local ev = rawget(f, 'evts')
    if ev and ev.PLAYER_LOGIN and s.OnEvent then pcall(s.OnEvent, f, 'PLAYER_LOGIN') end
  end
  tl('registered for GearScout scans: ' .. tostring(cb ~= nil))
  local r1 = QR.Compute()
  local gnote
  for _, row in ipairs(r1.rows) do if row.text:find('GearScout') then gnote = QR.StripColors(row.text) end end
  tl('before the first scan: ' .. tostring(gnote))

  ready = true
  QR.GSClear()
  local r2 = QR.Compute()
  local newVal, rewardLine
  for i, s in ipairs(r2.route.stops) do
    for _, it in ipairs(s.items or {}) do if it.q.id == target.id then newVal = it.value end end
  end
  for _, row in ipairs(r2.rows) do
    local t = QR.StripColors(row.text or '')
    if t:find('Crescent Staff') then rewardLine = t end
  end
  tl('target value after: ' .. string.format('%.2f', newVal or -1) .. ' | ' .. tostring(rewardLine))
  local bag = {}
  for _, row in ipairs(r2.rows) do local t = QR.StripColors(row.text or ''); if t:find('Equip from your bags') then bag[#bag+1] = t end end
  tl('bag rows (' .. #bag .. '): ' .. table.concat(bag, ' || '))
  for _, d in ipairs(r2.dungeons) do
    if d.name == 'Wailing Caverns' then
      tl('Wailing Caverns score ' .. string.format('%.2f -> %.2f', wcScoreBefore or -1, d.score) .. ' | ' .. table.concat(d.reasons, '; '))
    end
  end
  for _, row in ipairs(r2.rows) do local t = QR.StripColors(row.text or ''); if t:find('scored by GearScout') then tl('gear card: ' .. t) end end
  -- other rewards: Quest Route's own reward picks are replaced by GearScout's
  local own = 0
  for _, s in ipairs(r2.route.stops) do for _, it in ipairs(s.items or {}) do if it.q.reward and not it.q.reward.gs then own = own + 1 end end end
  tl('rewards not from GearScout while it is on: ' .. own)
  -- option off -> back to Quest Route's own checks
  QR.SetOpt('useGearScout', false)
  local r3 = QR.Compute()
  local still = false
  for _, row in ipairs(r3.rows) do if (row.text or ''):find('GearScout') then still = QR.StripColors(row.text) end end
  tl('option off: GearScout lines shown = ' .. tostring(still))
  QR.SetOpt('useGearScout', true)
  -- callback refreshes
  local refreshed = false
  local rr = QR.RequestRefresh
  QR.RequestRefresh = function() refreshed = true end
  cb()
  QR.RequestRefresh = rr
  tl('GearScout scan finished -> Quest Route refresh: ' .. tostring(refreshed))
  -- a broken API never breaks Quest Route
  GearScoutAPI.GetUpgrades = function() error('boom') end
  QR.GSClear()
  local ok2 = pcall(QR.Compute)
  tl('GearScout erroring: Quest Route still computes = ' .. tostring(ok2))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
L = G.TL
print("\n".join(L[i] for i in range(1, len(L) + 1)))
