exec(open("run20.py").read().split('if sc == "route":')[0])
# Pausing (QR.MaybeYield) inside pcall fails in WoW's Lua 5.1 and quietly drops the step; QR.YPcall
# is a pcall that can pause. Also: the whole plan worked out in tiny slices matches the plan worked
# out in one go.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local t = 0
  debugprofilestop = function() t = t + 1; return t end
  QR.frameBudgetMs = 0
  local function run(f)
    local co = coroutine.create(f)
    local frames, res = 0
    while true do
      QR.sliceStart = debugprofilestop(); QR.inSlice = true
      local okR, a, b, c = coroutine.resume(co)
      QR.inSlice = false
      frames = frames + 1
      if coroutine.status(co) == 'dead' then res = { okR, a, b, c } break end
    end
    return frames, res
  end
  local function work(x) for i = 1, 3 do QR.MaybeYield() end return x * 2, 'done' end
  local f1, r1 = run(function() return pcall(work, 21) end)
  tl('pcall around a pause: ' .. tostring(r1[2]) .. ' ' .. tostring(r1[3]):gsub('^.*: ', ''))
  local f2, r2 = run(function() return QR.YPcall(work, 21) end)
  tl('YPcall around a pause: ' .. tostring(r2[2]) .. ' ' .. tostring(r2[3]) .. ' ' .. tostring(r2[4]) .. ' over ' .. f2 .. ' frames')
  local f3, r3 = run(function() return QR.YPcall(function() error('boom', 0) end) end)
  tl('YPcall error: ' .. tostring(r3[2]) .. ' ' .. tostring(r3[3]))
  -- the whole plan, sliced vs in one go
  QR.inSlice = false
  local plain = QR.Compute()
  local frames, res = run(QR.Compute)
  local sliced = res[2]
  local function sig(r)
    local out = {}
    for _, s in ipairs(r.route.stops) do
      local items = {}
      for _, it in ipairs(s.items or {}) do items[#items + 1] = (it.q and it.q.id or '?') .. (it.q and it.q.pickup and 'p' or '') end
      out[#out + 1] = (s.kind or 'q') .. ':' .. table.concat(items, ',') .. ':' .. ((s.travel and s.travel.mode) or '-') .. (s.hearthTip and 'H' or '')
    end
    return table.concat(out, ' ')
  end
  tl('sliced plan over ' .. (frames > 10 and 'many' or tostring(frames)) .. ' frames matches: ' .. tostring(sig(plain) == sig(sliced)))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
