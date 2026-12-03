exec(open("run20.py").read().split('if sc == "route":')[0])
# A saved flight path in another shape ([18] = { name = ..., mapID = ... }, from Travis's saved file)
# crashed KnownTaxi's sort ("attempt to compare number with string"). It's dropped; good ones stay.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QuestRouteCharDB.taxi = {
    ["Crossroads, The Barrens"] = { cont = 1, x = -440, y = 2600, uiMap = 1413, zx = 51.5, zy = 30.3 },
    [18] = { name = "Booty Bay, Stranglethorn", mapID = 1463, x = 0.27, y = 0.77 },
    ["Broken"] = { name = "no position" },
    ["Odd"] = "not a table",
  }
  local list = QR.KnownTaxi()
  for _, t in ipairs(list) do tl('known: ' .. t.name) end
  local left = {}
  for k in pairs(QuestRouteCharDB.taxi) do left[#left + 1] = tostring(k) end
  table.sort(left)
  tl('saved after: ' .. table.concat(left, ', '))
  GetBindLocation = function() return "Crossroads" end
  QuestRouteCharDB.hearth = nil
  local h = QR.HearthLocation and QR.HearthLocation()
  tl('hearth guess: ' .. tostring(h and h.name) .. ' approx ' .. tostring(h and h.approx))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
