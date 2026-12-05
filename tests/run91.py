# Picking Headway's own best zone in the chooser isn't a change of yours: no "your zone choice"
# under Your changes, nothing to undo. Picking any other zone is a change, undone by going back
# to the best pick (Sam, 4 Dec).
exec(open("run20.py").read().split('if sc == "route":')[0])
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  -- runway (levels of questing, QR.ZoneRunway): the Barrens carries you further than Stonetalon
  RUNWAY = { [1413] = 3, [1442] = 1.5 }
  QR.ZoneRunway = function(ui, st) local r = RUNWAY[ui] or 0; return r, (st.level or 15) + r, math.floor(r * 10) end
  QuestRouteDB.planEnabled = true
  QuestRouteCharDB.plan = nil
  SlashCmdList.QUESTROUTE('full')
  QR.last = QR.Compute()
  local list, best = QR.PlanZoneOptions(QR.last)
  local other
  for _, e in ipairs(list) do if e.uiMap ~= best.uiMap then other = e break end end
  tl('best pick: ' .. tostring(best.name) .. ', another: ' .. tostring(other and other.name))
  local function state(label)
    QR.last = QR.Compute()
    local foot = QR.StripColors(QuestRouteFrame.footer and QuestRouteFrame.footer.shown and QuestRouteFrame.footer.text.text or '(no footer)')
    tl(label .. ': plan ' .. tostring(QuestRouteCharDB.plan and QuestRouteCharDB.plan.name) ..
      ', a change of yours ' .. tostring(QuestRouteCharDB.plan and QuestRouteCharDB.plan.chosen or false) .. ' | footer: ' .. foot)
  end
  QR.SetPlanZone(other.uiMap)
  state('chose ' .. other.name)
  QR.SetPlanZone(best.uiMap)
  state('chose the best pick')
  QR.SetPlanZone(other.uiMap)
  QR.BestPlan()
  state('undo back to the best pick')
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
