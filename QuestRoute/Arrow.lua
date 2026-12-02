-- Headway: a compass arrow at the top of the screen pointing at the next stop
-- (or at your pin, if you set one). Read-only: it only reads your position and facing.

local _, ns = ...
local QR = ns.QR

local atan2, sqrt, pi, floor = math.atan2, math.sqrt, math.pi, math.floor
local frame, arrow, label, sub, hereIcon
local basis = {} -- per map: unit vectors for map-north and map-east in world coordinates

-- Directions are worked out in map terms (north and east as the map shows them), which
-- doesn't depend on how the game orders its world coordinates.
local function Basis(mapID)
  if basis[mapID] ~= nil then return basis[mapID] or nil end
  local c1, nx1, ny1 = QR.ToWorld(mapID, 0.5, 1)
  local c2, nx2, ny2 = QR.ToWorld(mapID, 0.5, 0)
  local c3, ex1, ey1 = QR.ToWorld(mapID, 0, 0.5)
  local c4, ex2, ey2 = QR.ToWorld(mapID, 1, 0.5)
  if not (c1 and c2 and c3 and c4) then basis[mapID] = false return nil end
  local nx, ny = nx2 - nx1, ny2 - ny1
  local ex, ey = ex2 - ex1, ey2 - ey1
  local nl, el = sqrt(nx * nx + ny * ny), sqrt(ex * ex + ey * ey)
  if nl == 0 or el == 0 then basis[mapID] = false return nil end
  basis[mapID] = { nx = nx / nl, ny = ny / nl, ex = ex / el, ey = ey / el }
  return basis[mapID]
end

QR.MapBasis = Basis

local function Short(name) return (name or "?"):match("^([^,]+)") or name end

-- The first leg of the trip to a stop: when the plan flies or hearths, the arrow leads you to the
-- flight master (or tells you to hearth) first. Once you've flown or hearthed, the route is planned
-- again from where you are, so the arrow moves on to the stop by itself.
local function FirstLeg(s, name)
  local t = s.travel
  if not t then return nil end
  if t.mode == "hearth" or t.mode == "hearth+fly" then
    return { hearth = true, label = "Use your Hearthstone",
      note = "to " .. ((QR.last and QR.last.st and QR.last.st.bind) or "your inn") .. ", then " .. name }
  end
  if t.mode == "fly" and t.from then
    local fm = QR.CharDB and QR.CharDB().taxi and QR.CharDB().taxi[t.from]
    if fm and fm.x then
      return { cont = fm.cont, x = fm.x, y = fm.y, label = "Flight master: " .. Short(t.from),
        note = "then fly to " .. Short(t.to) .. " for " .. name, arrive = "Talk to the flight master: fly to " .. Short(t.to) }
    end
  end
  return nil
end

-- What the arrow points at: your pin if you set one, else the first stop on the route.
-- Walking out of (or into) an enclosed valley: point at its exit first, not over the mountains.
-- Over real ground: the next turn of the walking route to the target. While the route from
-- where you are now is still being worked out, the last one to this target is followed.
local lastGround
local function GroundVia(p, t)
  if not QR.GroundRoute then return nil end
  local res = QR.GroundRoute(p, t)
  if res then
    lastGround = { x = t.x, y = t.y, via = res.via }
  elseif not (lastGround and lastGround.x == t.x and lastGround.y == t.y) then
    return nil
  end
  local via = lastGround.via
  if #via == 0 then return nil end
  local best, bi
  for i, v in ipairs(via) do
    local d = (v.x - p.x) ^ 2 + (v.y - p.y) ^ 2
    if not best or d < best then best, bi = d, i end
  end
  if res then bi = 1 elseif best < 40 * 40 then bi = bi + 1 end
  local v = via[bi]
  if not v then return nil end
  return { cont = v.cont, x = v.x, y = v.y, label = t.label, via = true, ground = true }
end

