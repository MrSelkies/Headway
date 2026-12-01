exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QR.last = QR.Compute()
  local s1 = QR.last.route.stops[1]
  local q = QR.ArrowQuest()
  tl('stop 1 items: ' .. #(s1.items or {}) .. '; arrow quest: ' .. tostring(q and q.title) .. ' notInLog ' .. tostring(q and q.notInLog))
  local opened
  local oq = QR.OpenQuest
  QR.OpenQuest = function(info, toMap) opened = info.title .. (toMap and ' (map)' or ' (log)') end
  QR.ToggleArrow(); QR.ToggleArrow()
  local f
  for _, fr in ipairs(ALL_FRAMES) do if fr.scripts and fr.scripts.OnMouseUp and fr.scripts.OnDragStart and fr.scripts.OnUpdate then f = fr end end
  f.scripts.OnMouseUp(f, 'LeftButton')
  tl('click opened: ' .. tostring(opened))
  opened = nil
  IsShiftKeyDown = function() return true end
  f.scripts.OnDragStart(f); f.scripts.OnMouseUp(f, 'LeftButton')
  tl('after shift-drag: opened ' .. tostring(opened))
  IsShiftKeyDown = function() return false end
  -- pinned stop 3
  local s3
  for _, st in ipairs(QR.last.route.stops) do if st.items and #st.items > 0 and not s3 then s3 = st end end
  tl('first stop kinds: ' .. tostring(QR.last.route.stops[1].kind) .. ', ' .. tostring(QR.last.route.stops[2] and QR.last.route.stops[2].kind))
  QR.activePin = { world = { cont = s3.cont, x = s3.x, y = s3.y }, label = 'p' }
  local q3 = QR.ArrowQuest()
  QR.activePin = { world = { cont = s3.cont, x = s3.x, y = s3.y }, label = 'p' }
  q3 = QR.ArrowQuest()
  f.scripts.OnMouseUp(f, 'LeftButton')
  tl('pinned quest stop -> ' .. tostring(q3 and q3.title) .. ', click opened ' .. tostring(opened)); tl('pinned stop 3 -> ' .. tostring(q3 and q3.title) .. ' (stop 3 first: ' .. tostring(s3.items and s3.items[1] and (s3.items[1].q.parentQ or s3.items[1].q).title) .. ')')
  QR.activePin = nil
  QR.OpenQuest = oq
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
