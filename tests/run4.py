import sys, lupa.lua51 as l
ADDON = "../QuestRoute/"
def setup(with_lib):
    rt = l.LuaRuntime(unpack_returned_tuples=True)
    def load(path, *args):
        src = open(path, encoding="utf-8").read()
        return rt.eval("function(s, n) local f, e = loadstring(s, n); if not f then error(e) end; return f end")(src, path)(*args)
    for f in ["mock.lua", "uistub.lua", "mock2.lua", "mock3.lua", "mock4.lua"]: load("" + f)
    rt.execute("""
      Minimap = CreateFrame("Minimap")
      Minimap.GetWidth = function() return 140 end
      Minimap.GetCenter = function() return 500, 500 end
      Minimap.GetEffectiveScale = function() return 1 end
      function GetCursorPosition() return 600, 500 end
      math.atan2 = math.atan2 or function(y, x) return math.atan(y / x) end
    """)
    if with_lib:
        rt.execute("""
          local libs = {}
          libs["LibDataBroker-1.1"] = { NewDataObject = function(self, name, t) LDB_OBJ = t; return t end }
          libs["LibDBIcon-1.0"] = { Register = function(self, name, obj, db) DBI_REG = name end,
            Hide = function(self, n) DBI_HIDDEN = true end, Show = function(self, n) DBI_HIDDEN = false end }
          function LibStub(name, silent) return libs[name] end
        """)
    ns = rt.table()
    for f in ["Core.lua", "Options.lua", "XP.lua", "DungeonXP.lua", "DungeonKillXP.lua", "Travel.lua", "Gear.lua", "Services.lua", "GearScout.lua", "Pickup.lua", "Learn.lua", "Chains.lua", "ClassQuests.lua", "Dungeon.lua", "Abandon.lua", "Zones.lua", "PathData.lua", "ZonePlan.lua", "Budget.lua", "Plan.lua", "Steps.lua", "Moments.lua", "Comfort.lua", "Integration.lua", "Help.lua", "TalentBuilds.lua", "Talents.lua", "Supplies.lua", "SpellData.lua", "Training.lua", "Session.lua", "Party.lua", "Alts.lua", "Skin.lua", "Render.lua", "MapRoute.lua", "UI.lua", "Minimap.lua"]:
        load(ADDON + f, "QuestRoute", ns)
    rt.execute("""
      for _, f in ipairs(ALL_FRAMES) do
        local s = rawget(f, 'scripts'); local e = rawget(f, 'evts')
        if e and e.PLAYER_LOGIN and s.OnEvent then s.OnEvent(f, 'PLAYER_LOGIN') end
      end
    """)
    return rt
G = None
# --- with LibDBIcon (Questie loaded)
rt = setup(True); G = rt.globals(); QR = G.QuestRouteCore
print("LibDBIcon path: registered =", G.DBI_REG, "| own button created =", G.QuestRouteMinimapButton is not None)
obj = G.LDB_OBJ
print("tracker shown at login:", rt.eval("QuestRouteCompact ~= nil and QuestRouteCompact:IsShown()"))
obj.OnClick(None, "LeftButton"); print("left-click hides the tracker:", rt.eval("not QuestRouteCompact:IsShown()"))
obj.OnClick(None, "RightButton"); print("right-click opens the full window:", rt.eval("QuestRouteFrame ~= nil and QuestRouteFrame:IsShown()"))
obj.OnClick(None, "MiddleButton")
print("middle-click opens options:", rt.eval("QuestRouteOptions and QuestRouteOptions:IsShown()"), "| copy window:", rt.eval("QuestRouteCopy and QuestRouteCopy:IsShown()"))
lines = []
tt = rt.eval("{ AddLine = function(self, s) TT = (TT or '') .. s .. '\\n' end }")
obj.OnTooltipShow(tt); print("tooltip:\n  " + G.TT.strip().replace("\n", "\n  "))
G.SlashCmdList.QUESTROUTE("minimap"); print("/qr minimap hides:", G.DBI_HIDDEN)
G.SlashCmdList.QUESTROUTE("minimap"); print("/qr minimap shows again:", G.DBI_HIDDEN == False)
# --- without libraries
rt = setup(False); G = rt.globals()
b = G.QuestRouteMinimapButton
print("\nOwn-button path: created =", b is not None)
rt.execute("local b = QuestRouteMinimapButton; b.scripts.OnDragStart(b); b.scripts.OnUpdate(b); b.scripts.OnDragStop(b)")
print("dragged to angle:", G.QuestRouteDB.minimap.minimapPos)
rt.execute("QuestRouteMinimapButton.scripts.OnClick(QuestRouteMinimapButton, 'LeftButton')")
print("click hides the tracker:", rt.eval("not QuestRouteCompact:IsShown()"))
rt.execute("QuestRouteMinimapButton.scripts.OnClick(QuestRouteMinimapButton, 'LeftButton')")
print("click again shows it:", rt.eval("QuestRouteCompact:IsShown()"))
