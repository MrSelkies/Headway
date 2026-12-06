exec(open("run20.py").read().split('if sc == "route":')[0])
# "Do this first" (Sam, 5 Dec): the quest you choose leads the route (pick-up, work, hand-in), with
# quick stops on the way between; it carries through its chain, asks before a much harder step,
# and says once when the chain is done. Kept across logins.
print(rt.eval("""function()
  local QR = QuestRouteCore
  local out = {}
  local function order(label)
    QR.ClearRouteCache()
    local res = QR.Compute()
    local names = {}
    for i, s in ipairs(res.route.stops) do
      if i > 6 then break end
      local t = {}
      for _, it in ipairs(s.items or {}) do t[#t + 1] = (it.q.title or '?') .. (it.q.bucket == 'turnin' and ' (turn in)' or '') end
      names[#names + 1] = i .. '. ' .. (s.label or table.concat(t, ' + '))
    end
    out[#out + 1] = '-- ' .. label
    out[#out + 1] = table.concat(names, ' | ')
    -- never a planned hand-in ahead of its quest's work
    local seen, early = {}, 0
    for _, s in ipairs(res.route.stops) do
      for _, it in ipairs(s.items or {}) do
        if it.q.projected and it.parent and not seen[it.parent] then early = early + 1 end
        seen[it] = true
      end
    end
    out[#out + 1] = '   hand-ins ahead of their work: ' .. early
    local rows = QR.RenderCompact(res.st, res.route, res.travel, res.verdict, res.dungeons)
    for i = 1, 2 do if rows[i] then out[#out + 1] = '   tracker: ' .. QR.StripColors(rows[i].text or '') end end
    return res
  end
  local res = order('as planned')
  -- the last quest with field work on the route goes first
  local pick
  for _, s in ipairs(res.route.stops) do
    for _, it in ipairs(s.items or {}) do if it.q.bucket == 'active' and it.q.id then pick = it.q end end
  end
  QR.SetFirst(pick.id, pick.title)
  order(pick.title .. ' first')
  -- a quest in another zone first: its work and its hand-in both come onto the route
  local other
  for _, s in ipairs(res.route.otherZones or {}) do
    for _, it in ipairs(s.items or {}) do if it.q.bucket == 'active' and it.q.id and not other then other = it.q end end
  end
  if other then
    QR.SetFirst(other.id, other.title)
    local r2 = order(other.title .. ' first (another zone)')
    local work, hand = 0, 0
    for _, s in ipairs(r2.route.stops) do
      for _, it in ipairs(s.items or {}) do
        if it.q.id == other.id then if it.q.bucket == 'turnin' then hand = hand + 1 else work = work + 1 end end
      end
    end
    out[#out + 1] = '   on the route: work ' .. work .. ', hand-in ' .. hand
    QR.SetFirst(pick.id, pick.title)
  else
    out[#out + 1] = '(no quest in another zone in this world)'
  end
  -- handed in: its follow-up (easy) is first next, then one much harder asks
  local qg = LibQuestieDB.Quest.Get
  LibQuestieDB.Quest.Get = function(id, key)
    if id == pick.id and key == 'nextQuestInChain' then return 960 end
    if id == 960 then return ({ name = 'Next Step', questLevel = 18, requiredLevel = 15, nextQuestInChain = 961 })[key] end
    if id == 961 then return ({ name = 'Hard Step', questLevel = 26, requiredLevel = 22 })[key] end
    return qg(id, key)
  end
  QR.ClearChainCache()
  QR.OnFirstTurnedIn(pick.id)
  local f = QR.FirstState()
  out[#out + 1] = 'after handing it in: first ' .. f.title .. ', step ' .. f.step .. ', asks ' .. tostring(f.ask)
  QR.OnFirstTurnedIn(960)
  f = QR.FirstState()
  out[#out + 1] = 'after the next: ' .. f.title .. ', step ' .. f.step .. ', asks ' .. tostring(f.ask) .. ', first now ' .. tostring(QR.FirstQuestId())
  order('a much harder step waits')
  QR.KeepFirst()
  out[#out + 1] = 'kept: first now ' .. tostring(QR.FirstQuestId())
  QR.OnFirstTurnedIn(961)
  out[#out + 1] = 'chain done: first ' .. tostring((QR.FirstState())) .. ', note ' .. tostring((QR.FirstDoneNote()))
  order('back to the route')
  LibQuestieDB.Quest.Get = qg
  -- the class quest offer, and turning it down
  local cqt = QR.ClassQuestTier
  QR.ClassQuestTier = function(id) if id == pick.id then return 'core' end end
  local o = QR.FirstOffer(res.st)
  out[#out + 1] = 'class quest offered: ' .. tostring(o and o.title)
  QuestRouteCharDB.firstOffered = { [pick.id] = true }
  out[#out + 1] = 'after Not now: ' .. tostring((QR.FirstOffer(res.st)))
  QR.ClassQuestTier = cqt
  QuestRouteCharDB.firstOffered = nil
  return table.concat(out, '\\n')
end""")())
