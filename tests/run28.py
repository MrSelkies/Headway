exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  UnitClass = function() return "Druid", "DRUID", 11 end
  QR.Compute()
  local log = QR.last.st.quests
  tl('log quests: ' .. #log)
  -- make two of them druid class quests: one core (Cat Form chain), one optional (Aquatic Form)
  local a, b = log[1], log[2]
  local real = QR.dbGet
  local fake = { [a.id] = { requiredClasses = 1024, name = "Trial of the Sea Lion", nextQuestInChain = 99001 },
                 [99001] = { name = "Aquatic Form" },
                 [b.id] = { requiredClasses = 1024 + 1, name = "The Great Cat Spirit" } }
  QR.dbGet = function(kind, id, field)
    local f = kind == "Quest" and fake[id]
    if f and f[field] ~= nil then return f[field] end
    if f and field == "name" then return f.name end
    return real(kind, id, field)
  end
  a.title, b.title = "Trial of the Sea Lion", "The Great Cat Spirit"
  QR.ClearClassQuestCache(); QuestRouteCharDB.classOptIn = nil
  tl('tiers: ' .. tostring(QR.ClassQuestTier(a.id, a.title)) .. ' / ' .. tostring(select(2, QR.ClassQuestTier(a.id, a.title))) ..
     ' ; ' .. tostring(QR.ClassQuestTier(b.id, b.title)) .. ' / ' .. tostring(select(2, QR.ClassQuestTier(b.id, b.title))))
  QR.ClearRouteCache(); QR.last = QR.Compute()
  local r, st = QR.last.route, QR.last.st
  local onRoute = {}
  for k, s in ipairs(r.stops) do for _, it in ipairs(s.items or {}) do onRoute[it.q.id] = onRoute[it.q.id] or k end end
  tl('cat quest on route at stop ' .. tostring(onRoute[b.id]) .. '; aquatic on route: ' .. tostring(onRoute[a.id]))
  for _, er in ipairs(QR.errors or {}) do tl('err: ' .. er.where .. ': ' .. er.msg) end
  tl('classQuests: core ' .. #st.classQuests.core .. ', optional ' .. #st.classQuests.optional)
  for _, l in ipairs(QR.CheckInLines(QR.last)) do if l:find('Class') then tl('check-in: ' .. QR.StripColors(l)) end end
  -- render: card rows
  SlashCmdList.QUESTROUTE("full"); QR.Refresh()
  local rows = QR.Render(st, r, QR.last.travel, QR.last.verdict, QR.last.dungeons, true, QR.last.abandon)
  local clickRow
  for _, row in ipairs(rows) do
    local t = QR.StripColors(row.text or row.title or '')
    if t:find('CLASS QUESTS') or t:find('Cat Form') or t:find('Aquatic') then tl('row: ' .. t) end
    if row.onClick and t:find('Aquatic') then clickRow = row end
  end
  -- opt in by clicking
  clickRow.onClick()
  QR.last = QR.Compute(); r = QR.last.route
  onRoute = {}
  for k, s in ipairs(r.stops) do for _, it in ipairs(s.items or {}) do onRoute[it.q.id] = onRoute[it.q.id] or k end end
  tl('after click: aquatic on route at stop ' .. tostring(onRoute[a.id]) .. ', opted in ' .. tostring(QR.ClassOptedIn(a.id)))
  QR.dbGet = real
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
