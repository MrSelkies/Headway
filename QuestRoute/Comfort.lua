-- Headway: comfort. Fades out of the way in combat, hints on NPC tooltips, a summary of
-- errands when you enter a town, a session goal and recap, accent colors and gentle fades.
-- All read-only: it changes how Headway looks, never anything about your character.

local _, ns = ...
local QR = ns.QR

------------------------------------------------------------------------------------------
-- Fades (also used for windows opening and rows appearing)
------------------------------------------------------------------------------------------

local fading = {}
local animator = CreateFrame("Frame")
animator:Hide()
animator:SetScript("OnUpdate", function(self, dt)
  local any = false
  for f, a in pairs(fading) do
    a.t = a.t + (dt or 0)
    local k = math.min(1, a.t / a.dur)
    f:SetAlpha(a.from + (a.to - a.from) * k)
    if k >= 1 then fading[f] = nil else any = true end
  end
  if not any then self:Hide() end
end)

function QR.FadeTo(f, to, dur)
  if not f then return end
  local from = f:GetAlpha() or 1
  if math.abs(from - to) < 0.01 then f:SetAlpha(to) fading[f] = nil return end
  fading[f] = { from = from, to = to, t = 0, dur = dur or 0.25 }
  animator:Show()
end

function QR.StopFade(f) fading[f] = nil end

function QR.FadeIn(f, dur)
  if not f then return end
  if QR.Opt and QR.Opt("motion") == false then f:SetAlpha(1) return end
  f:SetAlpha(0)
  QR.FadeTo(f, QR.InCombat and QR.CombatAlpha() or 1, dur or 0.18)
end

------------------------------------------------------------------------------------------
-- 1. Out of the way in combat
------------------------------------------------------------------------------------------

QR.InCombat = false
function QR.CombatAlpha() return ((QR.Opt and QR.Opt("combatAlpha")) or 20) / 100 end

local function Windows()
  return { _G.QuestRouteFrame, _G.QuestRouteCompact }
end

function QR.OnCombat(inCombat)
  QR.InCombat = inCombat
  if QR.Opt and QR.Opt("fadeInCombat") == false then return end
  for _, f in ipairs(Windows()) do
    if f and f:IsShown() then QR.FadeTo(f, inCombat and QR.CombatAlpha() or 1, inCombat and 0.3 or 0.5) end
  end
end

-- After changing the fade settings: apply them right away if you're in a fight.
function QR.ApplyCombatFade()
  if not QR.InCombat then return end
  local on = not (QR.Opt and QR.Opt("fadeInCombat") == false)
  for _, f in ipairs(Windows()) do
    if f and f:IsShown() then QR.FadeTo(f, on and QR.CombatAlpha() or 1, 0.2) end
  end
end

------------------------------------------------------------------------------------------
-- 3. Hints on NPC tooltips
------------------------------------------------------------------------------------------

-- name -> { turnins, xp, pickups, later, stop, extra = { "new flight path", ... } }
local hints
function QR.ClearHints() hints = nil end

