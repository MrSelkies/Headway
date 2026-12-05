import re, sys, lupa.lua51 as l
ADDON = "../QuestRoute/"
FILES = ["Core.lua", "Options.lua", "XP.lua", "DungeonXP.lua", "DungeonKillXP.lua", "MapData.lua", "Travel.lua", "Gear.lua", "Services.lua", "GearScout.lua", "Pickup.lua", "Learn.lua", "Chains.lua", "ClassQuests.lua", "Dungeon.lua",
         "Abandon.lua", "Zones.lua", "PathData.lua", "ZonePlan.lua", "LegacyData.lua", "Legacy.lua", "Budget.lua", "Plan.lua", "Steps.lua", "Moments.lua", "Comfort.lua", "Integration.lua", "Help.lua", "TalentBuilds.lua", "Talents.lua", "Supplies.lua", "SpellData.lua", "Training.lua", "Session.lua", "Party.lua", "Alts.lua", "Skin.lua", "Render.lua", "MapRoute.lua", "UI.lua", "Minimap.lua"]
rt = l.LuaRuntime(unpack_returned_tuples=True); G = rt.globals()
# Random picks (greetings) always take the first choice, so results match on every machine.
rt.execute("math.random = function(m, n) if n then return m end return 1 end")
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
ns = rt.table()
for f in FILES: load(ADDON + f, "QuestRoute", ns)
QR = G.QuestRouteCore
# Legacy progress is read in the background in game; the tests read it at once.
rt.execute('QuestRouteCore.legacySync = true')
# The mock world's quest IDs are made up and clash with real ones (its Ziz Fizziks is quest 17, a
# real Uldaman quest): Forever's dungeon quest XP (DungeonXP.lua) is tested apart, in run104.
rt.execute('QuestRouteCore.realDungeonQuestXP = QuestRouteCore.dungeonQuestXP; QuestRouteCore.dungeonQuestXP = {}')
rt.execute("""
  QuestRouteCharDB = { taxi = {}, deaths = {}, lastTrained = 16 }
  -- (the tests open the windows they look at themselves: no tracker at login; run4 checks that)
  QuestRouteDB = QuestRouteDB or {}; QuestRouteDB.mode = QuestRouteDB.mode or "none"
  for _, f in ipairs(ALL_FRAMES) do
    local s = rawget(f, 'scripts'); local e = rawget(f, 'evts')
    if e and e.PLAYER_LOGIN and s.OnEvent then s.OnEvent(f, 'PLAYER_LOGIN') end
  end
""")
sc = sys.argv[1] if len(sys.argv) > 1 else "route"
if sc == "route":
    QR.Compute(); res = QR.Compute()
    print(show(res.rows, 60))
elif sc == "party":
    rt.execute("GROUPED, GROUPSIZE = true, 2")
    ev = rt.eval("(function() for _, f in ipairs(ALL_FRAMES) do local e = rawget(f, 'evts'); if e and e.CHAT_MSG_ADDON then return f end end end)()")
    ev.scripts.OnEvent(ev, "CHAT_MSG_ADDON", "QuestRoute1", "P8:0/1,13:0/1", "PARTY", "Julie-Realm")
    ev.scripts.OnEvent(ev, "CHAT_MSG_ADDON", "QuestRoute1", "E99:1/1", "PARTY", "Julie-Realm")
    ev.scripts.OnEvent(ev, "CHAT_MSG_ADDON", "QuestRoute1", "R", "PARTY", "Julie-Realm")
    QR.Compute(); res = QR.Compute()
    for t in show(res.rows).splitlines():
        if "Julie" in t or t.startswith("Party"): print(t)
    sent = G.SENT
    print("our broadcast when asked:", [sent[i] for i in range(1, len(sent) + 1)][-1][:80], "...")
elif sc == "pace":
    rt.execute("NOW = 200000; QR_XP = 13966; function UnitXP() return QR_XP end")
    QR.OnXPUpdate()
    for i in range(1, 7):
        rt.execute(f"NOW = 200000 + {i} * 120; QR_XP = 13966 + {i} * 400")
        QR.OnXPUpdate()
    p = QR.Pace(); print("pace: %.0f xp/hour, level in %s" % (p.perHour, QR.FormatTime(p.toLevel)))
    QR.Compute(); res = QR.Compute()
    print([strip(res.rows[i].text) for i in range(1, 4)])
elif sc == "options":
    QR.SetOpt("palette_cb", True); print("color-blind palette on:", G.QuestRouteDB.opts.palette, "| red is now", QR.colorHex.red)
    QR.SetOpt("fontSize", "large"); print("font:", QR.FontObject())
    QR.SetOpt("showPickups", False); res = QR.Compute()
    print("pick-ups hidden when turned off:", "PICK UP" not in show(res.rows))
    QR.SetOpt("gearHigh", 3.5); print("gear threshold applied:", QR.gearRules.high)
    QR.ShowOptions(); print("options window opens:", rt.eval("QuestRouteOptions:IsShown()"))