local function ViaExit(t)
  if not (t and t.x and QR.ViaPoints and QR.PlayerPosition) then return t end
  local p = QR.PlayerPosition()
  if not (p and p.x) then return t end
  if p.cont == t.cont then
    local g = GroundVia(p, t)
    if g then return g end
  end
  local via = QR.ViaPoints(p, t)
  local v = via and via[1]
  if not v then return t end
  local e = QR.EnclosureOf and (QR.EnclosureOf({ cont = p.cont, x = p.x, y = p.y }) or QR.EnclosureOf({ cont = t.cont, x = t.x, y = t.y }))
  local name = e and QR.enclosures[e] and QR.enclosures[e].name
  return { cont = v.cont, x = v.x, y = v.y, label = t.label, via = true,
    note = "via the " .. (name and (name .. " exit") or "exit") }
end

local ArrowTargetRaw
function QR.ArrowTarget()
  local t = ArrowTargetRaw()
  if t and not t.hearth and not t.arrive then return ViaExit(t) end
  return t
end

ArrowTargetRaw = function()
  local stops = QR.last and QR.last.route and QR.last.route.stops
  local s = stops and stops[1]
  local name
  if s then
    name = s.label
    if not name and s.items and s.items[1] and s.items[1].q then name = s.items[1].q.title end
    name = name or QR.MapName(s.uiMap) or "Next stop"
  end
  local a = QR.activePin
  if a and a.world then
    -- a pin on the next stop still gets the flight/hearth leg first
    local onNext = s and s.x and a.world.cont == s.cont and ((a.world.x - s.x) ^ 2 + (a.world.y - s.y) ^ 2) < 80 * 80
    if onNext then
      local leg = FirstLeg(s, a.label or name)
      if leg then return leg end
    end
    return { cont = a.world.cont, x = a.world.x, y = a.world.y, label = a.label or "Pinned stop", pinKind = a.kind,
      arrive = (a.kind == "sellJunk" and "Sell your junk here") or (a.kind == "flightMaster" and "Talk to the flight master") or nil,
      arriveIcon = (a.kind == "sellJunk" and "vendor") or (a.kind == "flightMaster" and "fly") or nil }
  end
  if s and s.x then
    local leg = FirstLeg(s, name)
    if leg then return leg end
    -- Killing or collecting over a wide area: lead to the nearest of the mobs or objects you
    -- still need, not to the middle of the stop (which can be behind you, or where nothing is).
    local p = QR.PlayerPosition and QR.PlayerPosition()
    local w, _, wq
    if QR.NearestWorkPoint then w, _, wq = QR.NearestWorkPoint(s, p) end
    if w then return { cont = w.cont, x = w.x, y = w.y, label = (wq and wq.title) or name, work = wq } end
    return { cont = s.cont, x = s.x, y = s.y, label = name }
  end
  return nil
end

-- The quest the arrow is leading you to: the first quest at the next stop (a planned
-- turn-in counts as its quest). nil for trainer, repair and other service stops.
function QR.ArrowQuest()
  local stops = QR.last and QR.last.route and QR.last.route.stops
  local s = stops and stops[1]
  -- if you pinned another stop, the arrow points there: use that stop's quest
  local a = QR.activePin
  if a and a.world and stops then
    for _, st in ipairs(stops) do
      if st.x and st.cont == a.world.cont and ((a.world.x - st.x) ^ 2 + (a.world.y - st.y) ^ 2) < 80 * 80 then s = st break end
    end
  end
  if not s then return nil end
  local best
  for _, it in ipairs(s.items or {}) do
    local q = it.q and (it.q.parentQ or it.q)
    if q and q.id then
      local info = { id = q.id, title = q.title, notInLog = it.q.bucket == "pickup" or nil,
        where = s.uiMap and { uiMap = s.uiMap, zx = s.zx, zy = s.zy } or nil }
      if not best then best = info end
      if not q.complete and it.q.bucket ~= "pickup" then return info end -- an objective to work on comes first
    end
  end
  return best
end

function QR.ArrowWanted()
  if QR.ContextHides and QR.ContextHides("arrow") then return false end
  return QR.Opt and QR.Opt("showArrow") and true or false
