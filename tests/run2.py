import re, sys
import lupa.lua51 as l

ADDON = "../QuestRoute/"
rt = l.LuaRuntime(unpack_returned_tuples=True)
G = rt.globals()

def load(path, *args):
    src = open(path, encoding="utf-8").read()
    fn = rt.eval("function(s, n) local f, e = loadstring(s, n); if not f then error(e) end; return f end")(src, path)
    return fn(*args)

def strip(s):
    return re.sub(r"\|c[0-9a-fA-F]{8}", "", s).replace("|r", "")

def rows_text(rows):
    out = []
    for i in range(1, len(rows) + 1):
        r = rows[i]
        pin = " [PIN]" if r.pin else ""
        out.append(strip(r.text) + pin)
    return "\n".join(out)

scenario = sys.argv[1] if len(sys.argv) > 1 else "base"
load("mock.lua")
load("uistub.lua")
load("mock2.lua")
ns = rt.table()
for f in ["Core.lua", "Options.lua", "XP.lua", "DungeonXP.lua", "DungeonKillXP.lua", "Travel.lua", "Gear.lua", "Services.lua", "GearScout.lua", "Pickup.lua", "Learn.lua", "Chains.lua", "ClassQuests.lua", "Dungeon.lua", "Abandon.lua", "Zones.lua", "PathData.lua", "ZonePlan.lua", "Budget.lua", "Plan.lua", "Steps.lua", "Moments.lua", "Comfort.lua", "Integration.lua", "Help.lua", "TalentBuilds.lua", "Talents.lua", "Supplies.lua", "SpellData.lua", "Training.lua", "Session.lua", "Party.lua", "Alts.lua", "Skin.lua", "Render.lua", "MapRoute.lua", "UI.lua"]:
    load(ADDON + f, "QuestRoute", ns)
QR = G.QuestRouteCore
rt.execute('QuestRouteCore.dungeonQuestXP = {}')  # (made-up quest IDs: see run6)

LEARNED = """
QuestRouteCharDB = { deaths = {}, taxi = {
  ["Orgrimmar, Durotar"] = { cont = 1, x = 5400 + 0.45*1100, y = 1000 + 0.64*1000, exact = true },
  ["Crossroads, The Barrens"] = { cont = 1, x = 1600 + 0.515*4200, y = 1200 + 0.30*7800, exact = true },
  ["Ratchet, The Barrens"] = { cont = 1, x = 1600 + 0.63*4200, y = 1200 + 0.37*7800 },
  ["Sun Rock Retreat, Stonetalon Mountains"] = { cont = 1, x = -1400 + 0.45*3000, y = 600 + 0.60*3200 },
  ["Thunder Bluff, Mulgore"] = { cont = 1, x = -600 + 0.47*800, y = 4400 + 0.50*600 },
},
hearth = { name = "The Crossroads", exact = true, cont = 1, x = 1600 + 0.52*4200, y = 1200 + 0.30*7800 } }
"""

if scenario in ("learned", "cooldown", "field"):
    rt.execute(LEARNED)
if scenario == "cooldown":
    rt.execute("HEARTH_CD = { NOW - 600, 3600 }")
if scenario == "field":
    rt.execute("PLAYER_MAP = 1413; PLAYER_POS = {0.40, 0.20}; ZONE = 'The Barrens'; SUBZONE = ''")
if scenario in ("gearhigh", "gearhigh_field"):
    rt.execute("GEAR[16] = { 'Worn Staff', 1, 'INVTYPE_2HWEAPON' }; GEAR[5] = nil; GEAR[7] = nil; GEAR[1] = nil")
if scenario == "gearhigh_field":
    rt.execute("PLAYER_MAP = 1413; PLAYER_POS = {0.40, 0.20}; ZONE = 'The Barrens'; SUBZONE = ''")
if scenario == "deaths":
    rt.execute("QuestRouteCharDB = { taxi = {}, deaths = { time() - 100, time() - 200 } }")

res = QR.Compute()
print(rows_text(res.rows))
if scenario in ("learned", "field"):
    print("\n----- COMPACT -----")
    print(rows_text(QR.RenderCompact(res.st, res.route, res.travel, res.verdict)))
if scenario == "export":
    print("\n----- EXPORT -----")
    print(QR.ExportText(res.st, res.route, res.travel, res.verdict, res.rows))
if scenario == "ui":
    S = G.SlashCmdList.QUESTROUTE
    for cmd in ["", "", "compact", "full", "copy", "refresh", "help", "reset", "mini", ""]:
        S(cmd)
    # pins: zone map, then a city map that refuses pins (should fall back to parent zone)
    QR.SetWaypoint(rt.eval("{ uiMap = 1413, zx = 48, zy = 5, label = 'Kadrak' }"))
    print("pin 1:", G.LAST_PIN.uiMapID, round(G.LAST_PIN.x, 3), round(G.LAST_PIN.y, 3), "supertrack:", G.SUPERTRACK)
    QR.SetWaypoint(rt.eval("{ uiMap = 1454, zx = 75, zy = 25, label = 'Rilli' }"))
    print("pin 2:", G.LAST_PIN.uiMapID, round(G.LAST_PIN.x, 3), round(G.LAST_PIN.y, 3))
    # events: taxi map learning, hearth bound, death, landing
    rt.execute("""
      GetTaxiMapID = function() return 1413 end
      C_TaxiMap = { GetAllTaxiNodes = function(m) return {
        { name = 'Crossroads, The Barrens', state = 0, position = { x = 0.515, y = 0.30 } },
        { name = 'Ratchet, The Barrens', state = 1, position = { x = 0.63, y = 0.37 } },
        { name = 'Camp Taurajo, The Barrens', state = 2, position = { x = 0.44, y = 0.59 } },
      } end }
      for _, f in ipairs(ALL_FRAMES) do
        local s = rawget(f, 'scripts'); local evts = rawget(f, 'evts')
        if evts and s.OnEvent then
          for _, e in ipairs({ 'PLAYER_LOGIN', 'TAXIMAP_OPENED', 'HEARTHSTONE_BOUND', 'PLAYER_DEAD', 'PLAYER_CONTROL_GAINED', 'ZONE_CHANGED', 'QUEST_LOG_UPDATE' }) do s.OnEvent(f, e) end
        end
      end
    """)
    names = sorted(k for k in G.QuestRouteCharDB.taxi.keys())
    print("learned flight paths:", names)
    h = G.QuestRouteCharDB.hearth
    print("hearth learned:", h and h.name, "deaths recorded:", len(G.QuestRouteCharDB.deaths))
    print("printed:\n" + strip(G.PRINTED or ""))
