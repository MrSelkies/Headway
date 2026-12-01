exec(open("run6.py").read().split('sc = sys.argv[1]')[0])
rt.execute("""
  LOG = {}
  local scales = {}
  local orig = CreateFrame
  SlashCmdList.QUESTROUTE("full")
  local f = QuestRouteFrame
  local set = rawget(f, 'SetScale')
  local last
  f.SetScale = function(self, s) last = s end
  QuestRouteCore.SetOpt('uiScale', 125)
  LOG[#LOG+1] = 'after setting 125%: main window scale = ' .. tostring(last)
  local ok, err = pcall(function() SlashCmdList.QUESTROUTE("compact"); QuestRouteCore.Refresh() end)
  LOG[#LOG+1] = 'compact ok: ' .. tostring(ok) .. ' ' .. tostring(err) .. ' | UIScale() = ' .. QuestRouteCore.UIScale()
""")
L = G.LOG
print("\n".join(L[i] for i in range(1, len(L) + 1)))
