-- Headway: small moments of progress. When you finish the next stop, a short toast says so
-- (with the XP it brought and how close the next level is), and the route counts it. Level-ups
-- get their own toast. Read-only: it watches events and your quest log, nothing more.

local _, ns = ...
local QR = ns.QR

QR.session = QR.session or { stopsDone = 0 }
local ICONS = "Interface\\AddOns\\QuestRoute\\Media\\Icons\\"

------------------------------------------------------------------------------------------
-- Toast
------------------------------------------------------------------------------------------

-- How long each kind of toast stays up (seconds). Hovering a toast pauses it; X closes it.
-- 3 seconds for every kind: longer ones felt like they hung around (Sam, 3 Dec).
QR.toastTimes = { goal = 3, recap = 3, town = 3, level = 3, stop = 3, default = 3 }
local MAX_TOASTS = 3
local toasts = {} -- visible, newest first
local pool = {}

-- Toasts can have different scales (the check-in is bigger), so stack them in screen units.
local function Restack()
  local y = -150
  for _, f in ipairs(toasts) do
    local sc = f:GetScale() or 1
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "TOP", 0, y / sc)
    y = y - ((f:GetHeight() or 52) * sc + 6)
  end
end

QR.checkInScale = 1.3 -- the login check-in is read once, carefully: make it bigger

local function Close(f)
  f:Hide()
  for i, x in ipairs(toasts) do if x == f then table.remove(toasts, i) break end end
  pool[#pool + 1] = f
  Restack()
end

local function NewToast()
  local f = table.remove(pool)
  if f then return f end
  f = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(300, 52)
  f:SetFrameStrata("HIGH")
  f:EnableMouse(true)
  local T = QR.Theme
  QR.SkinFlat(f, T.winBg, T.winBorder, 0.94)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(26, 26)
  f.icon:SetPoint("LEFT", 12, 0)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, 2)
  f.title:SetJustifyH("LEFT")
  f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
  f.sub:SetJustifyH("LEFT")
  f.close = QR.IconButton(f, "close", "Close", function() Close(f) end, 12)
  f.close:SetPoint("TOPRIGHT", -6, -6)
  f:SetScript("OnEnter", function(self) self.hover = true end)
  f:SetScript("OnLeave", function(self) self.hover = false end)
  f:SetScript("OnUpdate", function(self, dt)
    -- the first frame after a loading screen can report several seconds at once: don't count that
    dt = math.min(dt or 0, 0.1)
    if self.hover then self:SetAlpha(1) return end
    self.t = (self.t or 0) + dt
    local t, life = self.t, self.life or 3
    if t < 0.25 then self:SetAlpha(t / 0.25)
    elseif t < life - 0.8 then self:SetAlpha(1)
    elseif t < life then self:SetAlpha((life - t) / 0.8)
    else Close(self) end
  end)
  return f
end

-- kind: "goal", "recap", "town", "level", "stop" (sets how long it stays up)
function QR.ShowToast(title, sub, iconKey, color, kind)
  if QR.Opt and QR.Opt("showToasts") == false then return end
  if #toasts >= MAX_TOASTS then Close(toasts[#toasts]) end
  local f = NewToast()
  f.title:SetText(title or "")
  f.sub:SetText(sub or "")
  f.icon:SetTexture(ICONS .. (iconKey or "check"))
  local c = color or QR.Theme.gold
  f.icon:SetVertexColor(c[1], c[2], c[3])
  local lines = select(2, (sub or ""):gsub("\n", "\n")) + 1
  if lines > 2 then
    -- a longer note (the login check-in): a wider panel with wrapped lines
    f.sub:SetWidth(420)
    if f.sub.SetWordWrap then f.sub:SetWordWrap(true) end
    f.sub:SetSpacing(3)
    f:SetWidth(480)
    f.icon:ClearAllPoints(); f.icon:SetPoint("TOPLEFT", 12, -12)
  else
    f.sub:SetWidth(0)
    f.sub:SetSpacing(0)
    local w = math.max(f.title:GetStringWidth() or 0, f.sub:GetStringWidth() or 0)
    f:SetWidth(math.max(240, math.min(480, w + 80)))
    f.icon:ClearAllPoints(); f.icon:SetPoint("LEFT", 12, 0)
  end
  local h = f.sub:GetStringHeight()
  if not h or h <= 0 then h = 14 * lines + (lines > 2 and 3 * lines or 0) end
  f:SetHeight(42 + h)
  f.life = QR.toastTimes[kind or "default"] or QR.toastTimes.default
  local base = (QR.UIScale and QR.UIScale()) or 1
  f:SetScale(base * (kind == "goal" and QR.checkInScale or 1))
  f.t, f.hover = 0, false
  f:SetAlpha(0)
  f:Show()
  table.insert(toasts, 1, f)
  Restack()
  if QR.Opt and QR.Opt("toastSound") then
    local kit = SOUNDKIT and (SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.IG_QUEST_LOG_OPEN)
    if kit and PlaySound then pcall(PlaySound, kit) end
  end
  return f
