-- Headway: turns the route, travel advice and gear verdict into text rows.
-- Rows are { text = "...", pin = { uiMap, zx, zy, label } } so the window can add Pin buttons.

local _, ns = ...
local QR = ns.QR
local floor = math.floor

local function C(hex, s) return "|cff" .. hex .. s .. "|r" end
QR.Color = C

local GOLD, GREY, ORANGE, GREEN, MID = "ffd100", "9d9d9d", "ff8040", "40ff40", MID
local function UsePalette()
  local p = QR.Palette and QR.Palette()
  if p then GOLD, GREY, ORANGE, GREEN, MID = p.gold, p.dim, p.warn, p.good, p.mid end
end
QR.UsePalette = UsePalette

-- Cards: a section of the window with a title, a summary shown when folded, and its rows.
-- The text of the header row is kept for the plain-text export.
local function CardClose(rows)
  if rows._open then rows[#rows + 1] = { kind = "cardend", text = "" }; rows._open = nil end
end
local function CardOpen(rows, key, title, text, summary, accent)
  CardClose(rows)
  rows[#rows + 1] = { kind = "card", key = key, title = title, text = text, summary = summary, accent = accent }
  rows._open = key
end
QR.CardOpen, QR.CardClose = CardOpen, CardClose

local function QuestLabel(q, extras)
  local words = {}
  if q.bucket ~= "turnin" and QR.colorWord[q.color or "yellow"] and QR.colorWord[q.color or "yellow"] ~= "" then
    words[#words + 1] = QR.colorWord[q.color or "yellow"]
  end
  -- a group quest: "[29+]" and "group", like the game's quest log
  if q.elite and not q.dungeon then words[#words + 1] = "group" end
  local lvl = (q.level and q.level > 0 and tostring(q.level) or "?") .. ((q.elite and not q.dungeon) and "+" or "")
  local s = C(QR.colorHex[q.color or "yellow"] or "ffffff", "[" .. lvl .. "] " .. (q.title or "?"))
  if #words > 0 then s = s .. " (" .. table.concat(words, ", ") .. ")" end
  if extras then
    if q.xp and q.xp > 0 then s = s .. C(GREY, "  +" .. QR.FormatNumber(q.xp) .. " xp") end
    if q.shared and #q.shared > 0 then s = s .. C(GREEN, "  with " .. table.concat(q.shared, ", ")) end
    if q.learned then s = s .. C(GREY, "  (spot learned from your play)") end
  end
  if extras and q.legacySub then s = s .. C(GOLD, "  Legacy: reveals " .. q.legacySub) end
  local cq = q.parentQ or q
  if cq.classTier == "core" then s = s .. C(GOLD, "  Class: " .. (cq.classWhat or "class quest")) end
  return s
end

local function RewardLine(q)
  local rw = q.reward
  if not rw then return nil end
  if rw.gs then
    local what = QR.GSDescribe(rw.pct, rw.slot)
    if rw.later then what = what .. ", usable at level " .. rw.later end
    local skill = QR.MissingSkill and QR.MissingSkill(rw.link or rw.item)
    if skill then what = what .. ", needs " .. skill .. " training" end
    return "      " .. C(GREEN, "Reward: ") .. rw.name .. C(GREY, "  (" .. what .. ", by GearScout)")
  end
  local what = rw.state == "empty" and "fills your empty " .. rw.slot .. " slot"
    or ("replaces your " .. (rw.state == "poor" and "white/gray " or "outdated ") .. rw.slot)
  return "      " .. C(GREEN, "Reward: ") .. rw.name .. C(GREY, "  (" .. what .. ")")
end

local function Remaining(q)
  local parts = {}
  for _, o in ipairs(q.objectives) do
    if not o.finished and o.text ~= "" then parts[#parts + 1] = o.text end
  end
  return table.concat(parts, "; ")
end

local function Where(zoneName, zx, zy)
  if zx and zy then return string.format("%s %.0f, %.0f", zoneName or "?", zx, zy) end
  return zoneName or "?"
end

local function Short(name) return (name or "?"):match("^([^,]+)") or name end

-- Distances rounded to what's worth reading: 10 yd steps up close, 50 yd under 1,000, 100 yd beyond.
local function Yards(d)
  local step = d < 100 and 10 or d < 1000 and 50 or 100
  return QR.FormatNumber(floor(d / step + 0.5) * step) .. " yd"
end
-- XP in short form for a summary line: 950, 2.3k, 22k.
local function ShortXP(n)
  if n < 1000 then return tostring(floor(n + 0.5)) end
  if n < 10000 then return (string.format("%.1fk", floor(n / 100 + 0.5) / 10):gsub("%.0k", "k")) end
  return floor(n / 1000 + 0.5) .. "k"
end

local function Approx(sec)
  if sec < 60 then return "<1 min" end
  return "~" .. QR.FormatTime(sec)
end

local function TravelLine(s, bind)
  local t = s.travel
  if not t then return nil end
  local walk = Approx(t.walkTime or t.time)
  if t.mode == "fly" then
    return C(GREEN, "FLY") .. " " .. Short(t.from) .. " > " .. Short(t.to) ..
      (t.after and t.after > 50 and (", then " .. Yards(t.after)) or "") ..
      C(GREY, "  (" .. Approx(t.time) .. " vs " .. walk .. " walking)")
  elseif t.mode == "hearth" then
    return C(GREEN, "HEARTH") .. (bind and (" to " .. bind) or "") .. (t.after and t.after > 50 and (", then " .. Yards(t.after)) or "") ..
      C(GREY, "  (" .. Approx(t.time) .. " vs " .. walk .. " walking)")
  elseif t.mode == "hearth+fly" then
    return C(GREEN, "HEARTH") .. (bind and (" to " .. bind) or "") .. ", then " .. C(GREEN, "FLY") .. " " .. Short(t.from) .. " > " .. Short(t.to) ..
      (t.after and t.after > 50 and (", then " .. Yards(t.after)) or "") ..
      C(GREY, "  (" .. Approx(t.time) .. " vs " .. walk .. " walking)")
  end
  return C(GREY, "walk " .. walk)
end

local hearthNow -- your Hearthstone right now (QR.Render sets it): the route's hearth line uses it
local planZone  -- the zone you're leveling in (QR.Render sets it): stops elsewhere add their zone

-- A stop's name: the place it's in ("Brill"), with its zone when that isn't the zone you're
-- leveling in ("Razor Hill, Durotar"); coordinates only when no named place is close (Sam, 4 Dec).
local function StopPlace(s)
  local zone = QR.MapName(s.uiMap)
  local place = QR.PlaceName and QR.PlaceName(s)
  if not place then return Where(zone, s.zx, s.zy) end
  local z = QR.ZoneMapOf and QR.ZoneMapOf(s.uiMap)
  if zone and planZone and z and z ~= planZone and place:lower() ~= zone:lower() then return place .. ", " .. zone end
  return place
end

local function StopRows(rows, s, prefix, withTravel, verdict, bind)
  local zone = QR.MapName(s.uiMap)
  local where = StopPlace(s)
  local head = prefix .. where
  local mode = withTravel and s.travel and s.travel.mode
  local how
  if mode == "fly" then how = "fly, " .. Approx(s.travel.time)
  elseif mode == "hearth+fly" then how = "hearth + fly, " .. Approx(s.travel.time)
  elseif mode == "hearth" then how = "hearth, " .. Approx(s.travel.time)
  elseif s.leg then how = "~" .. Yards(s.leg) end
  if how then head = head .. "  - " .. how end
  local pin
  if s.zx and s.uiMap then
    local ids = {}
    for _, it in ipairs(s.items or {}) do if it.q and it.q.id then ids[it.q.id] = true end end
    pin = { uiMap = s.uiMap, zx = s.zx, zy = s.zy, label = s.label or zone, ids = ids, kind = s.kind }
  end
  local num = tonumber(prefix:match("^(%d+)"))
  local right = how
  if s.ding then head = head .. "  [LEVEL " .. s.ding .. " AROUND HERE]" end
  local names = {}
  if s.kind then
    names[1] = (s.kind == "trainer" and ("Class trainer" .. (s.brief and (": " .. s.brief) or ""))) or (s.kind == "repair" and "Repair") or (s.kind == "vendor" and "Sell junk")
      or (s.kind == "ah" and "Auction house") or (s.kind == "dungeon" and ((s.label or "Dungeon") .. " entrance"))
      or (s.kind == "explore" and ("explore " .. (s.label or "subzone"))) or s.kind
  else
    for _, it in ipairs(s.items or {}) do
      local q = it.q
      local word = q.bucket == "turnin" and "turn in " or q.bucket == "pickup" and "pick up " or ""
      names[#names + 1] = word .. (q.title or "?")
    end
  end
  local brief = names[1] or ""
  if #names == 2 then brief = brief .. ", " .. names[2]
  elseif #names > 2 then brief = brief .. string.format(" +%d more", #names - 1) end
  if s.ding then brief = brief .. "  " .. C(GREEN, "- level " .. s.ding) end
  -- another zone's stop that's on the way (the plan never runs you past it)
  if s.passBy then brief = brief .. "  " .. C(GREY, "- on the way") ; head = head .. "  (on the way)" end
  rows[#rows + 1] = { text = head, pin = pin, kind = "stop", num = num, title = where, right = right,
    highlight = num == 1, stop = s, brief = brief }
  if s.ding then
    local lp = QR.LegacyLevelPoint and QR.LegacyLevelPoint(s.ding)
    rows[#rows + 1] = { kind = "note", icon = "trend", text = "   " .. C(GREEN, "Level " .. s.ding .. " around here") ..
      (lp and C(GOLD, "  - Legacy point: " .. lp) or "") ..
      (s.dingTrainFar and C(GREY, "  - new spells: visit your trainer next time you're in town") or "") }
  end
  if withTravel then
    local tl = TravelLine(s, bind)
    local mode = s.travel and s.travel.mode or "walk"
    local icon = (mode == "fly") and "fly" or (mode == "hearth" or mode == "hearth+fly") and "hearth" or "walk"
    if tl then
      local row = { text = "   " .. tl, kind = "note", icon = icon }
      -- The route's first hearth: a secure game button over the line (UI.lua, "hearthLeg"), so your
      -- click uses your Hearthstone, like an action bar button. Headway itself never uses it.
      if icon == "hearth" and hearthNow and hearthNow.have and not rows.hearthLeg then
        rows.hearthLeg = true
        row.secure = "hearthLeg"
        row.secureInfo = { bind = bind, ready = hearthNow.ready, remaining = hearthNow.remaining }
      end
      rows[#rows + 1] = row
    end
  end
  if withTravel and s.fpTip then
    local f = s.fpTip
    rows[#rows + 1] = { kind = "note", icon = "fly", text = "   " .. C(GOLD, "New flight path ") ..
      Yards(f.distance) .. " away" .. (f.zone and (" (" .. f.zone .. ")") or "") .. C(GREY, ": talk to " .. (f.name or "the flight master") .. " to learn it") }
  end
  if withTravel and s.hearthTip then
    local h = s.hearthTip
    rows[#rows + 1] = { kind = "note", icon = "hearth", text = "   " .. C(GOLD, "Suggestion: ") .. "set your hearth here. " ..
      (h.inn.name or "The innkeeper") .. " is " .. Yards(h.distance) .. " away" }
  end
  if s.kind == "ah" then
    local need = {}
    for _, e in ipairs(verdict and verdict.gearSlots or {}) do need[#need + 1] = e end
    rows[#rows + 1] = { text = "   " .. C(GOLD, "AUCTION HOUSE") .. (s.label and ("  > " .. s.label) or ""), kind = "item", icon = "ah" }
    if #need > 0 then rows[#rows + 1] = { text = "   Buy greens for: " .. table.concat(need, ", "), kind = "note" } end
    return
  end
  if s.kind == "explore" then
    rows[#rows + 1] = { text = "   " .. C(GOLD, "EXPLORE") .. "  > " .. (s.label or "?") ..
      C(GREY, "  - walk in to reveal it" .. (s.onTheWay and " (on the way: Legacy Explorer)" or "")), kind = "item", icon = "explore" }
    return
  end
  if s.kind == "dungeon" then
    rows[#rows + 1] = { text = "   " .. C(GOLD, "DUNGEON ENTRANCE") .. (s.label and ("  > " .. s.label) or "") ..
      C(GREY, "  - meet your group here"), kind = "item", icon = "dungeon" }
    return
  end
  if s.kind == "trainer" or s.kind == "repair" or s.kind == "vendor" then
    local word = s.kind == "trainer" and "CLASS TRAINER" or s.kind == "repair" and "REPAIR" or "SELL JUNK"
    rows[#rows + 1] = { text = "   " .. C(GOLD, word) .. (s.label and ("  > " .. s.label) or "") .. C(GREY, "  - " .. (s.why or "")),
      kind = "item", icon = s.kind }
    return
  end
  local where = s.zx and s.uiMap and { uiMap = s.uiMap, zx = s.zx, zy = s.zy } or nil
  for _, it in ipairs(s.items or {}) do
    local q = it.q
    local click = { id = q.id, title = q.title, where = where, notInLog = q.pickup, level = q.level }
    -- The NPC walks a path (#32): the stop is the nearest point of it; say so, so you look around.
    local patrol = QR.QuestPatrol and QR.QuestPatrol(q)
    local pTag = patrol and C(GREY, "  - Patrols") or ""
    local pNote = patrol and (". " .. patrol .. " walks a path: look along it") or ""
    if q.bucket == "turnin" and q.projected then
      rows[#rows + 1] = { text = "   " .. C(GREEN, "TURN IN") .. C(GREY, " (once it's done)") .. "  " .. QuestLabel(q, true) .. (q.npc and ("  > " .. q.npc) or "") .. pTag,
        quest = click, kind = "item", icon = "turnin", label = QuestLabel(q, true),
        detail = (q.npc and ("Turn in to " .. q.npc) or "Turn in") .. " once it's done" .. pNote }
    elseif q.bucket == "turnin" then
      rows[#rows + 1] = { text = "   " .. C(GREEN, "TURN IN") .. "  " .. QuestLabel(q, true) .. (q.npc and ("  > " .. q.npc) or "") .. pTag, quest = click,
        kind = "item", icon = "turnin", label = QuestLabel(q, true), detail = (q.npc and ("Turn in to " .. q.npc) or "Turn in") .. pNote }
    elseif q.bucket == "pickup" then
      rows[#rows + 1] = { text = "   " .. C(GOLD, "PICK UP") .. "  " .. QuestLabel(q, true) .. (q.npc and ("  > " .. q.npc) or "") .. pTag, quest = click,
        kind = "item", icon = "pickup", label = QuestLabel(q, true), detail = (q.npc and ("Pick up from " .. q.npc) or "Pick up") .. pNote }
    else
      local rem = Remaining(q)
      local have, need = 0, 0
      for _, o in ipairs(q.objectives or {}) do
        local h, n = o.have, o.need
        if not n then
          local a, b = (o.text or ""):match("(%d+)%s*/%s*(%d+)")
          h, n = tonumber(a), tonumber(b)
        end
        if n and n > 0 then have, need = have + math.min(h or 0, n), need + n
        else need = need + 1; have = have + (o.finished and 1 or 0) end
      end
      rows[#rows + 1] = { text = "   " .. QuestLabel(q, true) .. (rem ~= "" and ("  > " .. rem) or "") .. pTag, quest = click,
        kind = "item", icon = "objective", label = QuestLabel(q, true),
        detail = (rem ~= "" or patrol) and ((rem ~= "" and rem or "") .. pNote:gsub("^%. ", rem ~= "" and ". " or "")) or nil,
        progress = need > 0 and (have / need) or nil }
      local use = QR.QuestUseItem and QR.QuestUseItem(q)
      if use then
        rows[#rows + 1] = { kind = "note", icon = "objective", iconTex = use.icon,
          text = "      " .. C(GOLD, "Use: ") .. use.name .. C(GREY, " (in your bags)"),
          item = "item:" .. use.id, secure = "use:" .. use.id, secureInfo = { item = use.id, name = use.name } }
      end
    end
    local rl = RewardLine(q)
    if rl then
      local rw = q.reward
      rows[#rows + 1] = { text = rl, kind = "note", icon = "reward",
        item = rw.link or (rw.item and ("item:" .. rw.item)) or nil }
    end
    local ch = q.chain
    if ch and ch.first and ch.first.name then
      local t = "      " .. C(GOLD, "Leads to: ") .. ch.first.name
      if ch.first.xp and ch.first.xp > 0 then t = t .. C(GREY, "  +" .. QR.FormatNumber(ch.first.xp) .. " xp") end
      if ch.count > 1 then
        t = t .. C(GREY, string.format("  (%d follow-ups worth ~%s xp)", ch.count, QR.FormatNumber(ch.total)))
      end
      local tip = { "Leads to" }
      for _, f in ipairs(ch.list or { ch.first }) do
        tip[#tip + 1] = string.format("[%s] %s%s", f.level and f.level > 0 and f.level or "?", f.name or "?",
          (f.xp and f.xp > 0) and ("  +" .. QR.FormatNumber(f.xp) .. " xp") or "")
      end
      if ch.count > 1 then tip[#tip + 1] = "Total: ~" .. QR.FormatNumber(ch.total) .. " xp" end
      rows[#rows + 1] = { text = t, kind = "note", icon = "chain", tip = tip }
    end
  end
end

-- The first place, as "Now": the one step to do (Steps.lua), what comes next, and the rest of the
-- place folded into one line. On the way there it says where you're going and who's first.
QR.showRestOfPlace = false
QR.placeArrive = 150 -- yards from the place's nearest step: you're there

local function StepPin(step, p)
  local sp = QR.StepSpot and QR.StepSpot(step, p)
  if not (sp and sp.uiMap and sp.zx) then return nil end
  local ids = {}
  for _, it in ipairs(step.items or {}) do if it.q and it.q.id then ids[it.q.id] = true end end
  return { uiMap = sp.uiMap, zx = sp.zx, zy = sp.zy, label = step.name, ids = ids,
    kind = (#(step.items or {}) == 0 and step.services[1] and step.services[1].kind) or nil }
end

-- What a service step says to do. Every kind is named: anything unnamed used to fall through to
-- "SELL JUNK", so an explore stop's step said SELL JUNK with half-empty bags (Sam, 5 Dec).
local SERVICE_WORD = { trainer = "TRAIN", repair = "REPAIR", vendor = "SELL JUNK", ah = "AUCTION HOUSE",
  explore = "EXPLORE", dungeon = "DUNGEON ENTRANCE" }
function QR.ServiceStepWord(kind)
  if SERVICE_WORD[kind] then return SERVICE_WORD[kind] end
  local word = tostring(kind or ""):gsub("(%l)(%u)", "%1 %2") -- flightMaster: FLIGHT MASTER
  return string.upper(word)
end

local function NowRows(rows, s, r, st, verdict, bind, compact)
  local steps, now = r.steps or {}, r.now
  local p = st.player
  local named = QR.PlaceName and QR.PlaceName(s)
  local place = StopPlace(s)
  local idx = 1
  for k, step in ipairs(steps) do if step == now then idx = k end end
  -- there yet? (near any of the place's steps, or among its field work)
  local there = false
  for _, step in ipairs(steps) do
    local sp = QR.StepSpot(step, p)
    local d = sp and sp.x and p and p.x and sp.cont == p.cont and QR.Dist(p, sp)
    if d and d <= QR.placeArrive then there = true end
  end
  local stepTime = 0
  for _, step in ipairs(steps) do stepTime = stepTime + (step.time or 0) end
  local pin = StepPin(now, p)
  local function Distance(step)
    local sp = QR.StepSpot(step, p)
    local d = sp and sp.x and p and p.x and sp.cont == p.cont and QR.Dist(p, sp)
    return d and ("~" .. Yards(d)) or nil
  end
  local nextStep = steps[idx + 1] or (idx > 1 and steps[1] ~= now and steps[1]) or nil
  -- (one step in the place: no "go to" summary, the step itself, with how to get there)
  if not there and #steps > 1 then
    -- on the way: where to, what's there, who's first
    local how
    local mode = s.travel and s.travel.mode
    if mode == "fly" then how = "fly, " .. Approx(s.travel.time)
    elseif mode == "hearth+fly" then how = "hearth + fly, " .. Approx(s.travel.time)
    elseif mode == "hearth" then how = "hearth, " .. Approx(s.travel.time)
    elseif s.leg then how = "~" .. Yards(s.leg) end
    rows[#rows + 1] = { kind = "stop", num = 1, highlight = true, stop = s, pin = pin, right = how,
      title = "Go to " .. place .. (s.passBy and C(GREY, "  (on the way)") or ""),
      text = "Now: go to " .. place .. (s.passBy and "  (on the way)" or ""), brief = QR.PlaceSummary(s) }
    local count = #steps
    local what = QR.PlaceSummary(s)
    rows[#rows + 1] = { kind = "note", icon = "next", text = "   " .. (count > 1 and (count .. " steps: ") or "") .. what ..
      (stepTime > 60 and C(GREY, "  -  ~" .. QR.FormatTime(stepTime)) or "") }
    if now then
      rows[#rows + 1] = { kind = "note", icon = "pin", text = "   " .. C(GREY, "First: ") .. (now.name or "?") ..
        (now.kind == "unknown" and C(GREY, " (no location yet)") or "") }
    end
    if s.ding then rows[#rows + 1] = { kind = "note", icon = "trend", text = "   " .. C(GREEN, "Level " .. s.ding .. " there") } end
    if not compact then
      local tl = TravelLine(s, bind)
      if tl then
        local mode2 = s.travel and s.travel.mode or "walk"
        local icon = (mode2 == "fly") and "fly" or (mode2 == "hearth" or mode2 == "hearth+fly") and "hearth" or "walk"
        local row = { text = "   " .. tl, kind = "note", icon = icon }
        if icon == "hearth" and hearthNow and hearthNow.have and not rows.hearthLeg then
          rows.hearthLeg = true
          row.secure = "hearthLeg"
          row.secureInfo = { bind = bind, ready = hearthNow.ready, remaining = hearthNow.remaining }
        end
        rows[#rows + 1] = row
      end
    end
    return
  end
  if not now then return end
  -- there: the step to do now
  local title = now.name or "?"
  if now.kind == "field" then title = now.name end
  local right = now.kind == "unknown" and "no location yet" or Distance(now)
  if not there then
    local mode = s.travel and s.travel.mode
    if mode == "fly" then right = "fly, " .. Approx(s.travel.time)
    elseif mode == "hearth+fly" then right = "hearth + fly, " .. Approx(s.travel.time)
    elseif mode == "hearth" then right = "hearth, " .. Approx(s.travel.time) end
  end
  if now.kind == "field" and (now.time or 0) >= 120 then right = (right and (right .. "  -  ") or "") .. "~" .. QR.FormatTime(now.time) end
  -- The stop is named after its place ("Brill"), and the step you're on comes first under it
  -- ("Now: Shari Stilwell"). Without a named place nearby, the step names the stop itself
  -- (coordinates would say less). (Sam, 4 Dec)
  local header = named and place or title
  rows[#rows + 1] = { kind = "stop", num = 1, highlight = true, stop = s, pin = pin, right = right,
    title = header .. (s.passBy and C(GREY, "  (on the way)") or ""), text = "Now: " .. title .. (s.passBy and "  (on the way)" or ""),
    brief = QR.StepActions(now) }
  if named then
    rows[#rows + 1] = { kind = "note", icon = now.kind == "field" and "objective" or "pin", pin = pin,
      text = "   " .. C(GREY, "Now: ") .. C(GOLD, title) }
  end
  if not there and not compact then
    local tl = TravelLine(s, bind)
    if tl then
      local mode2 = s.travel and s.travel.mode or "walk"
      local icon = (mode2 == "fly") and "fly" or (mode2 == "hearth" or mode2 == "hearth+fly") and "hearth" or "walk"
      local row = { text = "   " .. tl, kind = "note", icon = icon }
      if icon == "hearth" and hearthNow and hearthNow.have and not rows.hearthLeg then
        rows.hearthLeg = true
        row.secure = "hearthLeg"
        row.secureInfo = { bind = bind, ready = hearthNow.ready, remaining = hearthNow.remaining }
      end
      rows[#rows + 1] = row
    end
  end
  if now.kind == "unknown" then
    rows[#rows + 1] = { kind = "note", icon = "alert", text = "   " .. C(GREY, "No location yet: Headway learns it as you play it") }
  end
  -- (the first stop's notes: before this, only numbered stops showed the hearth suggestion)
  if s.hearthTip then
    local h = s.hearthTip
    rows[#rows + 1] = { kind = "note", icon = "hearth", text = "   " .. C(GOLD, "Suggestion: ") .. "set your hearth here. " ..
      (h.inn.name or "The innkeeper") .. " is " .. Yards(h.distance) .. " away" }
  end
  if not compact then
    -- the quests at this step, with their usual clicks (open in log, skip, hide...)
    local n0 = #rows
    if #now.items > 0 then
      StopRows(rows, { items = now.items, uiMap = s.uiMap, zx = s.zx, zy = s.zy, cont = s.cont }, "", false, verdict)
      table.remove(rows, n0 + 1) -- (StopRows' own header: the Now row is the header)
    end
    for _, sv in ipairs(now.services or {}) do
      local word = QR.ServiceStepWord(sv.kind)
      rows[#rows + 1] = { text = "   " .. C(GOLD, word) .. (sv.why and C(GREY, "  - " .. sv.why) or ""), kind = "item", icon = sv.kind }
    end
  else
    rows[#rows + 1] = { kind = "note", icon = "objective", text = "   " .. QR.StepActions(now) }
  end
  if s.ding and not nextStep then
    rows[#rows + 1] = { kind = "note", icon = "trend", text = "   " .. C(GREEN, "Level " .. s.ding .. " here") }
  end
  if nextStep then
    rows.nowThen = true
    rows[#rows + 1] = { kind = "note", icon = "next", text = "   " .. C(GREY, "Then: ") .. (nextStep.name or "?") ..
      C(GREY, "   " .. place .. " " .. idx .. " of " .. #steps) }
  elseif #steps > 1 then
    rows[#rows + 1] = { kind = "note", icon = "next", text = "   " .. C(GREY, place .. " " .. idx .. " of " .. #steps) }
  end
  -- the rest of the place, folded; open, any step can be clicked to make it Now
  local rest = #steps - 1
  if rest >= 1 and not compact then
    local restTime = stepTime - (now.time or 0)
    rows[#rows + 1] = { kind = "note", icon = QR.showRestOfPlace and "chevron_up" or "chevron_down",
      text = "   " .. C(GREY, (QR.showRestOfPlace and "Hide" or "The rest of") .. " " .. place ..
        " (" .. rest .. " more" .. (restTime > 60 and (", ~" .. QR.FormatTime(restTime)) or "") .. ")"),
      onClick = function() QR.showRestOfPlace = not QR.showRestOfPlace; if QR.Refresh then QR.Refresh() end end }
    if QR.showRestOfPlace then
      for k, step in ipairs(steps) do
        if step ~= now then
          local d = step.kind == "unknown" and C(GREY, "  (no location yet)")
            or ((step.time or 0) >= 120 and C(GREY, "  ~" .. QR.FormatTime(step.time))) or ""
          local key = step.key
          rows[#rows + 1] = { kind = "note", icon = (step.kind == "field") and "objective" or "pin",
            text = "      " .. k .. "  " .. (step.name or "?") .. C(GREY, ":  " .. QR.StepActions(step)) .. d,
            onClick = function() QR.ChooseStep(key) end,
            tip = { step.name or "?", QR.StepActions(step), "", { "Click to do this one now." } } }
        end
      end
    end
  end
end

local function WeakSlotLabels(g)
  local out = {}
  for _, s in ipairs(g.slots or {}) do
    if s.state ~= "ok" then out[#out + 1] = s.label end
  end
  return out
end

-- "You're here": the stop you're standing at, as a checklist ticked off as you go.
local function HereRows(rows, here, s, place)
  rows[#rows + 1] = { kind = "stop", icon = "check", title = C(GREEN, "You're here") ..
    (place and C(GREY, "  " .. place) or "") ..
    (here.total > 1 and C(GREY, "  -  " .. (here.total - here.left) .. " of " .. here.total .. " done") or ""),
    text = "1. You're here" .. (place and (" - " .. place) or ""), highlight = true, stop = s }
  for _, it in ipairs(here.items) do
    rows[#rows + 1] = { kind = "note", icon = it.done and "check" or "objective",
      text = "   " .. (it.done and C(GREY, it.text) or it.text) }
  end
end

function QR.Render(st, r, tinfo, verdict, dungeons, indexReady, abandon)
  hearthNow = tinfo and tinfo.hearthStatus
  planZone = st and st.plan and st.plan.uiMap
  UsePalette()
  local rows = {}
  local function add(text, pin, quest) rows[#rows + 1] = { text = text or "", pin = pin, quest = quest } end
  verdict.gearSlots = WeakSlotLabels(st.gear)

  local pausedIn = QR.InstancePaused and QR.InstancePaused()
  if pausedIn then
    rows[#rows + 1] = { kind = "meta", icon = "clock", text = C(GOLD, "Route paused") .. " while you're in " .. pausedIn ..
      C(GREY, ". It picks up where you left off when you're back outside.") }
  end

  -- What's waiting at your trainer (Training.lua): one line, click to add the trainer stop.
  local tn = QR.TrainingNotice and select(2, pcall(QR.TrainingNotice, st.level)) or nil
  if type(tn) == "table" then
    local act = tn.added and C(GREY, "  - on your route (click to take it off)") or C(GREY, "  - click to add the trainer to your route")
    local tip = {}
    for _, l in ipairs(tn.tip or {}) do tip[#tip + 1] = l end
    tip[#tip + 1] = tn.added and "Click: take the trainer off your route" or "Click: add the trainer to your route"
    tip[#tip + 1] = "Right-click: hide this until new spells are due"
    rows[#rows + 1] = { kind = "meta", icon = "star", warn = tn.key or nil, training = true,
      text = (tn.key and C(GOLD, tn.text) or tn.text) .. act, tip = tip,
      onClick = function() QR.ToggleTrainerStop() end,
      onRightClick = function() QR.DismissTrainingNotice() end }
  end

  -- Things to act on now go first. Dungeons aren't among them: a good dungeon is an option
  -- (it needs a group), shown in its own card further down, not a reason to drop the route.
  local allBag = QR.GSBagUpgrades and QR.GSBagUpgrades() or {}
  local bagUps, bagLater = {}, {}
  for _, b in ipairs(allBag) do
    if b.needs then bagLater[#bagLater + 1] = b else bagUps[#bagUps + 1] = b end
  end
  verdict.bagUpgrades = bagUps
  verdict.bagLater = bagLater
  if #bagUps > 0 then
    local n = #bagUps
    CardOpen(rows, "priority", "High priority", C(ORANGE, "HIGH PRIORITY"), n .. (n == 1 and " thing" or " things") .. " to act on", "warn")
    for _, b in ipairs(bagUps) do
      local how = QR.GSDescribe(b.pct, b.slot)
      rows[#rows + 1] = { text = "   " .. C(GOLD, "Equip from your bags: ") .. b.name .. C(GREY, "  (" .. how .. ", by GearScout)"),
        kind = "item", icon = "gear", item = b.link or (b.item and ("item:" .. b.item)) or nil }
    end
    CardClose(rows)
  end

  local pct = st.xpMax > 0 and floor(st.xp / st.xpMax * 100) or 0
  local rested = st.xpMax > 0 and floor((st.rested or 0) / st.xpMax * 100) or 0
  local projXP = 0
  for _, s in ipairs(r.stops) do
    for _, it in ipairs(s.items or {}) do
      if it.q.bucket ~= "pickup" and not it.q.projected and it.q.xp then projXP = projXP + it.q.xp end
    end
  end
  rows[#rows + 1] = { text = C(GOLD, "Level " .. st.level .. "  (" .. pct .. "%)") ..
    (rested > 0 and ("  -  rested " .. rested .. "% of a level") or ""),
    kind = "xp", level = st.level, class = st.class, pct = st.xpMax > 0 and st.xp / st.xpMax or 0,
    rested = st.xpMax > 0 and (st.rested or 0) / st.xpMax or 0, restedPct = rested, xpPct = pct,
    proj = 0, -- (the route's XP isn't projected on the bar: see below)
    secure = "character" }

  -- (No route XP total, time or pace here: Sam, 5 Dec, minutes and xp per hour aren't how a player
  -- plans; the level-up point on the route is the milestone that matters.)
  if not (run or xrun) then QR.FirstRows(rows, st, r) end
  if r.hearthTip then
    local h = r.hearthTip
    rows[#rows + 1] = { kind = "meta", icon = "hearth", text = C(GOLD, "Suggestion: ") .. "set your hearth at " ..
      (h.town or h.inn.name or "the inn") .. ", near your quests" .. (h.zone and (" in " .. h.zone) or "") ..
      C(GREY, ". Now: " .. (st.bind or "?") .. ". " .. (h.inn.name or "The innkeeper") ..
      (h.stop and (h.stop == 1 and ", at your first stop" or (", near stop " .. h.stop)) or "")) }
  end
  if st.pickupsLeftOut then
    rows[#rows + 1] = { kind = "meta", icon = "log", text = "Quest log full: " .. st.pickupsLeftOut .. " more quest" ..
      (st.pickupsLeftOut == 1 and "" or "s") .. " to pick up on the way" .. C(GREY, " (turn some in, or make room, to add them)") }
  end
  local party = QR.PartySummary and QR.PartySummary(st) or {}
  if #party > 0 then rows[#rows + 1] = { kind = "meta", icon = "party", text = "Party with Headway: " .. table.concat(party, ", ") } end

  -- Travel status. The hearth line shows only when there's something to know: where it's set
  -- isn't learned yet, or the route hearths while the stone is missing or cooling down.
  if st.bind then
    local hs, h = tinfo.hearthStatus, tinfo.hearth
    local notes = {}
    local uses = tinfo.hearthUses or 0
    if uses > 0 and not hs.have then notes[#notes + 1] = "no hearthstone in bags"
    elseif uses > 0 and not hs.ready then notes[#notes + 1] = "cooldown " .. QR.FormatTime(hs.remaining) end
    if not h then notes[#notes + 1] = "location not learned yet: walk through that town once" end
    if uses > 1 then notes[#notes + 1] = "used " .. uses .. " times on this route" end
    -- With a Hearthstone in your bags, a secure game button sits over this line (UI.lua): your
    -- click uses it, the same way an action bar button does. Same for the quest log and level lines.
    if #notes > 0 then
      rows[#rows + 1] = { kind = "meta", icon = "hearth", text = "Hearth: " .. st.bind .. "  " .. C(GREY, "(" .. table.concat(notes, "; ") .. ")"),
        secure = hs.have and "hearth" or nil, secureInfo = { bind = st.bind, ready = hs.ready, remaining = hs.remaining } }
    end
  end
  -- The quest log line shows only when it's full or nearly (one line, no card: Sam, 5 Dec).
  if abandon and (abandon.nearlyFull or abandon.overflow) then
    rows[#rows + 1] = { kind = "meta", icon = "log", secure = "questlog",
      text = "Quest log: " .. abandon.count .. " of " .. abandon.capacity .. (abandon.count >= abandon.capacity and C(ORANGE, "  (full)") or "") }
  end
  local used, total, free
  if QR.BagSlots then used, total, free = QR.BagSlots() end
  if used then
    -- Clicking opens your backpack through a secure game button (UI.lua), like the quest log line.
    if free <= (QR.serviceRules.bagsWarnAt or 5) then
      local v = QR.NearestVendor and QR.NearestVendor(st)
      local pin = v and v.uiMap and { uiMap = v.uiMap, zx = v.zx, zy = v.zy, label = (v.name or "Vendor") .. " (sell junk)",
        kind = "sellJunk", tip = "Click: pin the nearest vendor on your map" } or nil
      rows[#rows + 1] = { pin = pin, kind = "meta", warn = true, iconFull = true, iconTex = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew",
        text = C(GOLD, "Bags: ") .. C("ff3333", used .. "/" .. total) .. C(GOLD, "  - Sell junk") ..
          C(GREY, "  (" .. free .. " free)"), secure = "bags", bigger = 2 }
    end
    -- (with room in your bags there's nothing to say)
  end
  -- Gear: no card (GearScout does that better; Sam, 5 Dec). An item in your bags you can't use yet
  -- is said once, with the route's facts.
  for _, b in ipairs(verdict.bagLater or {}) do
    local need = b.needs:find("^level ") and ("usable at " .. b.needs) or ("needs " .. b.needs .. ": train it at a weapon master")
    if b.needs == "Mail" or b.needs == "Plate Mail" then need = "needs " .. b.needs .. ": learned at level 40"
    elseif b.needs == "Shield" then need = "needs Shield: learn it from your class trainer" end
    rows[#rows + 1] = { kind = "meta", icon = "gear", text = C(GOLD, "In your bags: ") .. b.name ..
      C(GREY, "  (" .. QR.GSDescribe(b.pct, b.slot) .. ", " .. need .. ")"), item = b.link or (b.item and ("item:" .. b.item)) or nil }
  end
  if not st.hasDB then
    rows[#rows + 1] = { kind = "meta", warn = true, text = C(ORANGE, "Questie's database isn't loaded, so locations are unknown. Quests are grouped but not routed.") }
  elseif st.player and not st.player.x then
    rows[#rows + 1] = { kind = "meta", warn = true, text = C(ORANGE, "Can't read your position here (instances hide it), so the order ignores distance.") }
  end
  if r.budget then
    local b = r.budget
    rows[#rows + 1] = { kind = "meta", icon = "clock", text = C(GOLD, "Time budget: ") .. b.minutes .. " min" .. C(GREY, string.format("  -  %d stop%s fit%s", b.stops,
      b.stops == 1 and "" or "s", b.cutCount > 0 and (", " .. b.cutCount .. " saved for next time (below)") or ", the whole route")) }
  end
  rows[#rows + 1] = { kind = "gap", text = "" }

  local nStops = #r.stops
  local done = QR.session and QR.session.stopsDone or 0
  local run = r.dungeonRun
  local xrun = r.exploreRun
  -- just the count: the header is short on room next to the style buttons
  local stopsText = (nStops == 0 and "nothing routable" or (nStops .. (nStops == 1 and " stop" or " stops")))
  if xrun then
    CardOpen(rows, "route", "Explore: " .. (xrun.zone or "done"), C(GOLD, "EXPLORE: " .. (xrun.zone or "ALL DONE"):upper()),
      xrun.zone and (xrun.left .. " of " .. xrun.total .. " subzones left") or "nothing left to explore")
    rows[#rows].button = { text = "Change zone", onClick = function() if QR.ShowExplorePicker then QR.ShowExplorePicker(QR.last) end end,
      tip = "Pick another zone to explore." }
    if xrun.zone then
      rows[#rows + 1] = { kind = "note", icon = "explore", text = "   " .. "Walk into each subzone to reveal it on your map." ..
        C(GREY, "  Explorer: " .. xrun.zonesDone .. " of " .. xrun.zonesTotal .. " zones done.") }
      if (xrun.unknown or 0) > 0 then
        rows[#rows + 1] = { kind = "note", icon = "dot", text = "   " .. C(GREY, xrun.unknown .. (xrun.unknown == 1 and " subzone has" or " subzones have") ..
          " no known spot yet: Headway learns it when you walk in, so look around the zone's edges.") }
      end
      if xrun.next then
        rows[#rows + 1] = { kind = "note", icon = "next", text = "   " .. C(GREY, "After this: ") .. xrun.next }
      end
    else
      add("   " .. C(GREEN, "Every zone near your level is explored. Change zone to pick one further afield, or come back as you level."))
    end
  elseif run then
    -- The route you're following is the run: it gets the route's card (numbers, focus).
    CardOpen(rows, "route", "Dungeon Run: " .. run.name, C(GOLD, "DUNGEON RUN: " .. run.name:upper()), stopsText)
    rows[#rows + 1] = { kind = "note", icon = "dungeon", text = "   " .. (run.entered
      and "You've been inside. Your questing route comes back when you leave."
      or (run.pickups > 0 and "Pick up its quests on the way, then meet your group at the entrance."
        or "Nothing to pick up first: head to the entrance and meet your group.")) }
    if not run.entered then
      if (run.prep or 0) > 0 then
        rows[#rows + 1] = { kind = "note", icon = "dot", text = "   " .. C(GREY, "Includes the outside part of " .. run.prep ..
          (run.prep == 1 and " quest" or " quests") .. " for it, done on the way.") }
      end
      local inside = run.inside or {}
      if #inside > 0 then
        local tip = { #inside .. (#inside == 1 and " quest is" or " quests are") .. " picked up inside" }
        for _, a in ipairs(inside) do tip[#tip + 1] = { a.title .. ((a.starter and a.starter.name) and (" (from " .. a.starter.name .. ")") or "") } end
        rows[#rows + 1] = { kind = "note", icon = "dungeon", tip = tip,
          text = "   " .. C(GREY, #inside .. " more " .. (#inside == 1 and "quest is" or "quests are") .. " picked up inside.") }
      end
      -- Quests here that a chain of quests unlocks (from Questie): short ones near you are on the
      -- run already; click any to add it or take it off.
      local locked = run.d and run.d.locked or {}
      if #locked > 0 then
        rows[#rows + 1] = { kind = "note", icon = "chain", text = "   " .. C(GOLD, #locked .. (#locked == 1 and " quest here opens" or " quests here open") .. " after a chain") }
        for _, l in ipairs(locked) do
          local on = l.on
          local s0 = l.step.starter
          local stepTxt = l.step.inLog and ("next: finish " .. l.step.name)
            or (s0 and s0.x) and ("starts with " .. l.step.name .. (s0.name and (" from " .. s0.name) or ""))
            or ("starts with " .. l.step.name .. ", no location yet")
          local steps = l.left .. (l.left == 1 and " step" or " steps")
          local time = l.seconds and QR.FormatTime and (", about " .. QR.FormatTime(l.seconds)) or ""
          local id = l.id
          rows[#rows + 1] = { kind = "note", icon = on and "check" or "dot",
            onClick = function() QR.SetDungeonChain(id, not on) end,
            tip = { l.title, steps .. " before it opens" .. time .. " (a rough guess).",
              "", { on and "Click: take the chain off the run" or "Click: add the chain to the run" } },
            text = "     " .. QuestLabel(l) .. C(GREY, "  " .. steps .. time .. ", " .. stepTxt) ..
              (on and C(GREY, "  - on the run; click to remove") or C(GOLD, "  - click to add")) }
        end
      end
      -- Everything else for this dungeon, each with why it's not on the run.
      local left = run.leftOut or {}
      if #left > 0 then
        local open = QR.showDungeonLeftOut
        rows[#rows + 1] = { kind = "note", icon = open and "chevron_up" or "chevron_down",
          onClick = function() QR.showDungeonLeftOut = not open; if QR.Refresh then QR.Refresh() end end,
          text = "   " .. C(GREY, #left .. " more " .. (#left == 1 and "quest" or "quests") .. " for it not on the run" ..
            (open and "" or "  - click to see why")) }
        if open then
          for _, o in ipairs(left) do
            rows[#rows + 1] = { kind = "note", icon = "dot", text = "     " .. QuestLabel(o) .. C(GREY, "  " .. o.why) }
          end
        end
      end
    end
  else
    CardOpen(rows, "route", "Quest route", C(GOLD, "QUEST ROUTE"), stopsText)
    if done > 0 and nStops > 0 then rows[#rows].progress = done / (done + nStops) end
    -- The plan (4.0): which zone the route is about, and a quiet question when it may be time to
    -- switch (left-click switches, right-click keeps the plan).
    local plan = st.plan
    if plan then
      rows[#rows + 1] = { kind = "meta", icon = "zone",
        text = "Questing in " .. plan.name .. (plan.quests > 0 and (": " .. plan.quests .. (plan.quests == 1 and " quest" or " quests"))
          or ((plan.pickups and (plan.pickups[plan.uiMap] or 0) > 0) and (": " .. plan.pickups[plan.uiMap] .. " to pick up")) or "") ..
          (plan.away and C(GREY, "  - your route continues there") or ""),
        onClick = function() if QR.ShowZoneChooser then QR.ShowZoneChooser() end end,
        tip = { "Where you're leveling",
          "Your route stays in " .. plan.name .. " wherever you are.",
          "", { "Click to see every zone and choose." } } }
      -- The question about switching: where you've been questing (plan.suggest), or else the
      -- zone chooser's best pick whenever it isn't your zone (the same ranking as the chooser:
      -- if the chooser says Recommended, the route says so too; Sam, 3 Dec). Clearly ahead
      -- (betterBy) reads "your best pick now", close reads "a little better now". Click switches,
      -- right-click stays.
      if not plan.suggest and QR.PlanZoneOptions then
        local okOpts, list, best = pcall(QR.PlanZoneOptions, { st = st })
        -- A zone you chose that has since become the best pick isn't a change of yours any more.
        if okOpts and best and best.current and plan.chosen then
          plan.chosen = nil
          local saved = QuestRouteCharDB and QuestRouteCharDB.plan
          if saved and saved.uiMap == plan.uiMap then saved.chosen = nil end
        end
        -- Why the best pick changed, when it changed on a level-up: the zone that leads is kept with
        -- the level it took the lead at, so the switch line can say "since you reached 24; next on
        -- your path: Camp Taurajo" (Sam's druid at 24, sent from Ashenvale back to the Barrens
        -- with no word why; 4 Dec). A lead that changed between levels (you finished a zone's open
        -- quests) gets no reason: it's the ordinary course of questing.
        local lead = QuestRouteCharDB and QuestRouteCharDB.zoneLead
        if okOpts and best and QuestRouteCharDB and st.level then
          if not lead or lead.uiMap ~= best.uiMap then
            local ding = lead and lead.level and st.level > lead.level
            lead = { uiMap = best.uiMap, level = st.level, ding = ding and st.level or nil }
            QuestRouteCharDB.zoneLead = lead
          else
            lead.level = st.level
          end
        end
        if okOpts and best and not best.current then
          local by = (QR.planRules and QR.planRules.betterBy) or 1.5
          local kept = QuestRouteCharDB and QuestRouteCharDB.plan and QuestRouteCharDB.plan.kept
          local keptIt = kept and kept.zone == best.uiMap and kept.at and ((time and time()) or 0) - kept.at < QR.planRules.keepFor
          for _, e in ipairs(list or {}) do
            if e.current and not keptIt then
              -- (scores in levels of runway: a level or more further is clearly better)
              local clearly = (best.runway and e.runway) and (best.score - e.score >= 1) or best.score >= by * math.max(e.score, 0.1)
              local because = lead and lead.uiMap == best.uiMap and lead.ding and
                ("since you reached " .. lead.ding)
              plan.suggest = { uiMap = best.uiMap, name = best.name,
                text = best.name .. (clearly and " is your best pick now" or " is a little better now") ..
                  (because and (" (" .. because .. ")") or ""),
                whyList = best.whyList }
            end
          end
        end
      end
      if plan.suggest then
        local sg, keepName = plan.suggest, plan.name
        rows[#rows + 1] = { kind = "meta", icon = "dot",
          text = C(GOLD, sg.text) .. C(GREY, "  - click to switch, right-click to stay in " .. keepName),
          onClick = function() QR.SetPlanZone(sg.uiMap) end,
          onRightClick = function() QR.KeepPlan(sg.uiMap) end,
          tip = (function()
            local t = { "Switch to " .. sg.name .. "?" }
            for _, w in ipairs(sg.whyList or {}) do t[#t + 1] = (w:gsub("^%l", string.upper)) end
            t[#t + 1] = ""
            t[#t + 1] = { "Click to switch. Right-click to stay in " .. keepName .. "." }
            return t
          end)() }
      end
    end
    if QR.LegacyLeveling and QR.LegacyLeveling() then
      local quests, subs = 0, 0
      for _, s in ipairs(r.stops) do
        if s.kind == "explore" then subs = subs + 1 end
        for _, it in ipairs(s.items or {}) do if it.q and it.q.legacySub then quests = quests + 1 end end
      end
      rows[#rows + 1] = { kind = "note", icon = "star", text = "   " .. C(GOLD, "Legacy leveling: ") ..
        (quests + subs > 0 and (quests .. (quests == 1 and " quest" or " quests") .. " in undiscovered subzones moved up, " ..
          subs .. (subs == 1 and " subzone" or " subzones") .. " on the way")
          or C(GREY, "nothing undiscovered near this route; it's plain Standard questing for now")) }
    end
  end
  if #r.stops == 0 then add("  Nothing routable right now.") end
  for i, s in ipairs(r.stops) do
    local n0 = #rows
    if i == 1 and r.now and not (run or xrun) then NowRows(rows, s, r, st, verdict, st.bind)
    else StopRows(rows, s, i .. ". ", true, verdict, st.bind) end
    rows[n0 + 1].stopIndex = i
    for j = n0 + 2, #rows do rows[j].detailOf = i; rows[j].detailSig = s.sig; rows[j].ownerStop = s end
  end
  -- Quests the Chill style leaves out, named at the end of the route, never in a card of their own.
  if not (run or xrun) then
    for _, q in ipairs(r.held or {}) do
      rows[#rows + 1] = { kind = "item", icon = "skip", q = q, text = "   " .. C(GREY, "Left out by Chill (" .. (q.styleHeld or "hard") .. "): ") ..
        QuestLabel(q, true) }
    end
  end
  -- (Your changes, what you skipped, hid or chose, live in the window's footer: UI.lua.)

  -- On a Dungeon Run (or exploring), your questing route waits in its own card, with a button to switch back.
  if run or xrun then
    local qs = r.questStops or {}
    CardOpen(rows, "questroute", "Quest route", C(GOLD, "QUEST ROUTE") .. "  " .. C(GREY, "waiting"),
      #qs .. (#qs == 1 and " stop" or " stops") .. " waiting")
    if xrun then
      local prevStyle = xrun.prev or "efficient"
      rows[#rows].button = { text = "Switch", onClick = function() QR.SetRouteStyle(prevStyle) end,
        tip = "Stop exploring and go back to questing." }
      rows[#rows + 1] = { kind = "note", icon = "clock", text = "   " .. C(GREY, "Your questing route, waiting while you explore. Switch to follow it now.") }
    else
      rows[#rows].button = { text = "Switch", onClick = function() if QR.EndDungeonRun then QR.EndDungeonRun("cancel") end end,
        tip = "End the Dungeon Run and go back to questing." }
      rows[#rows + 1] = { kind = "note", icon = "clock", text = "   " .. C(GREY, "Your questing route, waiting until you've been in and come back out. Switch to follow it now.") }
    end
    local shown = 0
    for _, s in ipairs(qs) do
      if shown >= 5 then break end
      StopRows(rows, s, "- ", false, verdict)
      shown = shown + 1
    end
    if #qs > shown then add("   " .. C(GREY, "+" .. (#qs - shown) .. " more stops")) end
  end

  -- Class quests: core ones on the route, optional ones you can add
  local cq = st.classQuests
  if cq and (#cq.core > 0 or #cq.optional > 0) then
    local held = 0
    for _, o in ipairs(cq.optional) do if not o.added then held = held + 1 end end
    CardOpen(rows, "classq", "Class quests", C(GOLD, "CLASS QUESTS"),
      (#cq.core > 0 and (#cq.core .. " on the route") or "") .. ((#cq.core > 0 and held > 0) and " - " or "") ..
      (held > 0 and (held .. " optional") or ""))
    local seen = {}
    for _, c in ipairs(cq.core) do
      if not seen[c.q.id or c.q.title] then
        seen[c.q.id or c.q.title] = true
        rows[#rows + 1] = { kind = "item", icon = "star", quest = { id = c.q.id, title = c.q.title },
          text = "   " .. (c.q.title or "?") .. C(GOLD, "  " .. (c.what or "class quest")) ..
            C(GREY, c.q.bucket == "pickup" and "  - pick up; moved up the route" or "  - moved up the route") }
      end
    end
    for _, o in ipairs(cq.optional) do
      local id = o.id
      rows[#rows + 1] = { kind = "meta", icon = o.added and "check" or "dot",
        onClick = function() QR.SetClassOptIn(id, not o.added) end,
        text = "   " .. (o.q.title or "?") .. C(GREY, "  " .. (o.what or "optional")) ..
          (o.added and C(GREY, "  - added; click to leave it off") or C(GOLD, "  - optional, left off; click to add")) }
    end
  end

  -- What else: the other things that make sense to do now, each with its facts and one click
  -- (Sam, 5 Dec: not a second quest log; it replaced Out of the way, Other zones, Other continent,
  -- Doesn't fit, Group / elite and No location data).
  if not (run or xrun) then QR.RenderWhatElse(rows, st, r, dungeons) end

  -- Legacy: what's left of the challenges Headway can route, with one-click switches
  local L = QR.LegacyData and QR.LegacyData()
  if L then
    local ex = L.explore
    CardOpen(rows, "legacy", "Legacy", C(GOLD, "LEGACY") .. "  " .. C(GREY, "challenges Headway can route"),
      "Explorer " .. ex.done .. "/" .. ex.total .. " zones")
    local parts = {}
    for _, c in ipairs(ex.byCont) do parts[#parts + 1] = c.name .. " " .. c.done .. "/" .. c.total end
    rows[#rows + 1] = { kind = "note", icon = "explore", text = "   " .. C(GOLD, "Explorer: ") .. ex.done .. " of " .. ex.total ..
      " zones explored" .. C(GREY, "  (" .. table.concat(parts, ", ") .. ")") }
    local here = st.player and st.player.mapID and ex.zones[(QR.MapName(st.player.mapID) or ""):lower()]
    if here and not here.done and here.left > 0 then
      local names = {}
      for _, sz in ipairs(here.subs) do if not sz.done and #names < 3 then names[#names + 1] = sz.name end end
      local exploring = (QR.Opt and QR.Opt("routeStyle")) == "explore"
      rows[#rows + 1] = { kind = "note", icon = "zone",
        onClick = not exploring and function() QR.SetRouteStyle("explore", here.name) end or nil,
        tip = not exploring and { "Explore " .. here.name, "Click: route through its undiscovered subzones (your questing route waits)" } or nil,
        text = "     " .. here.name .. ": " .. here.left .. (here.left == 1 and " subzone" or " subzones") .. " left" ..
          C(GREY, " (" .. table.concat(names, ", ") .. (here.left > #names and ", ..." or "") .. ")") ..
          (exploring and "" or C(GOLD, "  - click to explore")) }
    end
    if QR.LegacyLeveling and QR.LegacyLeveling() then
      rows[#rows + 1] = { kind = "note", icon = "check", text = "     Explore while questing: " .. C(GREEN, "on") ..
        C(GREY, "  (part of Legacy leveling" .. ((r.exploreOnTheWay or 0) > 0 and (": " .. r.exploreOnTheWay .. " on this route") or "") .. ")") }
    elseif (QR.Opt and QR.Opt("routeStyle")) ~= "explore" then
      local on = QR.ExploreOnTheWayOn and QR.ExploreOnTheWayOn()
      rows[#rows + 1] = { kind = "note", icon = on and "check" or "dot",
        onClick = function() QR.SetExploreOnTheWay(not on) end,
        tip = { "Explore while questing", "Undiscovered subzones that are a short detour from your route go on it (up to " ..
          QR.legacyRules.onTheWayMax .. ")." },
        text = "     Explore while questing: " .. (on and (C(GREEN, "on") .. C(GREY, ((r.exploreOnTheWay or 0) > 0 and
          ("  (" .. r.exploreOnTheWay .. " on this route)") or "  (none close enough right now)") .. "  - click to turn off"))
          or (C(GREY, "off") .. C(GOLD, "  - click to turn on"))) }
    end
    for _, t in ipairs(L.spelunker.tiers) do
      if not t.done then
        rows[#rows + 1] = { kind = "note", icon = "dungeon",
          onClick = function() if QR.ShowDungeonPicker then QR.ShowDungeonPicker(QR.last) end end,
          tip = { t.name, "Click: pick a dungeon for a Dungeon Run (ones you still need are marked)" },
          text = "   " .. C(GOLD, t.name .. ": ") .. (t.total - #t.left) .. " of " .. t.total ..
            C(GREY, "  - left: " .. table.concat(t.left, ", ")) }
        break
      end
    end
    for _, lvl in ipairs({ 25, 45, 60 }) do
      local ct = L.classTiers[lvl]
      if ct and not ct.done then
        rows[#rows + 1] = { kind = "note", icon = "trend", text = "   " .. C(GOLD, ct.name .. ": ") .. "reach level " .. lvl ..
          C(GREY, st.level < lvl and ("  (" .. (lvl - st.level) .. " to go)") or "") }
        break
      end
    end
    if L.valthalak and not L.valthalak.done and (st.level or 0) >= 55 then
      add("   " .. C(GOLD, "Lord Valthalak Laid to Rest: ") .. C(GREY, "the questline from An Earnest Proposition (level 60 dungeons)"))
    end
  end

  QR.RenderDungeons(rows, st, r, dungeons, indexReady)

  CardClose(rows)
  return rows
end


local zoneOptCache = {}
-- The What else card (see QR.Render). One title row and a tag row per direction; a click takes
-- you there (plans the zone, opens the dungeon picker, switches the style).
function QR.RenderWhatElse(rows, st, r, dungeons)
  local function Zone(uiMap)
    local z = uiMap and (QR.ZoneMapOf and QR.ZoneMapOf(uiMap) or uiMap)
    return z, z and QR.MapName(z) or nil
  end
  local function Plural(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end
  local function Tags(list)
    local t = {}
    for _, c in ipairs(list) do t[#t + 1] = c.text end
    return "   " .. C(GREY, table.concat(t, "  |  "))
  end
  local dirs = {}
  local function Direction(title, icon, tags, onClick, tip)
    dirs[#dirs + 1] = { title = title, icon = icon, tags = tags, onClick = onClick, tip = tip }
  end
  local style = QR.Opt and QR.Opt("routeStyle") or "efficient"

  -- Dungeons
  local rec, inRange = 0, 0
  local recNames, rangeNames = {}, {}
  for _, d in ipairs(dungeons or {}) do
    if d.level ~= "wait" and d.level ~= "outgrown" then
      inRange = inRange + 1
      rangeNames[#rangeNames + 1] = d.name .. "  " .. d.minL .. "-" .. d.maxL
      if d.recommended then rec = rec + 1; recNames[#recNames + 1] = d.name end
    end
  end
  if inRange > 0 then
    local tags = {}
    if rec > 0 then tags[#tags + 1] = { icon = "star", text = rec .. " recommended", tip = { "Recommended", unpack(recNames) } } end
    tags[#tags + 1] = { icon = "dungeon", text = inRange .. " in your range", tip = { "In your range", unpack(rangeNames) } }
    local tip = { "Dungeon Run" }
    for _, n in ipairs(recNames) do tip[#tip + 1] = { left = n, right = "Recommended" } end
    tip[#tip + 1] = ""
    tip[#tip + 1] = { "Click: pick a dungeon" }
    Direction("Dungeon Run", "dungeon", tags, function() if QR.ShowDungeonPicker then QR.ShowDungeonPicker(QR.last) end end, tip)
  end

  -- Other zones: your quests there, by zone, most first. "Ready to turn in" only for quests whose
  -- work you've done (Sam, 5 Dec: a quest that only sends you to talk to someone is just a quest).
  -- A quest's planned turn-in isn't counted: the quest is counted where its work is.
  local planZone = Zone(st.plan and st.plan.uiMap)
  local byZone, zones, more = {}, {}, {}
  local function Ready(q) return q.complete and QR.QuestHasWork and QR.QuestHasWork(q.id) end
  local function addStop(s)
    local z, name = Zone(s.uiMap)
    if not z then return end
    local e = byZone[z]
    if not e then e = { uiMap = z, name = name or "?", quests = 0, ready = 0, seen = {} }; byZone[z] = e; zones[#zones + 1] = e end
    for _, it in ipairs(s.items or {}) do
      local q = it.q
      if q and not q.projected and not e.seen[q] then
        e.seen[q] = true
        if Ready(q) then e.ready = e.ready + 1 else e.quests = e.quests + 1 end
      end
    end
  end
  for _, s in ipairs(r.otherZones or {}) do addStop(s) end
  for _, s in ipairs(r.elsewhere or {}) do addStop(s) end
  -- Stops left off the route: in another zone they're that zone's; in the zone you're questing in,
  -- they're just more quests there (Sam, 5 Dec: Steelsnap is a Thousand Needles quest).
  for _, s in ipairs(r.outOfWay or {}) do
    if planZone and Zone(s.uiMap) ~= planZone then addStop(s)
    else
      local best
      for _, o in ipairs(r.stops or {}) do
        if o.cont == s.cont and o.x and s.x then
          local d = QR.Dist(o, s)
          if d and (not best or d < best) then best = d end
        end
      end
      for _, it in ipairs(s.items or {}) do if it.q and not it.q.projected then more[#more + 1] = { q = it.q, d = best } end end
    end
  end
  for i = #zones, 1, -1 do if zones[i].quests + zones[i].ready == 0 then byZone[zones[i].uiMap] = nil; table.remove(zones, i) end end
  table.sort(zones, function(a, b) return (a.quests + a.ready) > (b.quests + b.ready) end)
  -- Other zones as the zone chooser would show them: where you could level next, with what each
  -- holds for you (Sam, 5 Dec: a preview of the chooser, not your quest log by zone). Weighed at
  -- most once a minute, or when your level or zone plan changes: it looks at every zone's quests.
  local options
  if QR.PlanZoneOptions and st.plan then
    local key = (st.level or 0) .. ":" .. tostring(st.plan.uiMap) .. ":" .. #(st.quests or {})
    local now = GetTime and GetTime() or 0
    if zoneOptCache.key ~= key or now - (zoneOptCache.t or 0) > 60 then
      local ok, list = pcall(QR.PlanZoneOptions, { st = st, dungeons = dungeons })
      zoneOptCache.key, zoneOptCache.t, zoneOptCache.list = key, now, ok and list or nil
    end
    options = {}
    for _, e in ipairs(zoneOptCache.list or {}) do if not e.current and #options < 4 then options[#options + 1] = e end end
    if #options == 0 then options = nil end
  end
  if options then
    local tags = { { icon = "zone", text = Plural(#options, "zone") .. " to level in" } }
    local nlog, nready = 0, 0
    for _, e in ipairs(zones) do nlog, nready = nlog + e.quests, nready + e.ready end
    local where = { "Your quests elsewhere" }
    for _, e in ipairs(zones) do
      local bits = {}
      if e.quests > 0 then bits[#bits + 1] = Plural(e.quests, "quest") end
      if e.ready > 0 then bits[#bits + 1] = e.ready .. " ready to turn in" end
      where[#where + 1] = { left = e.name, right = table.concat(bits, ", ") }
    end
    if nlog > 0 then tags[#tags + 1] = { icon = "log", text = Plural(nlog, "quest") .. " of yours elsewhere", tip = where } end
    if nready > 0 then tags[#tags + 1] = { icon = "check", text = nready .. " ready to turn in elsewhere", tip = where } end
    dirs[#dirs + 1] = { title = "Other zones", icon = "zone", tags = tags, options = options,
      onClick = function() if QR.ShowZoneChooser then QR.ShowZoneChooser(QR.last) end end,
      tip = { "Other zones", "Where you could level instead, as the zone chooser weighs them.", "", { "Click: open the zone chooser" } } }
  elseif #zones > 0 then
    local nq, nt = 0, 0
    for _, e in ipairs(zones) do nq, nt = nq + e.quests, nt + e.ready end
    local tags = {}
    if nq > 0 then tags[#tags + 1] = { icon = "log", text = Plural(nq, "quest") } end
    if nt > 0 then tags[#tags + 1] = { icon = "check", text = nt .. " ready to turn in" } end
    tags[#tags + 1] = { icon = "zone", text = Plural(#zones, "zone") }
    dirs[#dirs + 1] = { title = "Other zones", icon = "zone", tags = tags, zones = zones,
      tip = { "Other zones", "Your quests in other zones. Click a zone to plan your route there." } }
  end

  -- Group quests here
  -- (a switch: on, they're on the route and this says so; off, they wait here)
  local on = QR.Opt and QR.Opt("groupQuests")
  local group = {}
  if on then
    for _, q in ipairs(st.quests or {}) do if q.elite and not q.dungeon and not q.complete then group[#group + 1] = q end end
  else
    group = r.buckets and r.buckets.group or {}
  end
  if #group > 0 then
    local tip = { "Group quests" }
    for _, q in ipairs(group) do tip[#tip + 1] = { left = q.title or "?", right = q.level and ("level " .. q.level) or "" } end
    tip[#tip + 1] = ""
    tip[#tip + 1] = { on and "Click: take them off your route" or "Click: put them on your route (for when you have a group)" }
    Direction("Group quests", "party", { { icon = "party", text = #group .. (on and " on your route" or " in your log") } },
      function() QR.SetOpt("groupQuests", not on); if QR.ClearRouteCache then QR.ClearRouteCache() end; if QR.Refresh then QR.Refresh() end end, tip)
  end

  -- Explore (Legacy: Explorer): the undiscovered subzones of the zone you're in
  local L = QR.LegacyData and QR.LegacyData()
  local here = L and st.player and st.player.mapID and L.explore.zones[(QR.MapName(st.player.mapID) or ""):lower()]
  if here and not here.done and here.left > 0 and style ~= "explore" then
    local names = {}
    for _, sz in ipairs(here.subs) do if not sz.done then names[#names + 1] = sz.name end end
    local tip = { "Legacy: Explorer", "Undiscovered in " .. here.name .. ": " .. table.concat(names, ", "), "",
      { "Click: route through them (your questing route waits)" } }
    local zname = here.name
    Direction("Legacy: explore " .. here.name, "explore",
      { { icon = "star", text = "Explorer" }, { icon = "zone", text = Plural(here.left, "subzone") .. " left" } },
      function() QR.SetRouteStyle("explore", zname) end, tip)
  end

  -- More quests in the zone you're questing in, left off this route (far from the rest of it)
  if #more > 0 then
    local zname = planZone and QR.MapName(planZone) or "this zone"
    local tip = { "More in " .. zname, "Your quests here that this route leaves out." }
    for _, f in ipairs(more) do tip[#tip + 1] = { left = f.q.title or "?", right = f.d and (Yards(f.d) .. " from the route") or "" } end
    Direction("More in " .. zname, "log", { { icon = "log", text = Plural(#more, "quest") } }, nil, tip)
  end

  -- Past your time budget
  if r.budget and r.cut and #r.cut > 0 then
    Direction("After your " .. r.budget.minutes .. " min", "clock", { { icon = "clock", text = Plural(#r.cut, "stop") } }, nil,
      { "After your time budget", "The stops that don't fit; they're first next session." })
  end

  local nodata = r.buckets and r.buckets.nodata or {}
  if #dirs == 0 and #nodata == 0 then return end
  CardOpen(rows, "whatelse", "What else", C(GOLD, "WHAT ELSE"), Plural(#dirs, "option"))
  for _, d in ipairs(dirs) do
    -- (a tag is a button of its own: it takes the row's click, and shows its own tip if it has one)
    for _, t in ipairs(d.tags) do t.onClick = t.onClick or d.onClick end
    rows[#rows + 1] = { kind = "stop", icon = d.icon, title = d.title, text = d.title, onClick = d.onClick, tip = d.tip }
    rows[#rows + 1] = { kind = "tags", tags = d.tags, onClick = d.onClick, tip = d.tip, text = Tags(d.tags) }
    for _, e in ipairs(d.options or {}) do
      local chips = {}
      if e.best then chips[#chips + 1] = { icon = "star", text = "Recommended" } end
      if e.runway and e.runway >= 0.1 then
        chips[#chips + 1] = { icon = "trend", text = string.format("+%.1f level%s", e.runway, (e.runway >= 0.95 and e.runway < 1.05) and "" or "s") }
      end
      if (e.log or 0) > 0 then chips[#chips + 1] = { icon = "log", text = e.log .. " in your log" } end
      if e.farAway then chips[#chips + 1] = { icon = "zone", text = "another continent" } end
      local ui = e.uiMap
      local tip = { e.name .. (e.min and ("  " .. e.min .. "-" .. e.max) or "") }
      for _, w in ipairs(e.whyList or {}) do tip[#tip + 1] = w end
      tip[#tip + 1] = ""
      tip[#tip + 1] = { "Click: plan your route in " .. e.name }
      local go = function() QR.SetPlanZone(ui) end
      for _, c in ipairs(chips) do c.onClick = go end
      local chipText = {}
      for _, c in ipairs(chips) do chipText[#chipText + 1] = c.text end
      local label = e.name .. (e.min and ("  " .. C(GREY, e.min .. "-" .. e.max)) or "")
      rows[#rows + 1] = { kind = "item", icon = "zone", label = label, chips = chips, onClick = go, tip = tip,
        text = "     " .. label .. C(GREY, "  [" .. table.concat(chipText, ", ") .. "]") }
    end
    for i, e in ipairs(d.zones or {}) do
      if i > 5 then
        rows[#rows + 1] = { kind = "note", text = "     " .. C(GREY, "+" .. Plural(#d.zones - 5, "more zone")) }
        break
      end
      local bits = {}
      if e.quests > 0 then bits[#bits + 1] = Plural(e.quests, "quest") end
      if e.ready > 0 then bits[#bits + 1] = e.ready .. " ready to turn in" end
      local tip = { e.name }
      for q in pairs(e.seen) do tip[#tip + 1] = Ready(q) and { left = q.title or "?", right = "ready to turn in" } or (q.title or "?") end
      tip[#tip + 1] = ""
      tip[#tip + 1] = { "Click: plan your route in " .. e.name }
      local ui = e.uiMap
      rows[#rows + 1] = { kind = "note", icon = "zone", text = "     " .. e.name .. C(GREY, ": " .. table.concat(bits, ", ")),
        onClick = function() QR.SetPlanZone(ui) end, tip = tip }
    end
  end
  if #nodata > 0 then
    local tip = { "No location yet", "Headway learns where these are as you make progress." }
    for _, q in ipairs(nodata) do tip[#tip + 1] = q.title or "?" end
    rows[#rows + 1] = { kind = "note", icon = "alert", tip = tip,
      text = "   " .. C(GREY, Plural(#nodata, "quest") .. " with no location yet") }
  end
  CardClose(rows)
end

local function DUNGEON_COLOR(level)
  return ({ high = GREEN, medium = MID, low = GREY, wait = GREY, outgrown = GREY })[level] or GREY
end

function QR.RenderSession(rows)
  local sum = QR.SessionSummary and QR.SessionSummary()
  if not sum or sum.time < 60 then return end
  local summary = "+" .. QR.FormatNumber(sum.xp) .. " xp  -  " .. QR.FormatTime(sum.time)
  CardOpen(rows, "session", "This session", C(GOLD, "THIS SESSION"), summary)
  local perHour = sum.time > 300 and math.floor(sum.xp / sum.time * 3600 / 100 + 0.5) * 100 or nil
  rows[#rows + 1] = { kind = "note", icon = "trend", text = "XP: +" .. QR.FormatNumber(sum.xp) ..
    (perHour and C(GREY, "  (~" .. QR.FormatNumber(perHour) .. " xp/hour)") or "") ..
    (sum.levels > 0 and ("  -  " .. sum.levels .. " level" .. (sum.levels == 1 and "" or "s")) or "") }
  rows[#rows + 1] = { kind = "note", icon = "check", text = "Stops done: " .. sum.stops .. "  -  turn-ins: " .. sum.turnins }
  rows[#rows + 1] = { kind = "note", icon = "clock", text = "Played: " .. QR.FormatTime(sum.time) }
  if sum.best then
    rows[#rows + 1] = { kind = "note", icon = "star", text = "Best stop: " .. sum.best.name .. C(GREY, "  (+" .. QR.FormatNumber(sum.best.xp) .. " xp)") }
  end
  CardClose(rows)
end

function QR.RenderDungeons(rows, st, r, dungeons, indexReady)
  local function add(text, pin, quest) rows[#rows + 1] = { text = text or "", pin = pin, quest = quest } end
  dungeons = dungeons or {}
  local covered = {}
  if #dungeons > 0 or not indexReady then
    local parts = {}
    for i = 1, math.min(2, #dungeons) do
      local d = dungeons[i]
      parts[#parts + 1] = (d.name:gsub("^The ", "")) .. " " .. QR.DungeonTag(d):lower()
    end
    CardOpen(rows, "dungeons", "Dungeons", C(GOLD, "DUNGEONS") .. "  " .. C(GREY, "how each fits you now (Forever dungeons give most of their XP through quests)"),
      #parts > 0 and table.concat(parts, " - ") or "checking...")
  end
  if not indexReady then
    add("   " .. C(GREY, "Still checking which dungeon quests you could pick up..."))
  end
  QuestRouteDB = QuestRouteDB or {}
  QuestRouteDB.dungeonOpen = QuestRouteDB.dungeonOpen or {}
  for _, d in ipairs(dungeons) do
    -- Title and facts at a glance (tags); a click opens its quests; hover for the rest (Sam, 5 Dec:
    -- the card was a wall of text).
    local name = d.name
    local open = QuestRouteDB.dungeonOpen[name]
    local rec = d.recommended and C(GREEN, "Recommended") or nil
    local tipLines = QR.DungeonTipLines and QR.DungeonTipLines(d) or { d.name }
    tipLines[#tipLines + 1] = ""
    tipLines[#tipLines + 1] = { open and "Click: hide its quests" or "Click: show its quests and Start a Dungeon Run" }
    local toggle = function() QuestRouteDB.dungeonOpen[name] = not QuestRouteDB.dungeonOpen[name] or nil; if QR.Relayout then QR.Relayout() end end
    rows[#rows + 1] = { text = string.format("%s %d-%d", d.name, d.minL, d.maxL) .. (rec and ("  " .. rec) or ""), pin = d.entrance,
      kind = "stop", title = string.format("%s  %d-%d", d.name, d.minL, d.maxL), right = rec, icon = "dungeon",
      onClick = toggle, tip = tipLines }
    local tags = QR.DungeonTags and QR.DungeonTags(d) or {}
    local tagText = {}
    for _, t in ipairs(tags) do tagText[#tagText + 1] = t.text end
    -- (text: the same facts for /hw copy and anything else that reads rows as text)
    rows[#rows + 1] = { kind = "tags", tags = tags, onClick = toggle, tip = tipLines,
      text = "   " .. C(GREY, table.concat(tagText, "  |  ")) }
    if not open then
      -- (closed: title and tags only)
    elseif d.level ~= "wait" and d.level ~= "outgrown" then
      local cur = QR.DungeonRun and QR.DungeonRun()
      if cur and cur.name == d.name then
        rows[#rows + 1] = { kind = "note", icon = "check", text = "   " .. C(GREEN, "Dungeon Run under way") .. C(GREY, ": the route leads here") }
      else
        local target = d
        rows[#rows + 1] = { kind = "meta", icon = "next", onClick = function() if QR.BeginDungeonRun then QR.BeginDungeonRun(target) else QR.SetRouteStyle("dungeon", target) end end,
          text = "   " .. C(GOLD, "Start a Dungeon Run") .. C(GREY, ": quests to pick up, then the entrance") }
      end
    end
    for _, q in ipairs(d.log) do covered[q] = true end
    if open then
    for _, q in ipairs(d.log) do
      covered[q] = true
      local rem = Remaining(q)
      add("   " .. QuestLabel(q) .. (rem ~= "" and ("  > " .. rem) or ""), nil, { id = q.id, title = q.title, where = d.entrance })
    end
    if d.level ~= "wait" and d.level ~= "outgrown" then
      local shown = 0
      for _, a in ipairs(d.avail) do
        if shown >= QR.dungeonRules.maxListed then
          add("   " .. C(GREY, "...and " .. (#d.avail - shown) .. " more"))
          break
        end
        shown = shown + 1
        local label = C(QR.colorHex[a.color] or "ffffff", "[" .. a.level .. "] " .. a.title)
        local word = QR.colorWord[a.color] or ""
        if word ~= "" then label = label .. " (" .. word .. ")" end
        local from = a.starter and a.starter.name or "unknown"
        local pin = a.starter and a.starter.uiMap and a.starter.zx and
          { uiMap = a.starter.uiMap, zx = a.starter.zx, zy = a.starter.zy, label = a.starter.name } or nil
        if pin then from = from .. " (" .. Where(QR.MapName(pin.uiMap), pin.zx, pin.zy) .. ")" end
        add("   " .. C(GREY, a.notYet and "Next level: " or "Pick up: ") .. label .. "  > " .. from, pin,
          { id = a.id, title = a.title, where = pin, notInLog = true })
      end
    end
    end
  end
  -- Dungeon/raid quests the analysis doesn't cover (raids, or dungeons outside its list).
  local rest = {}
  for _, q in ipairs(r.buckets.dungeon or {}) do
    if not covered[q] then rest[#rest + 1] = q end
  end
  if #rest > 0 then
    CardOpen(rows, "raid", "Other dungeon and raid quests", C(GOLD, "OTHER DUNGEON / RAID QUESTS") .. "  " .. C(GREY, "need a group"),
      #rest .. (#rest == 1 and " quest" or " quests"))
    for _, q in ipairs(rest) do
      local rem = Remaining(q)
      add("   " .. QuestLabel(q) .. (rem ~= "" and ("  > " .. rem) or "") .. (q.header and ("  [" .. q.header .. "]") or ""),
        nil, { id = q.id, title = q.title })
    end
  end
end

function QR.RenderAbandon(rows, ab)
  if not ab then return end
  -- Suggestions to drop quests only when you need the room: your log nearly full (fullShare), or
  -- the route's pick-ups won't fit. With half a 40-quest log free, the card second-guessed the
  -- player for nothing (Sam, 5 Dec).
  if not (ab.nearlyFull or ab.overflow) then return end
  if #ab.entries == 0 and not ab.overflow then return end
  local function add(text, quest) rows[#rows + 1] = { text = text or "", quest = quest, kind = quest and "item" or nil, icon = quest and "abandon" or nil } end
  local nA = 0
  for _, e in ipairs(ab.entries) do if e.tier == "abandon" then nA = nA + 1 end end
  CardOpen(rows, "abandon", "Abandon", C(GOLD, "ABANDON") .. "  " .. C(GREY, "frees quest log space (" .. ab.count .. " of " .. ab.capacity .. " used)"),
    (nA > 0 and (nA .. " to drop, ") or "") .. (#ab.entries - nA) .. " to consider - log " .. ab.count .. "/" .. ab.capacity,
    ab.overflow and "warn" or nil)
  local o = ab.overflow
  if o then
    rows[#rows + 1] = { kind = "note", icon = "alert", text = C(ORANGE, "The route's " .. o.pickups .. " pick-up" ..
      (o.pickups == 1 and "" or "s") .. " won't fit: ") .. "your log runs out of room at stop " .. o.stop ..
      ". Free " .. o.need .. " slot" .. (o.need == 1 and "" or "s") .. " before then" ..
      (#ab.entries > 0 and " (the quests below are the best to drop)" or ", or skip " .. (o.need == 1 and "a pick-up" or "some pick-ups")) .. "." }
  end
  local lastTier
  for _, e in ipairs(ab.entries) do
    if e.tier ~= lastTier then
      lastTier = e.tier
      if e.tier == "abandon" then
        add("   " .. C(ORANGE, "Abandon these:"))
      else
        add("   " .. C(MID, "Consider abandoning:") .. "  " ..
          C(GREY, ab.nearlyFull and "your log is nearly full, so these help too" or "optional while you have room"))
      end
    end
    local q = e.q
    add("   " .. QuestLabel(q) .. C(GREY, "  - " .. table.concat(e.reasons, "; ")),
      { id = q.id, title = q.title, where = q.spot })
  end
  add("   " .. C(GREY, "Click a quest to open it in your quest log, where you can abandon it."))
end

-- The compact tracker: the next two stops and the gear priority if it matters.
-- "Do this first" lines (Chains.lua), at the top of the tracker and the route card.
function QR.FirstRows(rows, st, r)
  local f = r.first
  local done = QR.FirstDoneNote and QR.FirstDoneNote()
  if done and not f then
    rows[#rows + 1] = { kind = "note", icon = "check", text = C(GREEN, done .. " done") .. C(GREY, ": back to your route") }
  end
  if not f then return end
  local function Menu(items) return function() QR.ContextMenu(items, 230) end end
  if f.ask then
    local bits = {}
    if f.level then bits[#bits + 1] = "level " .. f.level end
    if f.elite then bits[#bits + 1] = "group" end
    rows[#rows + 1] = { kind = "note", icon = "star",
      text = C(GOLD, "Next in the chain: ") .. f.title .. (#bits > 0 and C(GREY, " (" .. table.concat(bits, ", ") .. ")") or "") ..
        C(GREY, "  right-click: keep it first?"),
      tip = { "Next in the chain", "It's harder than the steps before it, so it isn't first until you say so." },
      onRightClick = Menu({
        { label = "Keep it first", fn = function() QR.KeepFirst() end },
        { label = "Stop doing it first", desc = "Back to your route; it stays in your quest log.", fn = function() QR.SetFirst(nil) end },
      }) }
    return
  end
  rows[#rows + 1] = { kind = "note", icon = "star", quest = { id = f.id, title = f.title }, rightHint = "Right-click: stop doing it first",
    text = C(GOLD, "First: ") .. f.title .. ((f.step or 1) > 1 and C(GREY, ", step " .. f.step) or ""),
    tip = { "Doing this first", "You chose it: it leads your route, through its chain.", "", { "Right-click: stop doing it first" } },
    onRightClick = Menu({ { label = "Stop doing this first", desc = "Back to your route; it stays in your quest log.", fn = function() QR.SetFirst(nil) end } }) }
  if f.missing then
    -- Headway can't place it: say so, with the quest's own words
    local said = false
    for _, q in ipairs(st.quests or {}) do
      if q.id == f.id then
        for _, o in ipairs(q.objectives or {}) do
          if o.text and o.text ~= "" and not o.finished then
            rows[#rows + 1] = { kind = "note", text = "      " .. C(GREY, o.text) }; said = true
          end
        end
      end
    end
    rows[#rows + 1] = { kind = "note", icon = "alert", text = "   " .. C(GREY, said and "Headway doesn't know where this is: follow the quest's text"
      or "Headway doesn't know where this step is yet: see the quest in your log") }
  end
end

-- The class quest to offer as "do this first": in your log, not done, not first, not turned down.
function QR.FirstOffer(st)
  if QR.FirstState and QR.FirstState() then return nil end
  local no = QuestRouteCharDB and QuestRouteCharDB.firstOffered or {}
  for _, q in ipairs(st.quests or {}) do
    if q.id and not q.complete and not no[q.id] and QR.ClassQuestTier then
      local tier = QR.ClassQuestTier(q.id, q.title)
      if tier then return { id = q.id, title = q.title } end
    end
  end
end

-- The compact tracker, Headway's main view (Sam, 5 Dec): what to do now, the stop after, the
-- things not to miss while you're here, and the next level-up. No cards, no settings.
QR.trackerRules = { near = 200, dontMiss = 3, quests = 3 }

function QR.RenderCompact(st, r, tinfo, verdict, dungeons)
  UsePalette()
  local rows = {}
  local rules = QR.trackerRules
  local pausedIn = QR.InstancePaused and QR.InstancePaused()
  if pausedIn then
    rows[#rows + 1] = { kind = "note", icon = "clock", text = C(GOLD, "Route paused") .. C(GREY, " - " .. pausedIn) }
    local s1 = r.stops[1]
    if s1 then rows[#rows + 1] = { kind = "note", icon = "next", text = C(GREY, "Afterwards: ") .. Where(QR.MapName(s1.uiMap), s1.zx, s1.zy) } end
    return rows
  end
  local p = st.player
  local function Near(x)
    if not (p and p.x and x and x.x and x.cont == p.cont) then return nil end
    local d = QR.Dist(p, x)
    return d and d <= rules.near and d or nil
  end

  -- 0. The quest you're doing first, and where you are in its chain
  QR.FirstRows(rows, st, r)

  -- 1. Now: the stop, then what you do there (each quest and its progress)
  local here = QR.ArrivalChecklist and QR.ArrivalChecklist()
  local s1 = r.stops[1]
  local n0 = #rows
  if r.now and s1 then NowRows(rows, s1, r, st, verdict, st.bind, true)
  elseif here then HereRows(rows, here, s1)
  elseif s1 then StopRows(rows, s1, "1. ", true, verdict, st.bind) end
  -- Right-click works here as in the full window (Sam, 5 Dec: the tracker is where you play): the
  -- stop's line offers skipping the stop; a quest's line, skipping or hiding that quest.
  local function StopMenuFor(s)
    return function()
      local pin = s.zx and s.uiMap and { uiMap = s.uiMap, zx = s.zx, zy = s.zy, label = s.label or QR.MapName(s.uiMap) } or nil
      QR.StopMenu(s, pin)
    end
  end
  -- Click a quest's line to open it in your quest log (Sam, 5 Dec): the stop's line and the step's
  -- line are the quest you're doing there, when it's one quest.
  local function OneQuest(items)
    local q
    for _, it in ipairs(items or {}) do
      local x = it.q and (it.q.parentQ or it.q)
      if x and x.id then
        if q and q.id ~= x.id then return nil end
        q = x
      end
    end
    return q and { id = q.id, title = q.title, level = q.level, notInLog = q.pickup or nil } or nil
  end
  local stepQuest = s1 and OneQuest((r.now and r.now.items) or s1.items)
  if s1 then
    for k = n0 + 1, #rows do
      local row = rows[k]
      if stepQuest and not row.quest and not row.onClick then row.quest = stepQuest end
      row.ownerStop = row.ownerStop or s1
      if not row.quest and not row.onRightClick then row.onRightClick = StopMenuFor(s1) end
      if k == n0 + 1 and not row.tip and not row.quest then
        row.tip = { "This stop", { "Right-click: skip it, pin it or show it on the map" } }
      end
    end
  end
  -- (the step you're on is already said above: the rest of this stop's quests, with their progress)
  if s1 and r.now and not here and not s1.kind then
    local inStep = {}
    for _, it in ipairs(r.now.items or {}) do inStep[it.q or it] = true end
    local items = {}
    for _, it in ipairs(s1.items or {}) do if it.q and not inStep[it.q] then items[#items + 1] = it end end
    for i, it in ipairs(items) do
      if i > rules.quests then
        rows[#rows + 1] = { kind = "note", text = "      " .. C(GREY, "+" .. (#items - rules.quests) .. " more here") }
        break
      end
      local q = it.q
      local what
      if q.bucket == "turnin" then what = C(GREEN, "turn in")
      elseif q.bucket == "pickup" then what = C(GOLD, "pick up")
      else
        local rem = Remaining(q)
        what = rem ~= "" and C(GREY, rem) or nil
      end
      rows[#rows + 1] = { kind = "note", icon = q.bucket == "turnin" and "turnin" or q.bucket == "pickup" and "pickup" or "objective",
        quest = { id = q.id, title = q.title, level = q.level, notInLog = q.pickup }, ownerStop = s1,
        text = "   " .. (q.title or "?") .. (what and ("  " .. what) or "") }
    end
  end

  -- 2. Then: the stop after
  local s2 = r.stops[2]
  if s2 and not rows.nowThen then
    local mode = s2.travel and s2.travel.mode or "walk"
    local how = (mode == "fly") and " (fly)" or (mode == "hearth" or mode == "hearth+fly") and " (hearth)" or ""
    local q2 = OneQuest(s2.items)
    rows[#rows + 1] = { kind = "note", icon = "next", text = C(GREY, "Then: ") .. Where(QR.MapName(s2.uiMap), s2.zx, s2.zy) .. how,
      quest = q2, ownerStop = s2, onRightClick = not q2 and StopMenuFor(s2) or nil,
      tip = not q2 and { "Then", { "Right-click: skip this stop, pin it or show it on the map" } } or nil }
  end
  if #r.stops == 0 then rows[#rows + 1] = { text = "Nothing routable right now." } end

  -- 3. Don't miss: only what you can act on here and now
  local miss = {}
  local function Miss(icon, text, pin, onClick) if #miss < rules.dontMiss then miss[#miss + 1] = { icon = icon, text = text, pin = pin, onClick = onClick } end end
  local bag = (QR.GSBagUpgrades and QR.GSBagUpgrades() or {})[1]
  if bag then Miss("gear", "Equip " .. bag.name .. C(GREY, " from your bags")) end
  -- a class quest in your log: offered, never forced (some leave totem quests for later)
  local offer = QR.FirstOffer and QR.FirstOffer(st)
  if offer and #miss < rules.dontMiss then
    miss[#miss + 1] = { icon = "star", text = C(GOLD, "Class quest: ") .. offer.title .. C(GREY, "  (right-click: do it first)"),
      onRightClick = function()
        QR.ContextMenu({
          { label = "Do this first", desc = "It leads the route, through its chain, until it's done.", fn = function() QR.SetFirst(offer.id, offer.title) end },
          { label = "Not now", desc = "Don't offer it again.", fn = function()
            QuestRouteCharDB.firstOffered = QuestRouteCharDB.firstOffered or {}
            QuestRouteCharDB.firstOffered[offer.id] = true
            if QR.Refresh then QR.Refresh() end
          end },
        }, 230)
      end,
      quest = { id = offer.id, title = offer.title }, rightHint = "Right-click: do it first, or don't offer it again",
      tip = { "Class quest: " .. offer.title, { "Right-click: do it first, or don't offer it again" } } }
  end
  -- quests to pick up nearby that come later on the route
  local more = 0
  for k = 2, #r.stops do
    local s = r.stops[k]
    if Near(s) then for _, it in ipairs(s.items or {}) do if it.q and it.q.bucket == "pickup" then more = more + 1 end end end
  end
  if more > 0 then Miss("pickup", more .. " more quest" .. (more == 1 and "" or "s") .. " to pick up nearby") end
  for _, s in ipairs(r.stops) do
    local f = s.fpTip
    local d = f and f.fm and Near(f.fm)
    if d then Miss("fly", "New flight path: " .. (f.name or "flight master") .. C(GREY, ", " .. Yards(d))); break end
  end
  local h = r.hearthTip
  local hd = h and h.inn and Near(h.inn)
  if hd then Miss("hearth", "Suggestion: set your hearth here" .. C(GREY, ", " .. (h.inn.name or "innkeeper") .. " " .. Yards(hd))) end
  if IsResting and IsResting() then
    local tn = QR.TrainingNotice and select(2, pcall(QR.TrainingNotice, st.level)) or nil
    if type(tn) == "table" then Miss("star", tn.text, nil, function() QR.ToggleTrainerStop() end) end
  end
  if QR.BagSlots then
    local used, total, free = QR.BagSlots()
    if used and free <= (QR.serviceRules.bagsWarnAt or 5) then
      local v = QR.NearestVendor and QR.NearestVendor(st)
      local pin = v and v.uiMap and { uiMap = v.uiMap, zx = v.zx, zy = v.zy, label = (v.name or "Vendor") .. " (sell junk)" } or nil
      Miss("bags", "Bags nearly full" .. C(GREY, " (" .. free .. " free)" .. (v and v.distance and (": vendor " .. Yards(v.distance)) or "")), pin)
    end
  end
  for _, m in ipairs(miss) do
    rows[#rows + 1] = { kind = "note", icon = m.icon, text = m.text, pin = m.pin, onClick = m.onClick,
      onRightClick = m.onRightClick, tip = m.tip, quest = m.quest, rightHint = m.rightHint }
  end

  -- 4. The next level-up
  for k, s in ipairs(r.stops) do
    if s.ding then
      rows[#rows + 1] = { kind = "note", icon = "trend", text = C(GREEN, "Level " .. s.ding) .. C(GREY, k == 1 and " at this stop" or (" around stop " .. k)) }
      break
    end
  end
  return rows
end

function QR.StripColors(s)
  return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Plain text for pasting to Claude: raw facts first, then the addon's own plan.
function QR.ExportText(st, r, tinfo, verdict, rows)
  local L = {}
  local function add(s) L[#L + 1] = s or "" end
  add("== Headway export (WoW Forever) ==")
  add(string.format("%s - level %d %s (%s)", st.name or "?", st.level, st.class or "?", st.faction or "?"))
  if st.xpMax > 0 then
    add(string.format("XP: %d / %d (%.0f%%), rested: %d", st.xp, st.xpMax, st.xp / st.xpMax * 100, st.rested or 0))
  end
  local p = st.player
  add("Location: " .. (st.zone or "?") .. ((st.subzone and st.subzone ~= "") and (" / " .. st.subzone) or "") ..
    ((p and p.zx) and string.format(" @ %.1f, %.1f", p.zx, p.zy) or ""))
  local hs = tinfo.hearthStatus
  add("Hearth: " .. (st.bind or "?") .. " (" .. (not hs.have and "no hearthstone" or hs.ready and "ready" or ("cooldown " .. QR.FormatTime(hs.remaining))) .. ")")
  local names = {}
  for _, n in ipairs(QR.KnownTaxi()) do names[#names + 1] = n.name end
  add("Flight paths known: " .. (#names > 0 and table.concat(names, "; ") or "none recorded yet"))
  add("Gold: " .. QR.FormatMoney(st.money))
  add("Deaths in the last hour: " .. (verdict.deaths or 0))
  add("")

  add("== Quest log ==")
  local header
  for _, q in ipairs(st.quests) do
    if q.header ~= header then
      header = q.header
      add("# " .. (header or "?"))
    end
    local tags = {}
    if q.complete then tags[#tags + 1] = "COMPLETE" end
    if q.elite then tags[#tags + 1] = "elite" end
    if q.dungeon then tags[#tags + 1] = "dungeon" end
    tags[#tags + 1] = q.color or "?"
    add(string.format("[%s] %s (%s) id=%s", tostring(q.level or "?"), q.title or "?", table.concat(tags, ", "), tostring(q.id)))
    for _, o in ipairs(q.objectives) do add("   " .. (o.finished and "[x] " or "[ ] ") .. o.text) end
  end
  add("")

  add("== Equipped gear ==")
  for _, s in ipairs(st.gear.slots) do
    local line = s.label .. ": " .. (s.name or "(empty)")
    if s.state ~= "ok" then line = line .. "  <- " .. s.state end
    add(line)
  end
  add("")

  if QR.KillXPLine then add(QR.KillXPLine()); add("") end

  add("== Headway's plan ==")
  for _, row in ipairs(rows) do add(QR.StripColors(row.text)) end
  return table.concat(L, "\n")
end

-- One call that does everything; returns all the pieces the window needs.
function QR.Compute()
  if QR.ScanBags then QR.YPcall(QR.ScanBags) end
  local st = QR.Gather()
  QR.MaybeYield()
  local r = QR.BuildRoute(st)
  QR.MaybeYield()
  local verdict = QR.GearVerdict(st, r)
  QR.MaybeYield()
  local dungeons, indexReady = {}, true
  if QR.DungeonAnalysis then
    local ok, d, ready = QR.YPcall(QR.DungeonAnalysis, st, verdict)
    if ok then dungeons, indexReady = d or {}, ready end
  end
  QR.MaybeYield()
  -- A dungeon run (from the session picker) replaces the stops with the way to the dungeon.
  local inRun = false
  if QR.ApplyDungeonRun then
    local ok, applied = QR.YPcall(QR.ApplyDungeonRun, r, st, dungeons)
    inRun = ok and applied or false
  end
  -- Exploring (Legacy: Explorer) replaces them with the way through a zone's undiscovered subzones.
  if not inRun and QR.ApplyExploreRoute then
    local ok, applied = QR.YPcall(QR.ApplyExploreRoute, r, st)
    inRun = ok and applied or false
  end
  if not inRun and QR.ApplyExploreOnTheWay then QR.YPcall(QR.ApplyExploreOnTheWay, r, st) end
  local tinfo = QR.AdviseLegs(r.stops, st)
  QR.MaybeYield()
  if QR.FoldHearthStops then
    local ok, moved = QR.YPcall(QR.FoldHearthStops, r, tinfo)
    if ok and moved then tinfo = QR.AdviseLegs(r.stops, st) end
  end
  if QR.MarkLevelUps then
    local ok, added = QR.YPcall(QR.MarkLevelUps, r, st)
    if ok and added then tinfo = QR.AdviseLegs(r.stops, st) end
  end
  -- neighbouring stops are one place (Steps.lua), with the trainer or turn-in next door in it
  if QR.MergeNearbyStops then
    local ok, merged = QR.YPcall(QR.MergeNearbyStops, r)
    if ok and merged then tinfo = QR.AdviseLegs(r.stops, st) end
  end
  if QR.ApplyBudget then
    local ok, t2 = QR.YPcall(QR.ApplyBudget, r, st, tinfo, QR.Opt and QR.Opt("budget") or 0)
    if ok and t2 then tinfo = t2 end
  end
  if r.cut and #r.cut > 0 and QR.MarkLevelUps then QR.YPcall(QR.MarkLevelUps, r, st, true) end
  if QR.HearthTip then QR.YPcall(QR.HearthTip, r, st, tinfo) end
  if QR.FlightPathTips then QR.YPcall(QR.FlightPathTips, r, st) end
  QR.MaybeYield()
  QR.MaybeYield()
  local abandon
  if QR.AbandonAnalysis then
    local ok, a = QR.YPcall(QR.AbandonAnalysis, st, r, dungeons)
    if ok then abandon = a end
  end
  QR.MaybeYield()
  -- the first place's steps, and the one that's Now (Steps.lua)
  if QR.BuildSteps and r.stops[1] then
    local ok, steps = QR.YPcall(QR.BuildSteps, r.stops[1], st.player)
    if ok then
      r.steps = steps
      local ok2, now = QR.YPcall(QR.PickNow, steps, st.player)
      if ok2 then r.now = now end
    end
  end
  local rows = QR.Render(st, r, tinfo, verdict, dungeons, indexReady, abandon)
  return { st = st, route = r, travel = tinfo, verdict = verdict, rows = rows, dungeons = dungeons, abandon = abandon,
    dungeonsReady = indexReady }
end
