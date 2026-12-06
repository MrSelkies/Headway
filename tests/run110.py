exec(open("run20.py").read().split('if sc == "route":')[0])
# Skipping and hiding from the tracker (Sam, 5 Dec): right-click its lines as in the full window.
print(rt.eval("""function()
  local QR = QuestRouteCore
  local res = QR.Compute()
  local rows = QR.RenderCompact(res.st, res.route, res.travel, res.verdict, res.dungeons)
  local out = {}
  local menu
  QR.ContextMenu = function(items) menu = {}; for _, i in ipairs(items) do menu[#menu + 1] = i.label end end
  for _, row in ipairs(rows) do
    local t = QR.StripColors(row.text or '')
    local how = row.quest and 'quest menu' or (row.onRightClick and 'stop menu') or 'nothing'
    menu = nil
    if row.onRightClick then row.onRightClick() end
    out[#out + 1] = t .. '  [right-click: ' .. how .. (menu and (': ' .. table.concat(menu, ', ')) or '') .. ']'
  end
  return table.concat(out, '\\n')
end""")())
