-- Quest Route: small moments of progress. When you finish the next stop, a short toast says so
-- (with the XP it brought and how close the next level is), and the route counts it. Level-ups
-- get their own toast. Read-only: it watches events and your quest log, nothing more.

local _, ns = ...
local QR = ns.QR

QR.session = QR.session or { stopsDone = 0 }
local ICONS = "Interface\\AddOns\\QuestRoute\\Media\\Icons\\"

------------------------------------------------------------------------------------------
-- Toast
------------------------------------------------------------------------------------------

local toast
local function BuildToast()
  toast = CreateFrame("Frame", "QuestRouteToast", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  toast:SetSize(300, 50)
  toast:SetPoint("TOP", UIParent, "TOP", 0, -150)
  toast:SetFrameStrata("HIGH")
  local T = QR.Theme
  QR.SkinFlat(toast, T.winBg, T.winBorder, 0.92)
  toast.icon = toast:CreateTexture(nil, "ARTWORK")
  toast.icon:SetSize(26, 26)
  toast.icon:SetPoint("LEFT", 12, 0)
  toast.title = toast:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  toast.title:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, 1)
  toast.title:SetJustifyH("LEFT")
  toast.sub = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  toast.sub:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -3)
  toast.sub:SetJustifyH("LEFT")
  toast:Hide()
  toast:SetScript("OnUpdate", function(self, dt)
    self.t = (self.t or 0) + (dt or 0)
    local t = self.t
    if t < 0.25 then self:SetAlpha(t / 0.25)
    elseif t < 3.4 then self:SetAlpha(1)
    elseif t < 4.0 then self:SetAlpha(1 - (t - 3.4) / 0.6)
    else self:Hide() end
  end)
end

function QR.ShowToast(title, sub, iconKey, color)
  if QR.Opt and QR.Opt("showToasts") == false then return end
  if not toast then BuildToast() end
  toast.title:SetText(title or "")
  toast.sub:SetText(sub or "")
  toast.icon:SetTexture(ICONS .. (iconKey or "check"))
  local c = color or QR.Theme.gold
  toast.icon:SetVertexColor(c[1], c[2], c[3])
  local w = math.max(toast.title:GetStringWidth() or 0, toast.sub:GetStringWidth() or 0)
  toast:SetWidth(math.max(220, math.min(460, w + 64)))
  toast.t = 0
  toast:SetAlpha(0)
  toast:Show()
  if QR.Opt and QR.Opt("toastSound") then
    local kit = SOUNDKIT and (SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.IG_QUEST_LOG_OPEN)
    if kit and PlaySound then pcall(PlaySound, kit) end
  end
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
    cont = s.cont, x = s.x, y = s.y }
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

QR.arrivalRadius = 45 -- yards

local function ItemText(it)
  if it.bucket == "turnin" then return "Turn in " .. (it.title or "?") .. (it.npc and (" to " .. it.npc) or "")
  elseif it.bucket == "pickup" then return "Pick up " .. (it.title or "?") .. (it.npc and (" from " .. it.npc) or "") end
  return "Finish " .. (it.title or "?")
end

-- { here = true, items = { { text, done } }, left = n, nextName } when you're at the next stop, else nil.
function QR.ArrivalChecklist()
  local w = watching
  if not (w and w.x) then return nil end
  local p = QR.PlayerPosition and QR.PlayerPosition()
  if not (p and p.x and p.cont == w.cont) then return nil end
  local dx, dy = p.x - w.x, p.y - w.y
  if dx * dx + dy * dy > QR.arrivalRadius * QR.arrivalRadius then return nil end
  local st = QR.last and QR.last.st or {}
  local inLog = InLog(st)
  local out, left = {}, 0
  if w.kind then
    local word = (w.kind == "trainer" and "Train at ") or (w.kind == "repair" and "Repair at ") or (w.kind == "vendor" and "Sell junk at ")
      or (w.kind == "ah" and "Check the auction house: ") or ""
    out[1] = { text = word .. (w.label or "the NPC"), done = false }
    left = 1
  else
    for _, it in ipairs(w.items) do
      local d = ItemDone(it, inLog) and true or false
      out[#out + 1] = { text = ItemText(it), done = d }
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
    QR.ShowToast(title, sub, "check", QR.Theme.gold)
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
  else
    local n = QR.last and QR.last.route and #QR.last.route.stops or 0
    sub = n > 0 and ("Route continues: " .. n .. " stop" .. (n == 1 and "" or "s")) or "Nice work"
  end
  QR.ShowToast("Level " .. level .. "!", sub, "star", QR.Theme.gold)
end