local function BuildHints()
  hints = {}
  local r = QR.last and QR.last.route
  if not r then return hints end
  local function H(name)
    if not name then return nil end
    hints[name] = hints[name] or { turnins = 0, xp = 0, pickups = {}, later = 0, extra = {} }
    return hints[name]
  end
  local function scan(list, numbered)
    for i, s in ipairs(list or {}) do
      for _, it in ipairs(s.items or {}) do
        local q = it.q
        local h = q.npc and H(q.npc)
        if h then
          if numbered and not h.stop then h.stop = i end
          if q.bucket == "turnin" and q.projected then h.later = h.later + 1
          elseif q.bucket == "turnin" then h.turnins = h.turnins + 1; h.xp = h.xp + (q.xp or 0)
          elseif q.bucket == "pickup" then h.pickups[#h.pickups + 1] = q.title end
        end
      end
      if s.kind and s.label and s.kind ~= "explore" then
        local h = H(s.label)
        local word = (s.kind == "trainer" and "train here") or (s.kind == "repair" and "repair here")
          or (s.kind == "vendor" and "sell junk here") or (s.kind == "ah" and "auction house stop")
          or (s.kind == "explore" and "explore it")
          or (s.kind == "dungeon" and "dungeon entrance") or s.kind
        h.extra[#h.extra + 1] = word
        if numbered and not h.stop then h.stop = i end
      end
      if numbered and s.fpTip and s.fpTip.name then table.insert(H(s.fpTip.name).extra, "new flight path for you") end
      if numbered and s.hearthTip and s.hearthTip.inn and s.hearthTip.inn.name then
        table.insert(H(s.hearthTip.inn.name).extra, "set your hearth here (saves ~" .. QR.FormatTime(s.hearthTip.saving) .. ")")
      end
    end
  end
  scan(r.stops, true)
  scan(r.outOfWay, false)
  return hints
end

local function AddHint(tip, unit)
  if QR.Opt and QR.Opt("npcTooltips") == false then return end
  if not unit or not (UnitExists and UnitExists(unit)) or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
  local name = UnitName and UnitName(unit)
  local h = name and (hints or BuildHints())[name]
  if not h then return end
  local parts = {}
  if h.turnins > 0 then
    parts[#parts + 1] = "turn in " .. h.turnins .. " here" .. (h.xp > 0 and (" (+" .. QR.FormatNumber(h.xp) .. " xp)") or "")
  end
  if #h.pickups > 0 then parts[#parts + 1] = "pick up " .. (#h.pickups == 1 and h.pickups[1] or (#h.pickups .. " quests")) end
  if h.later > 0 then parts[#parts + 1] = h.later .. " to turn in here later" end
  for _, e in ipairs(h.extra) do parts[#parts + 1] = e end
  if #parts == 0 then return end
  local c = QR.Theme.gold
  tip:AddLine("Headway: " .. table.concat(parts, ", ") .. (h.stop and (" - stop " .. h.stop) or ""), c[1], c[2], c[3], true)
  tip:Show()
end

local function HookTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip)
      if tip ~= GameTooltip then return end
      local _, unit = tip:GetUnit()
      pcall(AddHint, tip, unit)
    end)
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tip)
      local _, unit = tip:GetUnit()
      pcall(AddHint, tip, unit or "mouseover")
    end)
  end
end
QR.AddNpcHint = AddHint

------------------------------------------------------------------------------------------
-- 4. Errands in town
------------------------------------------------------------------------------------------

QR.townRadius = 400
local lastTownToast = {}

function QR.TownErrands(p)
  local r = QR.last and QR.last.route
  if not (r and p and p.x) then return nil end
  local city = QR.CityOf and QR.CityOf(p)
  local turnins, pickups, services, time = 0, 0, {}, 0
  for _, s in ipairs(r.stops) do
    local here = s.cont == p.cont and ((city and QR.CityOf(s) == city) or (QR.Dist(p, s) or 1e9) <= QR.townRadius)
    if here then
      for _, it in ipairs(s.items or {}) do
        if it.q.bucket == "turnin" and not it.q.projected then turnins = turnins + 1
        elseif it.q.bucket == "pickup" then pickups = pickups + 1 end
      end
      if s.kind then services[#services + 1] = (s.kind == "trainer" and "trainer") or (s.kind == "ah" and "auction house")
        or (s.kind == "vendor" and "vendor") or (s.kind == "dungeon" and "dungeon entrance")
        or (s.kind == "explore" and ("explore " .. (s.label or "a subzone"))) or s.kind end
      time = time + (QR.StopWorkTime and QR.StopWorkTime(s) or 30) + ((s.travel and s.travel.mode == "walk" and s.travel.time) or 30)
    end
  end
  local parts = {}
  if turnins > 0 then parts[#parts + 1] = turnins .. " turn-in" .. (turnins == 1 and "" or "s") end
  if pickups > 0 then parts[#parts + 1] = pickups .. " pick-up" .. (pickups == 1 and "" or "s") end
  for _, sv in ipairs(services) do parts[#parts + 1] = sv end
  -- supplies you're out of or low on (only those a vendor sells)
  local buy = {}
  if city and QR.SuppliesNeeded then
    local ok, list = pcall(QR.SuppliesNeeded)
    for _, s in ipairs(ok and list or {}) do if not s.farmed then buy[#buy + 1] = s end end
  end
  if #buy > 0 then parts[#parts + 1] = "buy " .. QR.SuppliesBuyText(buy) end
  if #parts == 0 or ((turnins + pickups + #services) < 2 and #buy == 0) then return nil end
  return table.concat(parts, ", "), time
end

function QR.OnAreaChanged()
  if QR.Opt and QR.Opt("townSummary") == false then return end
  local p = QR.PlayerPosition and QR.PlayerPosition()
  if not (p and p.x) then return end
  local town = (GetSubZoneText and GetSubZoneText()) or ""
  if town == "" then town = (GetZoneText and GetZoneText()) or "" end
  local city = QR.CityOf and QR.CityOf(p)
  if city then town = QR.cities[city] or town end
  if town == "" then return end
  local now = GetTime and GetTime() or 0
  if lastTownToast[town] and now - lastTownToast[town] < 600 then return end
  local what, time = QR.TownErrands(p)
  if not what then return end
  lastTownToast[town] = now
  QR.ShowToast("While you're in " .. town, what .. "  (~" .. QR.FormatTime(time) .. ")", "pin", QR.Theme.gold, "town")
end

------------------------------------------------------------------------------------------
-- 5. Session goal and recap
------------------------------------------------------------------------------------------

local S = { start = nil, startLevel = nil, turnins = 0, best = nil, goalShown = false, lastRecap = 0 }
QR.sessionStats = S

function QR.SessionStart()
  S.start = GetTime and GetTime() or 0
  S.startLevel = UnitLevel and UnitLevel("player") or 0
end

function QR.SessionTurnIn() S.turnins = S.turnins + 1 end

function QR.SessionBestStop(name, xp)
  if xp and xp > 0 and (not S.best or xp > S.best.xp) then S.best = { name = name, xp = xp } end
end

function QR.SessionSummary()
  local now = GetTime and GetTime() or 0
  local mins = S.start and (now - S.start) or 0
  local level = UnitLevel and UnitLevel("player") or 0
  return {
    time = mins, xp = QR.sessionXP or 0, levels = (S.startLevel and level - S.startLevel) or 0,
    stops = QR.session and QR.session.stopsDone or 0, turnins = S.turnins, best = S.best,
  }
end

-- The login check-in: where the route takes you today, as a few short lines.
local GOLDC, GREYC, GREENC = "|cfff0c45a", "|cff9a9484", "|cff7fd67f"
local function Line(label, text) return GOLDC .. label .. "|r  " .. text end

-- XP needed to go from (level, xp) forward by `gain`: returns the level and fraction you end at.
local function EndLevel(level, xp, xpMax, gain)
  local need = xpMax - xp
  local frac
  while gain >= need and level < (QR.maxLevel or 60) do
    gain = gain - need
    level = level + 1
    need = (QR.xpToLevel and QR.xpToLevel[level]) or need
  end
  frac = need > 0 and (1 - (need - gain) / need) or 0
  if level >= (QR.maxLevel or 60) then frac = 0 end
  -- the fraction is into `level`: how far along the bar you'd be
  local full = (QR.xpToLevel and QR.xpToLevel[level]) or need
  return level, full > 0 and math.max(0, math.min(1, (full - (need - gain)) / full)) or frac
end

function QR.CheckInLines(result)
  local r, st, tinfo = result.route, result.st or {}, result.travel or {}
  local stops = r.stops or {}
  local lines = {}

  -- High priority first: the same things the High priority card lists
  local pri = {}
  local v = result.verdict
  if v and v.level == "high" then pri[#pri + 1] = "Gear: " .. (v.advice or "upgrade your gear") end
  for _, b in ipairs(QR.GSBagUpgrades and QR.GSBagUpgrades() or {}) do
    pri[#pri + 1] = "Equip " .. b.name .. " from your bags (" .. (QR.GSDescribe and QR.GSDescribe(b.pct, b.slot) or b.slot) .. ")"
  end
  for _, p in ipairs(pri) do lines[#lines + 1] = "|cffff9b30Priority|r  " .. p end

  -- Dungeons you could do at your level: options, not priorities
  local WORD = { high = "good with a group", medium = "join if one's going", low = "if a group invites you" }
  local dl = {}
  for _, d in ipairs(result.dungeons or {}) do
    local worth = d.level == "high" or d.level == "medium" or (d.level == "low" and ((d.log and #d.log > 0) or d.gear))
    if worth and #dl < 3 then dl[#dl + 1] = d.name .. GREYC .. " (" .. WORD[d.level] .. ")|r" end
  end
  if #dl > 0 then lines[#lines + 1] = Line("Dungeons", table.concat(dl, ", ")) end

  -- XP and time
  local routeXP = 0
  for _, s in ipairs(stops) do
    for _, it in ipairs(s.items or {}) do
      if it.q.bucket ~= "pickup" and not it.q.projected and it.q.xp then routeXP = routeXP + it.q.xp end
    end
  end
  local t = tinfo.routeTime or 0
  local perHour = (t > 60 and routeXP > 0) and math.floor(routeXP / t * 3600 / 100 + 0.5) * 100 or nil
  lines[#lines + 1] = Line("Route", #stops .. " stop" .. (#stops == 1 and "" or "s") ..
    (t > 0 and (", ~" .. QR.FormatTime(t)) or "") ..
    (routeXP > 0 and ("  -  +" .. QR.FormatNumber(routeXP) .. " xp") or "") ..
    (perHour and (GREYC .. "  (~" .. QR.FormatNumber(perHour) .. "/hour)|r") or ""))

  -- Goal: the next level, and where the whole route leaves you
  local level, xp, xpMax = st.level or 1, st.xp or 0, st.xpMax or 0
  for k, s in ipairs(stops) do
    if s.ding then
      lines[#lines + 1] = Line("Goal", "Level " .. s.ding .. " in ~" .. QR.FormatTime(s.eta or 0) .. GREYC .. "  (stop " .. k .. ")|r")
      break
    end
  end
  if xpMax > 0 and routeXP > 0 then
    local endL, endF = EndLevel(level, xp, xpMax, routeXP)
    lines[#lines + 1] = Line("Finish", "level " .. endL .. GREYC .. string.format(" and %d%% if you do it all", math.floor(endF * 100)) .. "|r")
  end
  local rested = (xpMax > 0 and st.rested) and st.rested / xpMax or 0
  if rested >= 0.05 then
    lines[#lines + 1] = Line("Rested", string.format("%d%% of a level", math.floor(rested * 100)) .. GREYC .. " (double XP from kills)|r")
  end

  -- Training
  local trainNow = false
  for _, s in ipairs(stops) do if s.kind == "trainer" and not s.afterDing then trainNow = true end end
  local trainAt = {}
  for k, s in ipairs(stops) do
    if s.ding and QR.NeedsTraining then
      -- every level reached at this stop that brings spells
      if QR.NeedsTraining(s.ding) then trainAt[#trainAt + 1] = "level " .. s.ding .. GREYC .. " (stop " .. k .. ")|r" end
    end
  end
  if trainNow then
    local what = "new spells waiting now"
    if QR.TrainingAdvice then
      local ok, adv = pcall(QR.TrainingAdvice, level)
      local text = ok and adv and QR.TrainingText(adv, 2)
      if text then what = "worth training now: " .. text end
    end
    lines[#lines + 1] = Line("Training", what .. (#trainAt > 0 and (GREYC .. "; again at|r " .. table.concat(trainAt, ", ")) or ""))
  elseif #trainAt > 0 then
    lines[#lines + 1] = Line("Training", "new spells at " .. table.concat(trainAt, ", "))
  end

  -- Class quests: core ones on the route, optional ones left off
  local cq = result.st and result.st.classQuests
  if cq then
    local names, seen = {}, {}
    for _, c in ipairs(cq.core) do
      local k = c.what or c.q.title
      if k and not seen[k] and #names < 2 then seen[k] = true; names[#names + 1] = k end
    end
    local held = 0
    for _, o in ipairs(cq.optional) do if not o.added then held = held + 1 end end
    if #names > 0 or held > 0 then
      lines[#lines + 1] = Line("Class", (#names > 0 and (table.concat(names, " and ") .. " on the route") or "") ..
        (held > 0 and ((#names > 0 and GREYC .. "; " or GREYC) .. held .. " optional left off (Class quests card)|r") or ""))
    end
  end

  -- Supplies your class uses up
  local okS, supplies = pcall(function() return QR.SuppliesText and QR.SuppliesText() end)
  if okS and supplies then lines[#lines + 1] = Line("Supplies", supplies) end

  -- Talents: points waiting, and what the leveling build takes next
  local talentText = QR.TalentReminder and QR.TalentReminder()
  if talentText then lines[#lines + 1] = Line("Talents", talentText) end

  -- Milestones: dungeons coming into range, gear you'll be able to wear
  if xpMax > 0 and routeXP > 0 then
    local endL = EndLevel(level, xp, xpMax, routeXP)
    local ms = {}
    if endL > level then
      local enemy = st.faction == "Horde" and "The Stockade" or st.faction == "Alliance" and "Ragefire Chasm" or nil
      local opens = {}
      for name, band in pairs(QR.dungeonLevels or {}) do
        local at = band[1] - 1
        if name ~= enemy and at > level and at <= endL then opens[#opens + 1] = { name = name, at = at } end
      end
      table.sort(opens, function(x, y) return x.at < y.at end)
      for i = 1, math.min(2, #opens) do ms[#ms + 1] = opens[i].name .. " at " .. opens[i].at end
      local api = QR.GS and QR.GS()
      if api then
        local ok, ups = pcall(api.GetUpgrades)
        local n = 0
        for _, u in ipairs(ok and ups or {}) do
          if u.later and u.later > level and u.later <= endL and n < 2 then
            n = n + 1
            ms[#ms + 1] = ((u.link and u.link:match("%[(.-)%]")) or "an upgrade") .. " wearable at " .. u.later
          end
        end
      end
      if QR.TalentMilestones then
        local okT, tm = pcall(QR.TalentMilestones, level, endL)
        for i = math.min(2, okT and #tm or 0), 1, -1 do table.insert(ms, 1, tm[i].name .. " at " .. tm[i].level) end
      end
      if endL >= 40 and level < 40 then table.insert(ms, 1, "level 40: riding") end
      if endL >= 10 and level < 10 then table.insert(ms, 1, "level 10: talents") end
    end
    if #ms > 0 then lines[#lines + 1] = Line("Coming up", table.concat(ms, ", ")) end
  end

  -- Where the time goes
  local byZone, order = {}, {}
  for _, s in ipairs(stops) do
    local z = QR.MapName(s.uiMap) or "?"
    if not byZone[z] then byZone[z] = 0; order[#order + 1] = z end
    byZone[z] = byZone[z] + (s.travel and s.travel.time or 0) + (QR.StopWorkTime and QR.StopWorkTime(s) or 0)
  end
  table.sort(order, function(x, y) return byZone[x] > byZone[y] end)
  if order[1] and t > 0 then
    local z = order[1]
    lines[#lines + 1] = Line("Mostly in", z .. GREYC .. string.format(" (~%s, %d%% of the route)", QR.FormatTime(byZone[z]),
      math.floor(byZone[z] / t * 100 + 0.5)) .. "|r" .. (order[2] and (GREYC .. ", then " .. order[2] .. "|r") or ""))
  end

  -- Good to know
  local notes = {}
  if r.hearthTip then notes[#notes + 1] = "set your hearth at stop " .. r.hearthTip.stop .. " (saves ~" .. QR.FormatTime(r.hearthTip.saving) .. ")" end
  local fps = 0
  for _, s in ipairs(stops) do if s.fpTip then fps = fps + 1 end end
  if fps > 0 then notes[#notes + 1] = fps .. " new flight path" .. (fps == 1 and "" or "s") .. " on the way" end
  if #notes > 0 then lines[#lines + 1] = Line("Also", table.concat(notes, "; ")) end
  return lines
end

-- A greeting for the top of the check-in: picked at random, never the same twice in a row.
QR.greetings = {
  any = {
    "Welcome back, %s", "Good to see you, %s", "Ready when you are, %s", "Back in Azeroth, %s",
    "Let's get you leveled, %s", "The road awaits, %s", "Another adventure, %s?", "Your quests missed you, %s",
    "Hearthstone packed, %s?", "Let's make some progress, %s", "Onward, %s", "Adventure calls, %s",
    "Right where you left off, %s", "The world kept turning, %s", "Let's see what today brings, %s",
    "Glad you're back, %s", "Welcome home, %s", "There you are, %s", "Look who's back: %s",
    "The quest log is waiting, %s", "Boots laced, %s?", "Packs ready, %s?", "Fresh day, fresh quests, %s",
    "Time to make some XP, %s", "Let's find some trouble, %s", "Off we go, %s", "Map's ready, %s",
    "Your adventure continues, %s", "Back for more, %s?", "The trail is warm, %s", "Quest givers are waving, %s",
    "Somewhere, an NPC needs ten of something, %s", "Grab your gear, %s", "Let's go, %s",
    "The wilds are calling, %s", "A good day for questing, %s", "Ready for the next chapter, %s?",
    "Every level counts, %s", "One quest at a time, %s", "Let's cover some ground, %s",
    "Exclamation marks await, %s", "The road goes ever on, %s", "Your mount is optional, your spirit isn't, %s",
    "Back to it, %s", "Let's write the next page, %s", "Plenty to do today, %s",
    "Nice to see you again, %s", "Hope you brought snacks, %s", "Ready to roll, %s?",
    "Turn-ins won't turn themselves in, %s", "XP bar looking hungry, %s", "Here we go again, %s",
    "The horizon's yours, %s", "Let's chase that next ding, %s", "No time like the present, %s",
  },
  morning = { "Good morning, %s", "Early start, %s?", "Rise and quest, %s", "Morning, %s: coffee and quests?",
    "Up with the sun, %s", "Fresh morning, fresh route, %s" },
  afternoon = { "Good afternoon, %s", "Afternoon run, %s?", "Afternoon adventures, %s?", "Perfect time for a session, %s" },
  evening = { "Good evening, %s", "Evening session, %s?", "Winding down with some quests, %s?", "Evening, %s: let's make it count" },
  night = { "Burning the midnight oil, %s?", "Late-night run, %s?", "The night is young, %s", "Night owl, %s?",
    "Just one more quest, %s?", "The moon's out, %s: so are we" },
  weekend = { "Happy weekend, %s", "Weekend session, %s?", "A whole weekend of questing ahead, %s?" },
  Horde = { "Lok'tar, %s!", "Throm-ka, %s", "Strength and honor, %s", "For the Horde, %s!", "Zug zug, %s",
    "Blood and thunder, %s!", "Victory or death, %s", "The Horde endures, %s" },
  Alliance = { "Light be with you, %s", "For the Alliance, %s!", "Well met, %s", "Stand strong, %s",
    "For king and country, %s", "The Alliance welcomes you back, %s" },
  WARRIOR = { "Steel yourself, %s", "Sharpen that blade, %s", "Ready to charge, %s?",
    "Rage is building, %s", "Shield wall up, %s?", "Time to hit things, %s", "Battle stance, %s",
    "Armor polished, %s?", "Let them come, %s", "Every fight's a good fight, %s", "Heroic strikes await, %s",
    "Into the fray, %s", "Nothing a good swing can't fix, %s" },
  PALADIN = { "Light guide you, %s", "Righteous work awaits, %s", "Shield up, %s",
    "Blessings ready, %s?", "The Light shines on you, %s", "Seal of questing, %s", "Aura on, %s?",
    "Justice waits for no one, %s", "Hammer in hand, %s?", "Stand firm, %s", "Bubble's charged, %s",
    "By the Light, %s", "Lay on hands, then lay on quests, %s" },
  HUNTER = { "Happy hunting, %s", "Your pet missed you, %s", "Quiver full, %s?",
    "Tracking something, %s?", "Aspect of the questgiver, %s", "Ammo stocked, %s?", "Feed your pet, %s",
    "The wild is calling, %s", "Eyes sharp, %s", "Steady aim, %s", "Traps set, %s?",
    "Nothing escapes you, %s", "Let's bag some quests, %s" },
  ROGUE = { "Stay in the shadows, %s", "Daggers sharp, %s?", "Quietly now, %s",
    "Poisons applied, %s?", "Nobody saw you come back, %s", "Pockets to pick, %s?", "Stealth on, %s",
    "Strike first, %s", "In and out, %s", "Combo points ready, %s?", "Vanished and back again, %s",
    "Light on your feet, %s", "The shadows kept your spot, %s" },
  PRIEST = { "Walk in the Light, %s", "Shadow or Light today, %s?", "Faith keeps you going, %s",
    "Shields up, %s", "Spirit restored, %s?", "Heal thyself first, %s", "Prayers answered, %s",
    "The faithful return, %s", "Mind over matter, %s", "Renew and go, %s", "Holy work ahead, %s",
    "Fortitude on, %s?", "Let's spread some light, %s" },
  SHAMAN = { "The elements greet you, %s", "Totems ready, %s?", "The spirits are listening, %s",
    "Storm's brewing, %s", "Earth beneath, sky above, %s", "Ghost wolf ready, %s?", "Lightning in your hands, %s",
    "The ancestors watch, %s", "Flametongue on, %s?", "In tune with the world, %s", "Shock and awe, %s",
    "The winds favor you, %s", "Call the elements, %s" },
  MAGE = { "The arcane awaits, %s", "Conjured something tasty, %s?", "Spellbook open, %s?",
    "Mana full, %s?", "Blink and you're back, %s", "Frost or fire today, %s?", "Arcane Intellect up, %s?",
    "Portals are for later, %s", "Polymorph standing by, %s", "Knowledge is power, %s", "Water conjured, %s?",
    "Let's make things explode, %s", "The ley lines hum, %s" },
  WARLOCK = { "Your demons are restless, %s", "The Twisting Nether sends regards, %s", "Soul shards stocked, %s?",
    "Your minion awaits orders, %s", "Dots ready, %s?", "Fear is a tool, %s", "Life tap responsibly, %s",
    "The shadows whisper your name, %s", "Corruption spreads, %s", "Healthstones made, %s?", "Summon your will, %s",
    "Dark pacts await, %s", "Power has a price, %s" },
  DRUID = { "Nature welcomes you back, %s", "Which form today, %s?", "The wilds missed you, %s",
    "Bear, cat or tree today, %s?", "Roots and all, %s", "Mark of the Wild on, %s?", "The grove is quiet, %s",
    "Moonfire ready, %s", "Travel form, then quests, %s", "One with nature, %s", "Claws out, %s",
    "Balance in all things, %s", "The forest says hello, %s" },
}
QR.greetingMemory = 15 -- recent greetings that won't come up again

function QR.PickGreeting(result)
  local st = result and result.st or {}
  local name = st.name or ((UnitName and UnitName("player")) or "adventurer")
  local pool = {}
  local function add(list, weight) for _ = 1, (weight or 1) do for _, g in ipairs(list or {}) do pool[#pool + 1] = g end end end
  local G = QR.greetings
  add(G.any)
  local hour = tonumber(date and date("%H") or 12) or 12
  if hour >= 5 and hour < 12 then add(G.morning, 2) elseif hour < 18 and hour >= 12 then add(G.afternoon, 2)
  elseif hour >= 18 and hour < 23 then add(G.evening, 2) else add(G.night, 2) end
  local wday = tonumber(date and date("%w") or 3) or 3
  if wday == 0 or wday == 6 then add(G.weekend) end
  add(G[st.faction or ""])
  local classFile = UnitClass and select(2, UnitClass("player"))
  add(G[classFile or ""], 2)
  -- a little context goes a long way
  local xpMax = st.xpMax or 0
  if xpMax > 0 and (st.xp or 0) / xpMax >= 0.85 then
    for _ = 1, 4 do pool[#pool + 1] = "Almost there, %s: level " .. ((st.level or 0) + 1) .. " is close" end
  elseif xpMax > 0 and (st.rested or 0) / xpMax >= 0.5 then
    for _ = 1, 3 do pool[#pool + 1] = "Well rested, %s!" end
  end
  -- skip anything shown recently
  QuestRouteDB = QuestRouteDB or {}
  local recent = QuestRouteDB.recentGreetings or {}
  local seen = {}
  for _, g in ipairs(recent) do seen[g] = true end
  local fresh = {}
  for _, g in ipairs(pool) do if not seen[g] then fresh[#fresh + 1] = g end end
  if #fresh == 0 then fresh = pool end
  local pick = fresh[math.random(#fresh)]
  table.insert(recent, 1, pick)
  for i = #recent, QR.greetingMemory + 1, -1 do recent[i] = nil end
  QuestRouteDB.recentGreetings = recent
  QuestRouteDB.lastGreeting = nil
  return pick:format(name)
end

-- Once, after the first plan of the session (and on /hw checkin).
function QR.ShowCheckIn(result, force)
  result = result or QR.last
  if not (result and result.route) then return end
  if #(result.route.stops or {}) == 0 and not force then return end
  local st = result.st or {}
  local ok, lines = pcall(QR.CheckInLines, result)
  if not ok then lines = {} end
  local okG, greeting = pcall(QR.PickGreeting, result)
  if not okG then greeting = "Today's route" end
  table.insert(lines, 1, GREYC .. "Today's route  -  level " .. (st.level or "?") .. (st.class and (" " .. st.class) or "") .. "|r")
  QR.ShowToast(greeting, table.concat(lines, "\n"), "star", QR.Theme.gold, "goal")
end

-- Waits (up to QR.checkInWait seconds after login) for the data that fills it in: Questie's
-- dungeon index and, when GearScout is installed, its first scan. Otherwise the check-in would miss
-- dungeons and gear that the window shows a few seconds later.
QR.checkInWait = 30

function QR.CheckInReady(result)
  if result.dungeonsReady == false then return false end
  if QR.DungeonIndexReady and not QR.DungeonIndexReady() then return false end
  if QR.GSInstalled and QR.GSInstalled() and not (QR.Opt and QR.Opt("useGearScout") == false) and not QR.GS() then return false end
  return true
end

function QR.MaybeShowGoal(result)
  if S.goalShown or not (result and result.route) then return end
  if QR.Opt and QR.Opt("sessionGoal") == false then S.goalShown = true return end
  if #(result.route.stops or {}) == 0 then return end
  local waited = (GetTime and GetTime() or 0) - (S.start or 0)
  if not QR.CheckInReady(result) and waited < QR.checkInWait then
    -- not yet: try again on a later refresh (and make sure there is one)
    if not S.retry and C_Timer and C_Timer.After then
      S.retry = true
      C_Timer.After(3, function() S.retry = false; if QR.RequestRefresh then QR.RequestRefresh() end end)
    end
    return
  end
  S.goalShown = true
  local function Next()
    if QR.ShowSessionPicker and not (QR.Opt and QR.Opt("sessionPicker") == false) then
      QR.ShowSessionPicker(result)
    else
      QR.ShowCheckIn(result)
    end
  end
  local okW, show = pcall(function() return QR.ShouldShowWhatsNew and QR.ShouldShowWhatsNew() end)
  if okW and show then QR.ShowWhatsNew(Next) else Next() end
end

-- When you rest in an inn or a city after a while: how the session went.
function QR.MaybeShowRecap()
  if QR.Opt and QR.Opt("sessionGoal") == false then return end
  if not (IsResting and IsResting()) then return end
  local now = GetTime and GetTime() or 0
  local sum = QR.SessionSummary()
  if sum.time < 1800 or now - S.lastRecap < 1800 or sum.xp <= 0 then return end
  S.lastRecap = now
  local parts = { "+" .. QR.FormatNumber(sum.xp) .. " xp" }
  if sum.levels > 0 then parts[#parts + 1] = sum.levels .. " level" .. (sum.levels == 1 and "" or "s") end
  if sum.stops > 0 then parts[#parts + 1] = sum.stops .. " stops" end
  parts[#parts + 1] = QR.FormatTime(sum.time)
  QR.ShowToast("Session so far", table.concat(parts, "  -  ") ..
    (sum.best and ("\nBest stop: " .. sum.best.name .. " (+" .. QR.FormatNumber(sum.best.xp) .. " xp)") or ""), "trend", QR.Theme.gold, "recap")
end

------------------------------------------------------------------------------------------
-- 10. Accent color
------------------------------------------------------------------------------------------

QR.accents = {
  gold = { 0.94, 0.77, 0.35 }, blue = { 0.40, 0.72, 0.98 }, green = { 0.45, 0.85, 0.50 },
  purple = { 0.72, 0.55, 0.98 }, teal = { 0.35, 0.85, 0.80 },
}
QR.iconButtons = QR.iconButtons or {}

function QR.AccentColor()
  local key = QR.Opt and QR.Opt("accent") or "gold"
  if key == "class" then
    local classFile = UnitClass and select(2, UnitClass("player"))
    local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if c then return { c.r, c.g, c.b } end
    key = "gold"
  end
  return QR.accents[key] or QR.accents.gold
end

function QR.ApplyAccent()
  local T = QR.Theme
  if not T then return end
  local a = QR.AccentColor()
  T.gold[1], T.gold[2], T.gold[3] = a[1], a[2], a[3]
  T.winBorder[1], T.winBorder[2], T.winBorder[3] = a[1] * 0.58, a[2] * 0.58, a[3] * 0.58
  T.cardBorder[1], T.cardBorder[2], T.cardBorder[3] = a[1] * 0.36, a[2] * 0.36, a[3] * 0.36
  for _, name in ipairs({ "QuestRouteFrame", "QuestRouteCompact", "QuestRouteOptions", "QuestRouteAlts", "QuestRouteCopy" }) do
    local f = _G[name]
    if f and f.SetBackdropBorderColor then f:SetBackdropBorderColor(T.winBorder[1], T.winBorder[2], T.winBorder[3], 1) end
  end
  for _, b in ipairs(QR.iconButtons) do
    if b.tex then b.tex:SetVertexColor(a[1], a[2], a[3]) end
  end
  if QR.Relayout then QR.Relayout() end
end

------------------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA",
  "ZONE_CHANGED", "PLAYER_UPDATE_RESTING" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    QR.SessionStart()
    pcall(HookTooltips)
    pcall(QR.ApplyAccent)
  elseif event == "PLAYER_REGEN_DISABLED" then
    QR.OnCombat(true)
  elseif event == "PLAYER_REGEN_ENABLED" then
    QR.OnCombat(false)
  elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" then
    if C_Timer and C_Timer.After then C_Timer.After(2, function() pcall(QR.OnAreaChanged) end) else pcall(QR.OnAreaChanged) end
  elseif event == "PLAYER_UPDATE_RESTING" then
    pcall(QR.MaybeShowRecap)
  end
end)

------------------------------------------------------------------------------------------
-- Context: pause inside dungeons and battlegrounds, step aside for cutscenes and for big
-- panels (mailbox, auction house, bank). Everything comes back as it was afterwards.
------------------------------------------------------------------------------------------

QR.context = { instance = nil, cinematic = false, panels = {} }

-- The dungeon or battleground you're in (name), or nil out in the world.
function QR.InstancePaused()
  if QR.Opt and QR.Opt("pauseInInstances") == false then return nil end
  return QR.context.instance
end

local function PanelOpen()
  if QR.Opt and QR.Opt("hideForPanels") == false then return false end
  for _, on in pairs(QR.context.panels) do if on then return true end end
  return false
end

-- Should Headway's extras (arrow, trail, tracker) step aside right now?
function QR.ContextHides(what)
  if QR.context.cinematic then return true end
  if what == "arrow" or what == "trail" then return QR.InstancePaused() ~= nil or PanelOpen() end
  if what == "compact" then return PanelOpen() end
  return false
end

local suspended = {}
local function Suspend(f, hide)
  if not f then return end
  if hide and f:IsShown() then suspended[f] = true; f:Hide()
  elseif not hide and suspended[f] then suspended[f] = nil; f:Show() end
end

function QR.ApplyContext()
  local cine = QR.context.cinematic
  Suspend(_G.QuestRouteFrame, cine)
  Suspend(_G.QuestRouteCompact, cine or QR.ContextHides("compact"))
  if QR.UpdateArrowVisibility then pcall(QR.UpdateArrowVisibility) end
  if QR.RouteDrawingChanged then pcall(QR.RouteDrawingChanged) end
end

local function CheckInstance()
  local inInstance, kind = false, nil
  if IsInInstance then inInstance, kind = IsInInstance() end
  local name
  if inInstance and kind ~= "none" then
    name = (GetInstanceInfo and GetInstanceInfo()) or (GetRealZoneText and GetRealZoneText()) or "a dungeon"
  end
  if name ~= QR.context.instance then
    QR.context.instance = name
    if QR.DungeonRunInstance then pcall(QR.DungeonRunInstance, name) end
    QR.ApplyContext()
    if QR.RequestRefresh then QR.RequestRefresh() end
  end
end
QR.CheckInstance = CheckInstance

local PANEL_EVENTS = {
  MAIL_SHOW = { "mail", true }, MAIL_CLOSED = { "mail", false },
  AUCTION_HOUSE_SHOW = { "ah", true }, AUCTION_HOUSE_CLOSED = { "ah", false },
  BANKFRAME_OPENED = { "bank", true }, BANKFRAME_CLOSED = { "bank", false },
}
local ctx = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "CINEMATIC_START", "CINEMATIC_STOP",
  "PLAY_MOVIE", "STOP_MOVIE", "MAIL_SHOW", "MAIL_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "BANKFRAME_OPENED", "BANKFRAME_CLOSED" }) do pcall(ctx.RegisterEvent, ctx, e) end
ctx:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    pcall(CheckInstance)
  elseif event == "CINEMATIC_START" or event == "PLAY_MOVIE" then
    QR.context.cinematic = true; QR.ApplyContext()
  elseif event == "CINEMATIC_STOP" or event == "STOP_MOVIE" then
    QR.context.cinematic = false; QR.ApplyContext()
  elseif PANEL_EVENTS[event] then
    local p = PANEL_EVENTS[event]
    QR.context.panels[p[1]] = p[2]
    QR.ApplyContext()
  end
end)