end

local function Hex(key)
  local p = QR.Palette and QR.Palette() or {}
  return p[key]
end

local function SetColor(tex, hex)
  if not hex then tex:SetVertexColor(1, 1, 1) return end
  tex:SetVertexColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
end

local elapsed = 0
local function Update(_, dt)
  elapsed = elapsed + (dt or 0)
  if elapsed < 0.05 then return end
  elapsed = 0

  hereIcon:Hide()
  if UnitOnTaxi and UnitOnTaxi("player") then arrow:Hide() label:SetText("") sub:SetText("") return end
  -- A pin you set somewhere other than the next stop (a vendor, say) leads, even while you're at the stop.
  local pinElsewhere
  do
    local a = QR.activePin
    local s1 = QR.last and QR.last.route and QR.last.route.stops and QR.last.route.stops[1]
    pinElsewhere = a and a.world and not (s1 and s1.x and s1.cont == a.world.cont
      and ((a.world.x - s1.x) ^ 2 + (a.world.y - s1.y) ^ 2) < 80 * 80)
  end
  local here = not pinElsewhere and QR.ArrivalChecklist and QR.ArrivalChecklist()
  if here then
    local nextItem, nextIcon
    for _, it in ipairs(here.items) do if not it.done then nextItem, nextIcon = it.text, it.icon break end end
    arrow:Hide()
    QR.SetIcon(hereIcon, nextItem and (nextIcon or "objective") or "check")
    if nextItem then
      label:SetText("|cff" .. (Hex("good") or "40ff40") .. "Here:|r " .. nextItem)
      sub:SetText((here.total > 1 and ((here.total - here.left) .. " of " .. here.total .. " done") or "") ..
        (here.nextName and ((here.total > 1 and "  -  " or "") .. "next: " .. here.nextName) or ""))
    else
      label:SetText("|cff" .. (Hex("good") or "40ff40") .. "All done here|r")
      sub:SetText(here.nextName and ("next: " .. here.nextName) or "")
    end
    return
  end
  local t = QR.ArrowTarget()
  if not t then
    arrow:Hide(); label:SetText("No route yet"); sub:SetText("Open /hw once")
    return
  end
  if t.hearth then
    arrow:Hide(); label:SetText(t.label); sub:SetText(t.note or "")
    return
  end
  local p = QR.PlayerPosition()
  local facing = GetPlayerFacing and GetPlayerFacing()
  if not (p and p.x and p.mapID and facing) then
    arrow:Hide(); label:SetText(t.label); sub:SetText("Direction unavailable here")
    return
  end
  if p.cont ~= t.cont then
    arrow:Hide(); label:SetText(t.label); sub:SetText("On another continent")
    return
  end
  local b = Basis(p.mapID)
  if not b then arrow:Hide(); label:SetText(t.label); sub:SetText("") return end

  local dx, dy = t.x - p.x, t.y - p.y
  local dist = sqrt(dx * dx + dy * dy)
  if dist < (QR.arrivalRadius or 100) and not t.via then
    arrow:Hide()
    if t.work then
      -- among the mobs or objects you need: say what's left to do, not "you're here"
      local q = t.work
      for _, lq in ipairs(QR.last and QR.last.st and QR.last.st.quests or {}) do if lq.id == q.id then q = lq break end end
      QR.SetIcon(hereIcon, "objective")
      label:SetText("|cff" .. (Hex("good") or "40ff40") .. "Here:|r " .. (q.title or t.label))
      sub:SetText(QR.ObjectivesLeft and QR.ObjectivesLeft(q) or "")
      return
    end
    QR.SetIcon(hereIcon, t.arriveIcon or (t.arrive and "fly") or "check")
    label:SetText(t.label)
    sub:SetText("|cff" .. (Hex("good") or "40ff40") .. (t.arrive or "You're here") .. "|r")
    return
  end
  local north = dx * b.nx + dy * b.ny
  local east = dx * b.ex + dy * b.ey
  local bearing = atan2(-east, north)   -- counterclockwise from north, like your facing
  local turn = bearing - facing
  -- ease toward the new direction instead of snapping (shortest way round)
  if arrow.shown and not (QR.Opt and QR.Opt("motion") == false) then
    local diff = ((turn - arrow.shown + pi) % (2 * pi)) - pi
    if math.abs(diff) < 2.5 then turn = arrow.shown + diff * 0.45 end
  end
  arrow.shown = turn
  arrow:SetRotation(turn)
  arrow:Show()

  -- Straight ahead: good color; behind you: warning color (shape tells it too).
  local off = math.abs(((turn + pi) % (2 * pi)) - pi)
  if off < pi / 6 then SetColor(arrow, Hex("good") or "40ff40")
  elseif off > 5 * pi / 6 then SetColor(arrow, Hex("warn") or "ff8040")
  else SetColor(arrow, Hex("mid") or "ffd200") end

  label:SetText(t.label)
  sub:SetText(string.format("%d yd", floor(dist + 0.5)) .. (t.note and ("  -  " .. t.note) or ""))
