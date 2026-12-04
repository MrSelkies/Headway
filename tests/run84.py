exec(open("run20.py").read().split('if sc == "route":')[0])
# Sam, 3 Dec: the route's "HEARTH to Splintertree Post, then..." line should hearth you when you
# click it. It carries a secure game button (UI.lua "hearthLeg"): your click uses the Hearthstone,
# Headway never does. Only the first hearth on the route, and only with a Hearthstone in your bags.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local st = QR.Gather()
  st.bind = 'Splintertree Post'
  local function stop(x, mode)
    local c, wx, wy = QR.ToWorld(1413, x / 100, 0.5)
    return { uiMap = 1413, zx = x, zy = 50, cont = c, x = wx, y = wy, value = 1,
      items = { { q = { id = x, title = 'Quest ' .. x, bucket = 'turnin', level = st.level, color = 'yellow' } } },
      travel = { mode = mode, time = 60, walkTime = 480, after = 450 } }
  end
  local function show(have, label)
    local r = { stops = { stop(40, 'hearth'), stop(50, 'walk'), stop(60, 'hearth') }, buckets = setmetatable({}, { __index = function() return {} end }), outOfWay = {}, elsewhere = {}, otherZones = {} }
    local rows = QR.Render(st, r, { hearthStatus = { have = have, ready = true } }, { level = 'low', advice = 'Keep questing', reasons = {} }, {}, true, { entries = {} })
    local n = 0
    for _, row in ipairs(rows) do
      if row.secure == 'hearthLeg' then n = n + 1; tl(label .. ': ' .. QR.StripColors(row.text):gsub('^%s+', '') .. ' (bind ' .. tostring(row.secureInfo.bind) .. ')') end
    end
    tl(label .. ': ' .. n .. ' clickable hearth line(s)')
  end
  show(true, 'with a Hearthstone')
  show(false, 'without one')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
