# Where your hearth is set, without having stood there: the innkeeper of the town your hearth
# names, from Questie (Sam, 4 Dec: bound at the Sepulcher, "location not learned yet", so the
# route couldn't plan a hearth). Here: bound in Ratchet, never been there, no flight path there.
exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local npcGet = LibQuestieDB.Npc.Get
  local more = { [410] = { name = 'Innkeeper Wiley', spawns = { [17] = { { 62.0, 39.0 } } }, friendlyToFaction = 'AH' } }
  LibQuestieDB.Npc.Get = function(id, key) if more[id] then return more[id][key] end return npcGet(id, key) end
  Questie.db.char.townsfolk['Innkeeper'] = { 410 }
  QuestRouteCharDB.hearth = nil
  local function show(label)
    local h = QR.HearthLocation()
    tl(label .. ': ' .. (h and string.format('%s at %s %.0f, %.0f%s', h.name, QR.MapName(h.uiMap) or '?', h.zx, h.zy,
      h.inn and ' (its inn)' or h.approx and ' (its flight path)' or '') or 'not known'))
  end
  GetBindLocation = function() return 'Ratchet' end
  show('bound in Ratchet, never been there')
  local r = QR.Compute()
  local line
  for _, row in ipairs(r.rows) do local t = QR.StripColors(row.text or '') if t:find('^Hearth:') then line = t end end
  tl('hearth line: ' .. tostring(line or '(none: nothing to say)'))
  GetBindLocation = function() return 'Nowhere Inn' end
  show('a town with no innkeeper Questie knows')
  GetBindLocation = function() return 'The Crossroads' end
  show('bound at the Crossroads (no innkeeper or flight path known there)')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