elif sc == "alts":
    rt.execute("""QuestRouteDB = QuestRouteDB or {}; QuestRouteDB.chars = { ["Shadowstep-Realm"] = { name = "Shadowstep", realm = "Realm",
      class = "Rogue", level = 12, xp = 2000, xpMax = 6000, rested = 600, resting = true, zone = "Durotar", time = time() - 8 * 3600,
      nextStop = "Durotar 52, 43", nextQuest = "Vile Familiars" } }""")
    QR.Compute(); QR.last = QR.Compute(); QR.SaveCharacter(True)
    print(show(QR.AltRows()))
elif sc == "advance":
    rt.execute("C_Map.CanSetUserWaypointOnMap = function() return true end")
    G.SlashCmdList.QUESTROUTE("full")
    QR.last = QR.Compute()
    QR.PinNext(); a = G.QR_ACTIVE = QR.activePin
    first = QR.last.route.stops[1]
    print("pinned first stop:", QR.MapName(first.uiMap), round(first.zx), round(first.zy), "| kind:", first.kind)
    # turn in / finish whatever is at the first stop, and stand on it
    rt.execute("""
      local s = QuestRouteCore.last.route.stops[1]
      if s.kind == "trainer" then QuestRouteCharDB.lastTrained = 18 end
      if s.kind == "repair" then DURABILITY[5] = { 100, 100 } end
      for _, it in ipairs(s.items or {}) do
        for i = #LOG, 1, -1 do if LOG[i][4] == it.q.id then table.remove(LOG, i) end end
      end
      for ui, m in pairs(MAPS) do if ui == s.uiMap then PLAYER_MAP = ui; PLAYER_POS = { s.zx / 100, s.zy / 100 } end end
    """)
    G.QuestRouteCore.Refresh()
    b = QR.activePin
    print("after finishing it, pin moved:", b is not None and b.key != a.key, "| new pin:", b and b.label)
elif sc == "keys":
    for fn in ["ToggleMain", "ToggleCompact", "ShowCopy", "PinNext", "ShowAlts", "ShowOptions"]:
        print(fn, "exists:", QR[fn] is not None)
    print("binding names:", G.BINDING_HEADER_QUESTROUTE, "/", G.BINDING_NAME_QUESTROUTE_PINNEXT)
if sc in ("advdebug",):
    rt.execute("C_Map.CanSetUserWaypointOnMap = function() return true end")
    G.SlashCmdList.QUESTROUTE("full")
    QR.last = QR.Compute(); QR.PinNext(); a = QR.activePin
    print("pin via", a and a.via, "world", a and a.world and (a.world.cont, a.world.x, a.world.y), "kind", a and a.kind)
    rt.execute("QuestRouteCharDB.lastTrained = 18; local s = QuestRouteCore.last.route.stops[1]; PLAYER_MAP = s.uiMap; PLAYER_POS = { s.zx/100, s.zy/100 }")
    res = QR.Compute(); p = res.st.player
    print("player", p.cont, p.x, p.y, "dist", QR.Dist(p, a.world), "first stop now", res.route.stops[1].kind, res.route.stops[1].label)
    print("activePin after Compute:", QR.activePin is not None)
if sc == "advance":
    b = QR.activePin
    rt.execute("""
      local a = QuestRouteCore.activePin
      for i = #LOG, 1, -1 do if a.ids[LOG[i][4]] then table.remove(LOG, i) end end
      LOG[#LOG + 1] = { "Orgrimmar Errand", 17, false, 102, false, 0, { { "0/1 Errand", false } } }
      PLAYER_MAP = 1454; PLAYER_POS = { a.world and 0.75 or 0, 0.25 }
    """)
    G.QuestRouteCore.Refresh(); c = QR.activePin
    print("quest stop done, pin moved again:", c is not None and c.key != b.key, "| now:", c and c.label)
    # Pin should NOT move while the stop still has work
    rt.execute("PLAYER_MAP = 1413; PLAYER_POS = { 0.10, 0.90 }")
    G.QuestRouteCore.Refresh(); print("far away: pin unchanged:", QR.activePin.key == c.key)
if sc == "pvp":
    rt.execute("""
      local Q = { [801] = { name = "Tagged Skirmish" }, [802] = { name = "Sorted PvP", zoneOrSort = -25 },
        [803] = { name = "Flagged Raid", questFlags = 8192 }, [804] = { name = "Call to Arms: Warsong Gulch" },
        [805] = { name = "Normal Neighbor" } }
      for id, q in pairs(Q) do q.requiredLevel = 15; q.questLevel = 18; q.startedBy = { { 302 } } end
      local qg = LibQuestieDB.Quest.Get
      LibQuestieDB.Quest.Get = function(id, key) if Q[id] then return Q[id][key] end; return qg(id, key) end
      local imp = QuestieLoader.ImportModule
      QuestieLoader.ImportModule = function(self, name)
        local m = imp(self, name)
        if name == "QuestieDB" then m = m or {}; m.IsPvPQuest = function(id) return id == 801 end end
        if name == "AvailableQuests" then for id in pairs(Q) do m.__availableQuests[id] = true end end
        return m
      end
      QuestRouteCore.ClearPickupCache()
    """)
    def picks():
        out = []
        for t in show(QR.Compute().rows).splitlines():
            if "PICK UP" in t: out.append(t.split("]")[1].split("+")[0].strip())
        return out
    print("skip on :", picks())
    QR.SetOpt("skipPvP", False); QR.ClearCache()
    print("skip off:", picks())