end

------------------------------------------------------------------------------------------
-- Did you just finish the stop that was next?
------------------------------------------------------------------------------------------

local recentTurnins = {}
function QR.NoteTurnIn(qid)
  if qid then recentTurnins[qid] = (GetTime and GetTime()) or 0 end
  if QR.SessionTurnIn then QR.SessionTurnIn() end
end

local watching -- the stop that was next: { items = { {id, bucket} }, kind, xpAt, name }

local function StopName(s)
  if s.label then return s.label end
  local it = s.items and s.items[1]
  return it and it.q and it.q.title or QR.MapName(s.uiMap) or "stop"
end

local function Snapshot(s)
  local items = {}
  for _, it in ipairs(s.items or {}) do
    if it.q and it.q.id then
      items[#items + 1] = { id = it.q.id, bucket = it.q.bucket, projected = it.q.projected, title = it.q.title, npc = it.q.npc,
        xp = it.q.xp }
    end
  end
  return { items = items, kind = s.kind, label = s.label, sig = s.sig, xpAt = QR.sessionXP or 0, name = StopName(s),
    cont = s.cont, x = s.x, y = s.y, stop = s }
end

local function InLog(st)
  local inLog = {}
  for _, q in ipairs(st.quests or {}) do if q.id then inLog[q.id] = q end end
  return inLog
end

-- An item is done when: its turn-in happened, its quest work is complete, or its pick-up is in your log.
local function ItemDone(it, inLog)
  local q = inLog[it.id]
  if it.bucket == "turnin" then return recentTurnins[it.id] ~= nil
  elseif it.bucket == "pickup" then return q ~= nil end
  return (q and q.complete) or recentTurnins[it.id] ~= nil
end

local function Done(w, st)
  if w.kind or #w.items == 0 then return false end -- service stops aren't counted
  local inLog = InLog(st)
  for _, it in ipairs(w.items) do
    if QR.IsSkippedQuest and QR.IsSkippedQuest({ id = it.id }) then return false end
    if not ItemDone(it, inLog) then return false end
  end
  return true
end

------------------------------------------------------------------------------------------
-- "Here" checklist: once you reach the next stop, what to do there, ticked off as you go.
------------------------------------------------------------------------------------------

QR.arrivalRadius = 100 -- yards: within this of a stop, you're "here"

