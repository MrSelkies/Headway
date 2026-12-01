exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local ITEMS = { [100] = { 2, 1, 'Wood Chopper' }, [101] = { 2, 4, 'Club' }, [102] = { 4, 6, 'Buckler' }, [103] = { 4, 3, 'Mail Vest' } }
  local SUB = { [2] = { [1] = 'Two-Handed Axes', [4] = 'One-Handed Maces' }, [4] = { [6] = 'Shields', [3] = 'Mail' } }
  GetItemInfoInstant = function(id) local i = ITEMS[id]; return id, nil, nil, nil, nil, i[1], i[2] end
  C_Item = nil
  GetItemSubClassInfo = function(c, s) return SUB[c][s] end
  local SK = { { 'Weapon Skills', true }, { 'One-Handed Maces' }, { 'Staves' }, { 'Armor Proficiencies', true }, { 'Cloth' }, { 'Leather' }, { 'Shield' } }
  GetNumSkillLines = function() return #SK end
  GetSkillLineInfo = function(i) return SK[i][1], SK[i][2] end
  local KNOWN = { [9078] = true }; local _unused = { [227] = true, [9078] = true, [9077] = true, [9116] = true }
  IsPlayerSpell = function(id) return KNOWN[id] or false end
  GetNumSkillLines = function() return 0 end
  for id, i in pairs(ITEMS) do tl(i[3] .. ': missing ' .. tostring(QR.MissingSkill(id))) end
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