end

local function Build()
  if frame then return end
  frame = CreateFrame("Frame", "QuestRouteArrow", UIParent)
  frame:SetSize(180, 92)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  local pos = QuestRouteDB and QuestRouteDB.arrowPos
  if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else frame:SetPoint("TOP", UIParent, "TOP", 0, -60) end

  arrow = frame:CreateTexture(nil, "ARTWORK")
  arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
  arrow:SetSize(52, 52)
  arrow:SetPoint("TOP", 0, 0)
  -- When you're at the stop, the arrow gives way to an icon for what to do there.
  hereIcon = frame:CreateTexture(nil, "ARTWORK")
  hereIcon:SetSize(34, 34)
  hereIcon:SetPoint("CENTER", arrow, "CENTER", 0, 0)
  hereIcon:Hide()

  label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetPoint("TOP", arrow, "BOTTOM", 0, -2)
  label:SetWidth(240)
  sub = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sub:SetPoint("TOP", label, "BOTTOM", 0, -2)

  -- Shift-drag to move it.
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self.dragging = true; self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local a, _, b, x, y = self:GetPoint()
    QuestRouteDB = QuestRouteDB or {}
    QuestRouteDB.arrowPos = { a, b, x, y }
  end)
  -- Click: open the quest you're headed for in your quest log (a pick-up opens on the map).
  frame:SetScript("OnMouseUp", function(self, button)
    if self.dragging then self.dragging = nil return end
    if button ~= "LeftButton" or IsShiftKeyDown() then return end
    local q = QR.ArrowQuest()
    if q then
      if QR.UISound then QR.UISound("click") end
      QR.OpenQuest(q, false)
    end
  end)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Headway arrow")
    GameTooltip:AddLine("Points to your pinned stop, or the next stop on your route.", 1, 1, 1, true)
    local q = QR.ArrowQuest()
    if q then
      GameTooltip:AddLine("Click: open " .. (q.title or "the quest") .. (q.notInLog and " on the map" or " in your quest log") .. ".", 0.3, 0.7, 1, true)
    end
    GameTooltip:AddLine("Shift-drag to move. /hw arrow to hide.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame:SetScript("OnUpdate", function(self, dt)
    local ok, err = pcall(Update, self, dt)
    if not ok and QR.LogError then QR.LogError("arrow", err) end
  end)
end

function QR.UpdateArrowVisibility()
  if QR.ArrowWanted() then
    Build()
    frame:Show()
  elseif frame then
    frame:Hide()
  end
end

function QR.ArrowShown()
  return frame and frame:IsShown() or false
end

function QR.ToggleArrow()
  QR.SetOpt("showArrow", not QR.Opt("showArrow"))
  QR.UpdateArrowVisibility()
  print("|cff40ff40Headway:|r arrow " .. (QR.Opt("showArrow") and "shown" or "hidden") .. ".")
  if QR.RequestRefresh then QR.RequestRefresh() end
end