-- What's left of a quest's objectives, from your quest log: "0/4 Durotar Tiger Fur".
function QR.ObjectivesLeft(q)
  local left = {}
  for _, o in ipairs(q and q.objectives or {}) do
    if not o.finished and o.text and o.text ~= "" then
      local name, have, need = o.text:match("^(.-):%s*(%d+)%s*/%s*(%d+)")
      left[#left + 1] = name and (have .. "/" .. need .. " " .. name) or o.text
    end
  end
  return #left > 0 and table.concat(left, ", ") or nil
end

local function ItemText(it, inLog)
  if it.bucket == "turnin" then return "Turn in " .. (it.title or "?") .. (it.npc and (" to " .. it.npc) or "")
  elseif it.bucket == "pickup" then return "Pick up " .. (it.title or "?") .. (it.npc and (" from " .. it.npc) or "") end
  local left = inLog and QR.ObjectivesLeft(inLog[it.id])
  return (it.title or "?") .. (left and (": " .. left) or "")
end

-- { here = true, items = { { text, done } }, left = n, nextName } when you're at the next stop, else nil.
function QR.ArrivalChecklist()
  local w = watching
  if not (w and w.x) then return nil end
  local p = QR.PlayerPosition and QR.PlayerPosition()
  if not (p and p.x and p.cont == w.cont) then return nil end
  local dx, dy = p.x - w.x, p.y - w.y
  if dx * dx + dy * dy > QR.arrivalRadius * QR.arrivalRadius then
    -- among the mobs or objects of the stop's quest work counts as here, too
    -- (the route's current copy of the stop: it has the spawn areas of the quests still open)
    local stops = QR.last and QR.last.route and QR.last.route.stops or {}
    local cur = (stops[1] and stops[1].sig == w.sig) and stops[1] or w.stop
    local d
    if QR.NearestWorkPoint then d = select(2, QR.NearestWorkPoint(cur, p)) end
    if not (d and d <= QR.arrivalRadius) then return nil end
  end
  local st = QR.last and QR.last.st or {}
  local inLog = InLog(st)
  local out, left = {}, 0
  if w.kind then
    local word = (w.kind == "trainer" and "Train at ") or (w.kind == "repair" and "Repair at ") or (w.kind == "vendor" and "Sell junk at ")
      or (w.kind == "ah" and "Check the auction house: ") or (w.kind == "explore" and "Explore ") or ""
    out[1] = { text = word .. (w.label or "the NPC"), done = false, icon = w.kind }
    left = 1
  else
    for _, it in ipairs(w.items) do
      local d = ItemDone(it, inLog) and true or false
      local b = it.q and it.q.bucket
      out[#out + 1] = { text = ItemText(it, inLog), done = d,
        icon = (b == "turnin" and "turnin") or (b == "pickup" and "pickup") or "objective" }
      if not d then left = left + 1 end
    end
  end
  local stops = QR.last and QR.last.route and QR.last.route.stops or {}
  local nextStop = stops[1] and stops[1].sig ~= w.sig and stops[1] or stops[2]
  return { here = true, items = out, left = left, total = #out, nextName = nextStop and StopName(nextStop) or nil }
end

-- Called after every refresh with the new plan.
function QR.CheckProgress(result)
  if not (result and result.route) then return end
  local stops = result.route.stops or {}
  local first = stops[1]
  if watching and Done(watching, result.st or {}) then
    QR.session.stopsDone = (QR.session.stopsDone or 0) + 1
    local gained = (QR.sessionXP or 0) - (watching.xpAt or 0)
    if QR.SessionBestStop then QR.SessionBestStop(watching.name, gained) end
    local title = "Stop done" .. (gained > 0 and ("  |cff9ad86b+" .. QR.FormatNumber(gained) .. " xp|r") or "")
    local sub
    for k, s in ipairs(stops) do
      if s.ding then
        sub = (k == 1) and ("Level " .. s.ding .. " at the next stop") or (k .. " stops to level " .. s.ding)
        break
      end
    end
    if not sub then sub = first and ("Next: " .. StopName(first)) or "Route complete" end
    -- (no "Stop done" toast: Sam, 5 Dec; the count still updates the route card)
    watching = nil
    -- the window was drawn from this plan a moment ago: bring the route card's count up to date
    local done, n = QR.session.stopsDone, #stops
    for _, row in ipairs(result.rows or {}) do
      if row.kind == "card" and row.key == "route" and n > 0 then
        row.summary = done .. " done  -  " .. n .. (n == 1 and " stop" or " stops") .. " to go"
        row.progress = done / (done + n)
      end
    end
  end
  if first and (not watching or watching.sig ~= first.sig) then
    local xpAt = watching and watching.xpAt
    watching = Snapshot(first)
    -- the same work reordered shouldn't reset the XP count
    if xpAt and not watching.kind then watching.xpAt = math.min(watching.xpAt, xpAt) end
  elseif not first then
    watching = nil
  end
  for id, t in pairs(recentTurnins) do
    if (GetTime and GetTime() or 0) - t > 120 then recentTurnins[id] = nil end
  end
end

function QR.OnLevelUp(level)
  level = level or (UnitLevel and UnitLevel("player")) or 0
  local sub
  if QR.NeedsTraining and QR.NeedsTraining(level) then
    sub = "New spells at your class trainer"
    if QR.TrainingAdvice then
      local ok, adv = pcall(QR.TrainingAdvice, level, true)
      local text = ok and adv and QR.TrainingText(adv, 2)
      if text then sub = "Worth training: " .. text end
    end
  else
    local n = QR.last and QR.last.route and #QR.last.route.stops or 0
    sub = n > 0 and ("Route continues: " .. n .. " stop" .. (n == 1 and "" or "s")) or "Nice work"
  end
  -- a talent point to spend: say which one the leveling build takes
  if level >= 10 and QR.TalentAdvice then
    local ok, adv = pcall(QR.TalentAdvice, 1)
    local p = ok and adv and adv.next[1]
    if p then sub = sub .. "\nTalent: " .. QR.TalentPointText(p) end
  end
  QR.ShowToast("Level " .. level .. "!", sub, "star", QR.Theme.gold, "level")
end
