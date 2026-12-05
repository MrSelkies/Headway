import re, sys
import lupa.lua51 as l
ADDON = "../QuestRoute/"
rt = l.LuaRuntime(unpack_returned_tuples=True)
G = rt.globals()
def load(path, *args):
    src = open(path, encoding="utf-8").read()
    return rt.eval("function(s, n) local f, e = loadstring(s, n); if not f then error(e) end; return f end")(src, path)(*args)
def strip(s): return re.sub(r"\|c[0-9a-fA-F]{8}", "", s).replace("|r", "")
def rows_text(rows, start_pat=None):
    out, on = [], start_pat is None
    for i in range(1, len(rows) + 1):
        r = rows[i]; t = strip(r.text)
        if start_pat and t.startswith(start_pat): on = True
        if on: out.append(t + (" [PIN]" if r.pin else "") + (" [CLICK]" if r.quest else ""))
    return "\n".join(out)
for f in ["mock.lua", "uistub.lua", "mock2.lua", "mock3.lua", "mock4.lua"]: load("" + f)
ns = rt.table()
for f in ["Core.lua", "Options.lua", "XP.lua", "DungeonXP.lua", "DungeonKillXP.lua", "Travel.lua", "Gear.lua", "Services.lua", "GearScout.lua", "Pickup.lua", "Learn.lua", "Chains.lua", "ClassQuests.lua", "Dungeon.lua", "Abandon.lua", "Zones.lua", "PathData.lua", "ZonePlan.lua", "Budget.lua", "Plan.lua", "Steps.lua", "Moments.lua", "Comfort.lua", "Integration.lua", "Help.lua", "TalentBuilds.lua", "Talents.lua", "Supplies.lua", "SpellData.lua", "Training.lua", "Session.lua", "Party.lua", "Alts.lua", "Skin.lua", "Render.lua", "MapRoute.lua", "UI.lua"]: load(ADDON + f, "QuestRoute", ns)
QR = G.QuestRouteCore
sc = sys.argv[1] if len(sys.argv) > 1 else "base"
if sc == "grouped": rt.execute("GROUPED, GROUPSIZE = true, 4")
if sc == "outgrown": rt.execute("function UnitLevel() return 27 end")
if sc == "low": rt.execute("function UnitLevel() return 14 end; GUILD = { { 'Burnin-Realm', 14 } }")
QR.Compute()                     # first call starts the dungeon index (runs instantly in tests)
res = QR.Compute()
if sc in ("base", "grouped", "outgrown", "low"):
    print(rows_text(res.rows, "DUNGEONS"))
    print("\n--- compact ---")
    print(rows_text(QR.RenderCompact(res.st, res.route, res.travel, res.verdict, res.dungeons)))
if sc == "ui":
    S = G.SlashCmdList.QUESTROUTE
    for c in ["", "compact", "full", "copy"]: S(c)
    pin = rt.eval("{ uiMap = 1413, zx = 48, zy = 5 }")
    QR.TogglePin(pin, "LeftButton"); print("after click 1: active =", QR.IsPinActive(pin), "map pin set =", G.LAST_PIN is not None)
    QR.TogglePin(pin, "LeftButton"); print("after click 2: active =", QR.IsPinActive(pin), "map pin set =", G.LAST_PIN is not None)
    QR.TogglePin(pin, "LeftButton"); QR.TogglePin(rt.eval("{ uiMap = 1413, zx = 60, zy = 54 }"), "RightButton")
    print("right-click removes:", G.LAST_PIN is None, "| active:", QR.IsPinActive(pin))
    QR.TogglePin(pin, "LeftButton"); rt.execute("LAST_PIN = nil")   # player removes it on the map themselves
    print("pin removed on the map -> button resets:", QR.IsPinActive(pin) == False)
    QR.OpenQuest(rt.eval("{ id = 8, title = 'Hezrul' }"), False); print("click:", G.OPENED)
    QR.OpenQuest(rt.eval("{ id = 8, title = 'Hezrul' }"), True); print("shift-click:", G.OPENED)
    rt.execute("C_Map.OpenWorldMap = function(m) OPENED = 'worldmap:' .. m end")
    QR.OpenQuest(rt.eval("{ id = 31, title = 'Serpentbloom', notInLog = true, where = { uiMap = 1413, zx = 46, zy = 36 } }"), False); print("click not-in-log quest:", G.OPENED)
    rt.execute("function InCombatLockdown() return true end"); rt.execute("OPENED = nil")
    QR.OpenQuest(rt.eval("{ id = 8 }"), False); print("in combat:", G.OPENED, "|", strip(G.PRINTED.strip().splitlines()[-1]))
if len(sys.argv) > 1 and sys.argv[1] == "top":
    res = G.QuestRouteCore.Compute()
    for i in range(1, 6): print(strip(res.rows[i].text) + (" [PIN]" if res.rows[i].pin else ""))
