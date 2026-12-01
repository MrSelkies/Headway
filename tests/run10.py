import math
import re, sys, lupa.lua51 as l
ADDON = "../QuestRoute/"
FILES = ["Core.lua", "Options.lua", "XP.lua", "Travel.lua", "Gear.lua", "Services.lua", "GearScout.lua", "Pickup.lua", "Dungeon.lua",
         "Abandon.lua", "Party.lua", "Alts.lua", "Skin.lua", "Render.lua", "Arrow.lua", "UI.lua", "Minimap.lua"]
rt = l.LuaRuntime(unpack_returned_tuples=True); G = rt.globals()
def load(path, *args):
    src = open(path, encoding="utf-8").read()
    return rt.eval("function(s, n) local f, e = loadstring(s, n); if not f then error(e) end; return f end")(src, path)(*args)
def strip(s): return re.sub(r"\|c[0-9a-fA-F]{8}", "", s).replace("|r", "")
def show(rows, upto=None):
    out = []
    for i in range(1, len(rows) + 1):
        r = rows[i]; out.append(strip(r.text) + (" [PIN]" if r.pin else "") + (" [CLICK]" if r.quest else ""))
    return "\n".join(out[:upto] if upto else out)
for f in ["mock.lua", "uistub.lua", "mock2.lua", "mock3.lua", "mock4.lua"]: load("" + f)
rt.execute("""
  FACING, ROT, SHOWN, TEXT, SUB = 0, nil, false, '', ''
  function GetPlayerFacing() return FACING end
  function UnitOnTaxi() return false end
  local cf = CreateFrame
  CreateFrame = function(kind, name, ...)
    local f = cf(kind, name, ...)
    if name == 'QuestRouteArrow' then
      local scripts = {}
      rawset(f, 'SetScript', function(_, k, fn) scripts[k] = fn end)
      rawset(f, 'scripts2', scripts)
      local texN = 0
      rawset(f, 'CreateTexture', function()
        texN = texN + 1
        local first = texN == 1
        return { SetTexture=function(_, p) if not first then HERE_TEX = p end end, SetSize=function() end, SetPoint=function() end,
        SetRotation=function(_, r) ROT = r end,
        Show=function() if first then SHOWN = true else HERE_SHOWN = true end end,
        Hide=function() if first then SHOWN = false else HERE_SHOWN = false end end,
        SetVertexColor=function() end, SetTexCoord=function() end } end)
      local n = 0
      rawset(f, 'CreateFontString', function() n = n + 1; local me = n
        return { SetPoint=function() end, SetWidth=function() end,
          SetText=function(_, t) if me == 1 then TEXT = t else SUB = t end end } end)
    end
    return f
  end
""")
ns = rt.table()
for f in FILES: load(ADDON + f, "QuestRoute", ns)
QR = G.QuestRouteCore
rt.execute("""
  QuestRouteCharDB = { taxi = {}, deaths = {}, lastTrained = 16 }
  for _, f in ipairs(ALL_FRAMES) do
    local s = rawget(f, 'scripts'); local e = rawget(f, 'evts')
    if e and e.PLAYER_LOGIN and s.OnEvent then s.OnEvent(f, 'PLAYER_LOGIN') end
  end
""")
rt.execute("""
  QuestRouteCore.SetOpt('showArrow', true)
  QuestRouteCore.UpdateArrowVisibility()
  QuestRouteCore.last = QuestRouteCore.Compute()
  QuestRouteCore.activePin = nil
  function TICK() QuestRouteArrow.scripts2.OnUpdate(QuestRouteArrow, 1) end
""")
Q = QR
p = Q.PlayerPosition()
def target(dx_map, dy_map):
    # place a pin dx/dy in Orgrimmar-map fractions from the player (mock: +x east, +y south)
    rt.execute(f"""
      local p = QuestRouteCore.PlayerPosition()
      QuestRouteCore.activePin = {{ world = {{ cont = p.cont, x = p.x + {dx_map}, y = p.y + {dy_map} }}, label = 'Test stop' }}
    """)
def run(facing):
    rt.execute(f"FACING = {facing}; TICK()")
    r = G.ROT
    return (math.degrees(r) if r is not None else None), G.SHOWN, G.TEXT, G.SUB, 'icon' if G.HERE_SHOWN else 'no icon' 
target(0, -200)   # north
print("target north, facing north:", run(0))
target(200, 0)    # east
print("target east,  facing north:", run(0), "(expect -90: clockwise = right)")
print("target east,  facing east: ", run(3*math.pi/2), "(expect -360 = straight ahead)")
target(0, 200)    # south
print("target south, facing north:", run(0), "(expect +-180, behind)")
target(5, 5)
print("standing on it:", run(0))
# real WoW convention check: world X = north, world Y = west
rt.execute("""
  for id, m in pairs(MAPS) do m.real = true end
  local g = C_Map.GetWorldPosFromMapPos
  C_Map.GetWorldPosFromMapPos = function(map, v)
    local m = MAPS[map]; if not m then return nil end
    -- north = +X, west = +Y
    return m.cont, { x = 100000 - (m.oy + v.y * m.h), y = 100000 - (m.ox + v.x * m.w) }
  end
""")
rt.execute("QuestRouteCore.activePin = nil")
import importlib
# clear the arrow's cached map basis by reloading Arrow.lua would be needed; instead compute fresh via a new map id
rt.execute("MAPS[9999] = { cont = 1, ox = 5400, oy = 1000, w = 1100, h = 1000, name = 'Org2' }; PLAYER_MAP = 9999")
p2 = Q.PlayerPosition()
rt.execute(f"QuestRouteCore.activePin = {{ world = {{ cont = 1, x = {p2.x}, y = {p2.y} - 200 }}, label = 'east in real coords' }}")
print("real coords, target east, facing north:", run(0), "(expect -90)")

target(0, -90)
print("90 yards away:", run(0))
target(0, -150)
print("150 yards away:", run(0))
