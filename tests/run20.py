exec(open("run6.py").read().split('sc = sys.argv[1]')[0])
import sys
sc = sys.argv[1] if len(sys.argv) > 1 else "route"
rt.execute("""
  -- turn-in NPCs for the unfinished quests: Crossroads (Barrens 52, 30) and Ratchet
  local npcGet, qGet = LibQuestieDB.Npc.Get, LibQuestieDB.Quest.Get
  local extraNpc = { [209] = { name = "Thork", spawns = { [17] = { { 51.5, 30.3 } } } } }
  LibQuestieDB.Npc.Get = function(id, key) if extraNpc[id] then return extraNpc[id][key] end return npcGet(id, key) end
  local fin = { [1] = 209, [3] = 201, [4] = 209, [7] = 209, [8] = 209, [10] = 209, [11] = 207, [13] = 209, [14] = 201, [18] = 201 }
  LibQuestieDB.Quest.Get = function(id, key)
    if key == 'finishedBy' and fin[id] then return { { fin[id] } } end
    return qGet(id, key)
  end
  QuestRouteCore.ClearCache()
""")
if sc == "route":
    QR.Compute(); res = QR.Compute()
    out = show(res.rows).splitlines()
    i0 = next(i for i, l in enumerate(out) if l.startswith("QUEST ROUTE"))
    for l in out[:i0]:
        if l.startswith("Route XP"): print(l)
    for l in out[i0:]:
        if l.startswith("OTHER CONTINENT") or l.startswith("ZONES"): break
        if re.match(r"^\\d+\\. ", l) or "TURN IN" in l or "[CLICK]" in l: print(l)
elif sc in ("check", "budget"):
    if sc == "budget": QR.SetOpt("budget", 30)
    QR.Compute(); res = QR.Compute()
    print("stops kept:", len(res.route.stops), "| cut:", len(res.route.cut) if res.route.cut else 0, "| time:", QR.FormatTime(res.travel.routeTime))
    print(rt.execute("""
      local r = QuestRouteCore.last and QuestRouteCore.last.route or ...
      return nil
    """) if False else "")
    print(rt.eval("""function(res)
      local stops = res.route.stops
      local pos, workAt = {}, {}
      for i, s in ipairs(stops) do
        for _, it in ipairs(s.items or {}) do
          if it.q.projected then pos[it.q.id] = i elseif it.q.bucket == 'active' then workAt[it.q.id] = i end
        end
      end
      local bad, n = {}, 0
      for id, i in pairs(pos) do
        n = n + 1
        if workAt[id] and workAt[id] > i then bad[#bad+1] = id end
      end
      local orphans = 0
      for id in pairs(pos) do if not workAt[id] then orphans = orphans + 1 end end
      return 'planned turn-ins: ' .. n .. ' | before their quest work: ' .. #bad .. ' | without their quest work on the route: ' .. orphans
    end""")(res))
