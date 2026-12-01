exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  UnitFactionGroup = function() return 'Horde' end
  local N = QR.flightNodes
  local function know(ids)
    QuestRouteCharDB.taxi = {}
    for _, id in ipairs(ids) do local n = N[id]; QuestRouteCharDB.taxi[n[1]] = { cont = n[2], x = n[3], y = n[4] } end
  end
  local function node(id) local n = N[id]; return { name = n[1], cont = n[2], x = n[3], y = n[4] } end
  local function show(label, a, b)
    local t = QR.FlightTime(node(a), node(b))
    local straight = math.sqrt((N[a][3] - N[b][3]) ^ 2 + (N[a][4] - N[b][4]) ^ 2)
    local old = straight * QR.travel.flightDetour / QR.travel.flightSpeed + QR.travel.flightOverhead
    tl(string.format('%-46s network: %s   old estimate: %s', label, t and QR.FormatTime(t) or 'NO FLIGHT', QR.FormatTime(old)))
  end
  know({ 23, 25, 22, 29, 30 }) -- Orgrimmar, Crossroads, Thunder Bluff, Sun Rock, Freewind
  show('Orgrimmar -> Crossroads', 23, 25)
  show('Orgrimmar -> Freewind Post', 23, 30)
  show('Orgrimmar -> Sun Rock Retreat', 23, 29)
  know({ 23, 30 }) -- only Orgrimmar and Freewind: is there a direct path?
  show('Orgrimmar -> Freewind (only those two known)', 23, 30)
  know({ 23, 25, 10 })
  show('Orgrimmar -> The Sepulcher (other continent)', 23, 10)
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
