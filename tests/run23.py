exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local toasts = {}
  QR.ShowToast = function(t, s) toasts[#toasts+1] = QR.StripColors(t) .. ' | ' .. QR.StripColors(s or '') end
  QR.Compute()
  SlashCmdList.QUESTROUTE("full")
  QR.sessionStats.goalShown = false
  QR.Refresh()
  tl('goal toast: ' .. tostring(toasts[1]))

  -- 1. combat fade
  local alpha = 1
  rawset(QuestRouteFrame, 'GetAlpha', function() return alpha end)
  rawset(QuestRouteFrame, 'SetAlpha', function(_, a) alpha = a end)
  local function tick() for _, f in ipairs(ALL_FRAMES) do local sc = rawget(f, 'scripts'); if sc and sc.OnUpdate and f.shown then pcall(sc.OnUpdate, f, 1) end end end
  QR.OnCombat(true); tick()
  local inCombat = alpha
  QR.OnCombat(false); tick()
  tl(string.format('combat fade: %.2f in combat, %.2f after', inCombat, alpha))

  -- 2. arrival checklist: stand on the first quest stop
  local stops = QR.last.route.stops
  local qs
  for _, s in ipairs(stops) do if not s.kind and #s.items >= 1 then qs = s break end end
  while QR.last.route.stops[1] ~= qs and QR.last.route.stops[1].kind do QR.SkipStop(QR.last.route.stops[1]) end
  qs = QR.last.route.stops[1]
  local m = MAPS[qs.uiMap]
  PLAYER_MAP, PLAYER_POS = qs.uiMap, { (qs.x - m.ox) / m.w, (qs.y - m.oy) / m.h }
  QR.Refresh()
  local here = QR.ArrivalChecklist()
  local items = {}
  for _, it in ipairs(here and here.items or {}) do items[#items+1] = (it.done and '[x] ' or '[ ] ') .. it.text end
  tl('here: ' .. table.concat(items, ' ; ') .. ' | next: ' .. tostring(here and here.nextName))
  local rows = QR.RenderCompact(QR.last.st, QR.last.route, QR.last.travel, QR.last.verdict, QR.last.dungeons)
  tl('tracker first row: ' .. QR.StripColors(rows[1].title or rows[1].text))
  QR.UnskipAll()

  -- 3. NPC tooltip hint
  local lines = {}
  local tip = { AddLine = function(_, t) lines[#lines+1] = t end, Show = function() end }
  UnitExists = function() return true end; UnitIsPlayer = function() return false end
  local npcName
  for _, s in ipairs(QR.last.route.stops) do for _, it in ipairs(s.items or {}) do if it.q.bucket == 'turnin' and it.q.npc then npcName = npcName or it.q.npc end end end
  UnitName = function() return npcName end
  QR.AddNpcHint(tip, 'mouseover')
  tl('tooltip on ' .. tostring(npcName) .. ': ' .. tostring(lines[1]))

  -- 4. town errands (back in Orgrimmar)
  PLAYER_MAP, PLAYER_POS = 1454, { 0.516, 0.586 }
  QR.Refresh()
  local what, t = QR.TownErrands(QR.PlayerPosition())
  tl('town errands in Orgrimmar: ' .. tostring(what) .. ' (~' .. QR.FormatTime(t or 0) .. ')')
  GetSubZoneText = function() return '' end; GetZoneText = function() return 'Orgrimmar' end
  local n0 = #toasts
  QR.OnAreaChanged(); QR.OnAreaChanged()
  tl('town toast: ' .. tostring(toasts[n0 + 1]) .. ' | shown ' .. (#toasts - n0) .. ' time(s) for two area changes')

  -- 5. recap when resting after a while
  local now = GetTime()
  QR.sessionStats.start = now - 2400
  QR.sessionXP = 6200
  QR.SessionBestStop('Ratchet', 3100)
  IsResting = function() return true end
  QR.MaybeShowRecap()
  tl('recap: ' .. tostring(toasts[#toasts]))
  local card
  local rows2 = QR.Compute().rows
  for _, r in ipairs(rows2) do if r.kind == 'card' and r.key == 'session' then card = r.summary end end
  tl('session card: ' .. tostring(card))

  -- 8. route styles
  local function count(style)
    QR.SetOpt('routeStyle', style); QR.ClearRouteCache()
    local res = QR.Compute()
    local n, elites = 0, 0
    for _, s in ipairs(res.route.stops) do for _, it in ipairs(s.items or {}) do n = n + 1; if it.q.elite then elites = elites + 1 end end end
    return n, elites, #res.route.buckets.later + #(res.route.held or {}) + #(res.route.gated or {}), #res.route.buckets.group
  end
  local a1, e1, l1, g1 = count('efficient')
  local a2, e2, l2, g2 = count('chill')
  local a3, e3, l3, g3 = count('group')
  tl(string.format('styles: efficient %d items (later %d, group card %d) | chill %d items (later %d) | group %d items, %d elites on route (group card %d)', a1, l1, g1, a2, l2, a3, e3, g3))
  QR.SetOpt('routeStyle', 'efficient')

  -- 10. accent
  QR.SetOpt('accent', 'blue')
  tl(string.format('accent blue: %.2f %.2f %.2f', QR.Theme.gold[1], QR.Theme.gold[2], QR.Theme.gold[3]))
  QR.SetOpt('accent', 'gold')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
L = G.TL
print("\n".join(L[i] for i in range(1, len(L) + 1)))
