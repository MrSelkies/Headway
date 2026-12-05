exec(open("run20.py").read().split('if sc == "route":')[0])
# 4.0 step control (#31): skip or hide one quest (not its whole stop); whatever needs it goes too;
# skips last until you log out (a /reload keeps them); hidden quests until you unhide them;
# "Your changes" lists them with an undo each, and resets the route.
rt.execute("""
  TL = {}
  local function tl(s) TL[#TL+1] = s end
  local ok, e = pcall(function()
  local QR = QuestRouteCore
  QuestRouteCharDB.skips, QuestRouteCharDB.hidden = nil, nil
  local function onRoute(id)
    for _, s in ipairs(QR.last.route.stops) do for _, it in ipairs(s.items or {}) do if it.q.id == id then return true end end end
    return false
  end
  QR.Refresh()
  -- a stop with more than one quest
  local stop, a, b
  for _, s in ipairs(QR.last.route.stops) do
    local ids = {}
    for _, it in ipairs(s.items or {}) do if it.q.id and not it.q.projected then ids[#ids + 1] = it.q end end
    if #ids >= 2 then stop, a, b = s, ids[1], ids[2] break end
  end
  tl('a stop with ' .. tostring(a and a.title) .. ' and ' .. tostring(b and b.title))
  -- the menu: skip or hide this one quest, and what else drops out with it
  local qc = QR.QuestChain
  QR.QuestChain = function(id) if id == a.id then return { count = 2 } end return nil end
  local items
  local cm = QR.ContextMenu
  QR.ContextMenu = function(list) items = list end
  QR.QuestMenu({ id = a.id, title = a.title, level = a.level }, stop)
  QR.ContextMenu, QR.QuestChain = cm, qc
  for _, it in ipairs(items) do tl('  menu: ' .. it.label .. (it.desc and (' (' .. it.desc .. ')') or '')) end
  QR.SkipQuest(a.id, a.title)
  tl('skipped one: ' .. a.title .. ' on route ' .. tostring(onRoute(a.id)) .. ', ' .. b.title .. ' on route ' .. tostring(onRoute(b.id)))
  -- a /reload keeps it; a fresh login clears it
  local function enter(initial) for _, f in ipairs(ALL_FRAMES) do local ev = rawget(f, 'evts'); if ev and ev.PLAYER_ENTERING_WORLD and f.scripts.OnEvent then f.scripts.OnEvent(f, 'PLAYER_ENTERING_WORLD', initial, not initial) end end end
  enter(false); QR.Refresh()
  tl('after /reload: skipped still ' .. tostring(QR.IsSkippedQuest({ id = a.id })))
  -- hide the other: until you unhide it, even across a login; the quest log says so
  QR.HideQuest(b.id, b.title)
  enter(true); QR.Refresh()
  tl('after a fresh login: skip cleared ' .. tostring(not QR.IsSkippedQuest({ id = a.id })) .. ', hidden kept ' .. tostring(QR.IsHiddenQuest({ id = b.id })) ..
    ', on route ' .. tostring(onRoute(b.id)))
  tl('quest log note: ' .. tostring(QR.QuestStatus(b.id)))
  -- Your changes: the line, the list, undo, reset
  QR.SkipQuest(a.id, a.title)
  QR.Refresh()
  -- the footer (a bar along the bottom of the window), only there when something changed
  SlashCmdList.QUESTROUTE("full")
  QR.UpdateFooter(QR.last)
  local foot = QuestRouteFooter
  tl('footer: ' .. tostring(foot.shown and QR.StripColors(rawget(foot.text, 'text') or '?')))
  foot.scripts.OnClick(foot)
  local function cards()
    local t = {}
    for _, c in ipairs(QR.changesCards) do if c.shown then t[#t + 1] = QR.StripColors(rawget(c.title, 'text') or '?') end end
    return table.concat(t, ' | ')
  end
  tl('window: ' .. cards())
  local reset = QuestRouteYourChanges and rawget(QuestRouteYourChanges, 'reset')
  reset.scripts.OnClick(reset)
  tl('reset once: ' .. tostring(rawget(reset.text, 'text')) .. ' | still skipped ' .. tostring(QR.IsSkippedQuest({ id = a.id })))
  reset.scripts.OnClick(reset)
  tl('reset twice: skipped ' .. tostring(QR.IsSkippedQuest({ id = a.id })) .. ', hidden kept ' .. tostring(QR.IsHiddenQuest({ id = b.id })) .. ' | window: ' .. cards())
  local card = QR.changesCards[1]
  card.scripts.OnClick(card)
  tl('undo the hide: hidden ' .. tostring(QR.IsHiddenQuest({ id = b.id })) .. ', on route ' .. tostring(onRoute(b.id)) .. ' | window: ' .. cards())
  QR.UpdateFooter(QR.last)
  tl('nothing changed: footer shown ' .. tostring(foot.shown))
  end)
  if not ok then TL[#TL+1] = 'ERROR: ' .. tostring(e) end
""")
for l in rt.eval("TL").values(): print(l)
