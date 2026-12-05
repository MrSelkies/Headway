exec(open("run20.py").read().split('if sc == "route":')[0])
# Dungeons in the other faction's land (Sam, 5 Dec, on a Horde character): The Deadmines (entrance
# in Westfall) gets an "Alliance zone" tag, is never Recommended and sorts after the dungeons in
# your own land; The Hall of Thanes (entrance inside Ironforge) isn't listed at all. Ragefire Chasm,
# inside your own capital, stays as it was.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  DUNGEONS[1581] = { "The Deadmines", nil, 40, { { 40, 42.6, 71.8 } } }
  DUNGEONS[16919] = { "The Hall of Thanes", nil, 1537, { { 1537, 27.63, 47.83 } } }
  AREA_TO_UI[40] = 1436; AREA_TO_UI[1537] = 1455
  local iez, gsd = QR.IsEnemyZone, QR.GSDungeon
  QR.IsEnemyZone = function(area) return area == 40 end -- Westfall
  QR.GSDungeon = function(name) return { slots = 2, bosses = {} } end
  QR.ResetDungeonIndex()
  local r0 = QR.Compute()
  local list = QR.DungeonAnalysis(r0.st, r0.verdict)
  for _, d in ipairs(list) do
    local tags = {}
    for _, t in ipairs(QR.DungeonTags(d)) do tags[#tags+1] = (t.warn and '!' or '') .. t.text end
    tl(d.name .. (d.recommended and ' Recommended' or '') .. ' | ' .. table.concat(tags, ' | '))
    if d.enemyZone then
      for _, l in ipairs(QR.DungeonTipLines(d)) do
        if type(l) == 'table' and l.left == 'Entrance' then tl('  tooltip: Entrance  ' .. l.right) end
      end
    end
  end
  QR.IsEnemyZone, QR.GSDungeon = iez, gsd
  DUNGEONS[1581], DUNGEONS[16919] = nil, nil
  QR.ResetDungeonIndex()
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
