exec(open("run20.py").read().split('if sc == "route":')[0].replace('exec(open("run6.py")', 'exec(open("run6.py")'))
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  local tipText = {}
  local cf = CreateFrame
  CreateFrame = function(kind, name, ...)
    if name == "QuestRouteScanTip" then
      local t = { SetOwner = function() end, ClearLines = function() tipText = {} end,
        SetSpellByID = function(_, id) tipText = ({ [20608] = { "Reincarnation", "Reagents: Ankh" },
          [693] = { "Create Soulstone", "Reagents: Soul Shard" } })[id] or { "x" } end,
        NumLines = function() return #tipText end }
      for i = 1, 5 do _G["QuestRouteScanTipTextLeft" .. i] = { GetText = function() return tipText[i] end } end
      return t
    end
    return cf(kind, name, ...)
  end
  SPELL_REAGENTS = "Reagents: %s"
  local bags = { Ankh = 0, ["Soul Shard"] = 0 }
  GetItemCount = function(n) return bags[n] or 0 end
  GetSpellInfo = function(n) local ids = { Reincarnation = 20608, ["Create Soulstone"] = 693 }; if ids[n] then return n, nil, nil, nil, nil, nil, ids[n] end end
  UnitClass = function() return "Shaman", "SHAMAN" end
  tl('shaman: ' .. tostring(QR.SuppliesText()))
  bags.Ankh = 2
  tl('shaman with ankhs: ' .. tostring(QR.SuppliesText()))
  UnitClass = function() return "Warlock", "WARLOCK" end
  tl('warlock: ' .. tostring(QR.SuppliesText()))
  UnitClass = function() return "Hunter", "HUNTER" end
  GetInventoryItemID = function(_, slot) return slot == 18 and 2504 or nil end
  GetInventoryItemCount = function(_, slot) return slot == 0 and 35 or 0 end
  tl('hunter: ' .. tostring(QR.SuppliesText()))
  QR.last = QR.Compute()
  for _, l in ipairs(QR.CheckInLines(QR.last)) do if l:find('Supplies') then tl('check-in: ' .. QR.StripColors(l)) end end
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
