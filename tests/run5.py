import re, sys, lupa.lua51 as l
ADDON = "../QuestRoute/"
rt = l.LuaRuntime(unpack_returned_tuples=True); G = rt.globals()
def load(path, *args):
    src = open(path, encoding="utf-8").read()
    return rt.eval("function(s, n) local f, e = loadstring(s, n); if not f then error(e) end; return f end")(src, path)(*args)
def strip(s): return re.sub(r"\|c[0-9a-fA-F]{8}", "", s).replace("|r", "")
for f in ["mock.lua", "uistub.lua", "mock2.lua", "mock3.lua", "mock4.lua"]: load("" + f)
# Extra log entries: a gray quest, a finished breadcrumb, a far-above-level quest
rt.execute("""
  table.insert(LOG, 2, { "Lazy Peons", 8, false, 80, false, 0, { { "0/5 Peons Awoken", false } } })
  table.insert(LOG, 3, { "The Warsong Reports", 19, false, 81, false, 0, { { "Report to Kadrak", false } } })
  table.insert(LOG, 4, { "Into the Sunken Temple", 26, false, 82, false, 0, { { "0/1 Atal'ai Tablet", false } } })
  local qg = LibQuestieDB.Quest.Get
  LibQuestieDB.Quest.Get = function(id, key)
    if id == 81 and key == "breadcrumbForQuestId" then return 99 end
    if id == 99 and key == "name" then return "Warsong Supplies" end
    return qg(id, key)
  end
  Questie.db.char.complete = { [99] = true }
  MAX_QUESTS = 40
""")
ns = rt.table()
for f in ["Core.lua", "Options.lua", "XP.lua", "DungeonXP.lua", "DungeonKillXP.lua", "Travel.lua", "Gear.lua", "Services.lua", "GearScout.lua", "Pickup.lua", "Learn.lua", "Chains.lua", "ClassQuests.lua", "Dungeon.lua", "Abandon.lua", "Zones.lua", "PathData.lua", "ZonePlan.lua", "Budget.lua", "Plan.lua", "Steps.lua", "Moments.lua", "Comfort.lua", "Integration.lua", "Help.lua", "TalentBuilds.lua", "Talents.lua", "Supplies.lua", "SpellData.lua", "Training.lua", "Session.lua", "Party.lua", "Alts.lua", "Skin.lua", "Render.lua", "MapRoute.lua", "UI.lua", "Minimap.lua"]:
    load(ADDON + f, "QuestRoute", ns)
QR = G.QuestRouteCore
if len(sys.argv) > 1 and sys.argv[1] == "full":
    rt.execute("MAX_QUESTS = 30")
if len(sys.argv) > 1 and sys.argv[1] == "outgrown":
    rt.execute("function UnitLevel() return 27 end")
QR.Compute(); res = QR.Compute()
rows = [strip(res.rows[i].text) + (" [CLICK]" if res.rows[i].quest else "") for i in range(1, len(res.rows) + 1)]
for t in rows:
    if t.startswith("Quest log"): print(t)
on = False
for t in rows:
    if t.startswith("ABANDON"): on = True
    elif on and t == "": break
    if on: print(t)
if len(sys.argv) > 1 and sys.argv[1] == "resize":
    G.SlashCmdList.QUESTROUTE("full")
    rt.execute("""
      local f = QuestRouteFrame
      f.GetWidth = function() return 800 end; f.GetHeight = function() return 600 end
      f.scripts.OnSizeChanged(f)
      SIZE_OK = true
    """)
    grip = rt.eval("""(function() for _, f in ipairs(ALL_FRAMES) do local s = rawget(f, 'scripts')
      if s and s.OnMouseDown and s.OnMouseUp and rawget(f,'kind') == 'Button' then return f end end end)()""")
    grip.scripts.OnMouseDown(grip, "LeftButton"); grip.scripts.OnMouseUp(grip)
    print("\\nresize: re-wrapped without errors =", G.SIZE_OK, "| saved size =", list(G.QuestRouteDB.size.values()))
    G.SlashCmdList.QUESTROUTE("reset"); print("reset clears size:", G.QuestRouteDB.size is None)
