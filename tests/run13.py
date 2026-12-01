# The world map loads late (after login): the overlay must set itself up when it appears.
import sys
src = open("run6.py").read().split('sc = sys.argv[1]')[0]
src = src.replace('"mock4.lua"]', '"mock4.lua", "mock5.lua"]')
src = src.replace('ns = rt.table()', 'rt.execute("SAVED_WMF = WorldMapFrame; WorldMapFrame = nil")\nns = rt.table()', 1)
exec(src)
LEARNED = open("run2.py").read().split('LEARNED = """')[1].split('"""')[0]
rt.execute(LEARNED)
rt.execute("QuestRouteCore.last = QuestRouteCore.Compute()")
rt.execute("QuestRouteCore.DrawMapRoute()")
print("before the map loads: overlay exists =", G.OVERLAY is not None)
rt.execute("WorldMapFrame = SAVED_WMF; QuestRouteCore.DrawMapRoute()")
L = G.LINES
print("after the map loads: overlay exists =", G.OVERLAY is not None, "| lines drawn:", sum(1 for i in range(1, len(L) + 1) if L[i].shown))
