-- Headway: showing up where you already look. A thin bar under the quest log says what the
-- route plans for the selected quest, and numbered stops on the world map explain themselves when
-- you hover them. Read-only: nothing here changes your quest log or map.

local _, ns = ...
local QR = ns.QR

------------------------------------------------------------------------------------------
-- What the route says about one quest
------------------------------------------------------------------------------------------

local function Where(s)
  local z = QR.MapName(s.uiMap) or "?"
  if s.zx and s.zy then return string.format("%s %.0f, %.0f", z, s.zx, s.zy) end
  return z
end

function QR.QuestStatus(qid)
  local last = QR.last
  if not (qid and last and last.route) then return nil end
  local r = last.route
  local work, turnin
  for i, s in ipairs(r.stops or {}) do
    for _, it in ipairs(s.items or {}) do
      if it.q.id == qid then
        if it.q.bucket == "turnin" then turnin = turnin or { i = i, s = s, q = it.q } else work = work or { i = i, s = s, q = it.q } end
      end
    end
  end
  if work or turnin then
    local parts = {}
    if work then parts[#parts + 1] = "do it at stop " .. work.i .. " (" .. Where(work.s) .. ")" end
    if turnin then
      parts[#parts + 1] = (work and "turn in" or "turn it in") .. " at stop " .. turnin.i ..
        (turnin.q.npc and (" to " .. turnin.q.npc) or "") .. (work and "" or (" (" .. Where(turnin.s) .. ")"))
    end
    local first = (work or turnin)
    local eta = first.s.eta and first.s.eta > 60 and (", in ~" .. QR.FormatTime(first.s.eta)) or ""
    return "On your route: " .. table.concat(parts, ", then ") .. eta
  end
  local function inList(list, word)
    for _, s in ipairs(list or {}) do
      for _, it in ipairs(s.items or {}) do if it.q.id == qid then return word .. " (" .. Where(s) .. ")" end end
    end
  end
  local note = inList(r.outOfWay, "Out of the way: a small reward for a long trip") or inList(r.elsewhere, "On another continent")
    or inList(r.cut, "Doesn't fit your time budget")
  if note then return note end
  local b = r.buckets or {}
  local function inBucket(list) for _, q in ipairs(list or {}) do if q.id == qid then return q end end end
  local q = inBucket(b.dungeon)
  if q then
    for _, d in ipairs(last.dungeons or {}) do
      for _, lq in ipairs(d.log or {}) do
        if lq.id == qid then return "Dungeon quest: " .. d.name .. " - " .. (d.advice or "") end
      end
    end
    return "Dungeon quest: do it with a group"
  end
  if inBucket(b.group) then return "Elite: bring friends (or pick the Group route style)" end
  q = inBucket(r.held)
  if q then return "Left out by the Chill style (" .. (q.styleHeld or "hard") .. ")" end
  if inBucket(b.nodata) then return "No location data yet: type /hw mark where you work on it" end
  -- (abandon advice only when your log needs the room, as in the window)
  local ab = last.abandon
  for _, e in ipairs(ab and (ab.nearlyFull or ab.overflow) and ab.entries or {}) do
    if e.q.id == qid then return (e.tier == "abandon" and "Worth abandoning: " or "Consider abandoning: ") .. table.concat(e.reasons, "; ") end
  end
  if QR.IsHiddenQuest and QR.IsHiddenQuest({ id = qid }) then return "Hidden from your route" end
  if QR.IsSkippedQuest and QR.IsSkippedQuest({ id = qid }) then return "Skipped until you log out" end
  return nil
end

------------------------------------------------------------------------------------------
-- The bar under the quest log
------------------------------------------------------------------------------------------

local bar
local function SelectedQuest()
  if C_QuestLog and C_QuestLog.GetSelectedQuest then
    local ok, id = pcall(C_QuestLog.GetSelectedQuest)
    if ok and id and id > 0 then return id end
  end
  if GetQuestLogSelection and GetQuestLogTitle then
    local idx = GetQuestLogSelection()
    if idx and idx > 0 then
      local _, _, _, isHeader, _, _, _, id = GetQuestLogTitle(idx)
      if not isHeader and id and id > 0 then return id end
    end
  end
end

QR.SelectedQuestId = SelectedQuest

-- The quest log that's open: the classic one, or the one built into the world map.
local function LogFrame()
  local f = rawget(_G, "QuestLogFrame")
  if f and f:IsShown() then return f end
  local qm = rawget(_G, "QuestMapFrame")
  local d = qm and qm.DetailsFrame
  if d and d:IsVisible() then return d end
  return nil
end

function QR.UpdateQuestLogBar()
  if QR.Opt and QR.Opt("questLogHints") == false then if bar then bar:Hide() end return end
  local host = LogFrame()
  local qid = host and SelectedQuest()
  if not qid then if bar then bar:Hide() end return end
  -- shown for every quest in your log (Sam, 5 Dec: it hid when the route had nothing to say, so it
  -- was never seen), with what the route plans for it and a "Do this first" button
  local f = QR.FirstState and QR.FirstState()
  local isFirst = f and f.id == qid
  local text = QR.QuestStatus(qid) or (isFirst and "doing this first" or "not on your route right now")
  if not bar then
    bar = CreateFrame("Frame", "QuestRouteQuestLogBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    bar:SetFrameStrata("HIGH")
    QR.SkinFlat(bar, QR.Theme.winBg, QR.Theme.winBorder, 0.95)
    bar.icon = bar:CreateTexture(nil, "ARTWORK")
    bar.icon:SetSize(16, 16); bar.icon:SetPoint("LEFT", 8, 0)
    bar.icon:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\logo")
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("LEFT", bar.icon, "RIGHT", 6, 0)
    bar.btn = CreateFrame("Button", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
    bar.btn:SetSize(96, 18); bar.btn:SetPoint("RIGHT", -6, 0)
    QR.SkinFlat(bar.btn, QR.Theme.bar, QR.Theme.cardBorder)
    bar.btn.text = bar.btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bar.btn.text:SetPoint("CENTER")
    bar.btn:SetScript("OnClick", function(self)
      if self.first then QR.SetFirst(nil) else QR.SetFirst(self.qid) end
      pcall(QR.UpdateQuestLogBar)
    end)
    bar.text:SetPoint("RIGHT", bar.btn, "LEFT", -6, 0)
    bar.text:SetJustifyH("LEFT")
    if bar.text.SetWordWrap then bar.text:SetWordWrap(true) end
  end
  bar.btn.qid, bar.btn.first = qid, isFirst
  bar.btn.text:SetText(isFirst and "Stop doing first" or "Do this first")
  bar:SetParent(host)
  bar:SetFrameStrata(host:GetFrameStrata() or "HIGH")
  bar:SetFrameLevel((host:GetFrameLevel() or 1) + 10)
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", host, "BOTTOMLEFT", 0, -2)
  bar:SetPoint("TOPRIGHT", host, "BOTTOMRIGHT", 0, -2)
  local c = QR.Theme.gold
  bar.text:SetText(string.format("|cff%02x%02x%02xHeadway:|r ", c[1] * 255, c[2] * 255, c[3] * 255) .. text)
  bar:SetHeight(math.max(24, (bar.text:GetStringHeight() or 12) + 10))
  bar:Show()
end

local hooked = false
local function Hook()
  if hooked or not hooksecurefunc then return end
  local any = false
  for _, fn in ipairs({ "QuestLog_UpdateQuestDetails", "QuestLog_SetSelection", "SelectQuestLogEntry",
    "QuestMapFrame_ShowQuestDetails", "QuestInfo_Display" }) do
    if rawget(_G, fn) then
      hooksecurefunc(fn, function() pcall(QR.UpdateQuestLogBar) end)
      any = true
    end
  end
  for _, name in ipairs({ "QuestLogFrame", "WorldMapFrame" }) do
    local f = rawget(_G, name)
    if f and f.HookScript then
      f:HookScript("OnHide", function() if bar then bar:Hide() end end)
      f:HookScript("OnShow", function() pcall(QR.UpdateQuestLogBar) end)
      any = true
    end
  end
  hooked = any
end

------------------------------------------------------------------------------------------
-- Hovering a numbered stop on the world map
------------------------------------------------------------------------------------------

function QR.MapMarkEnter(m)
  local s = m.stop
  if not s then return end
  GameTooltip:SetOwner(m, "ANCHOR_RIGHT")
  local c = QR.Theme.gold
  GameTooltip:AddLine((m.index and (m.index .. ". ") or "") .. Where(s), c[1], c[2], c[3])
  for _, it in ipairs(s.items or {}) do
    local q = it.q
    local word = (q.bucket == "turnin" and (q.projected and "Turn in (once done): " or "Turn in: ")) or (q.bucket == "pickup" and "Pick up: ") or ""
    GameTooltip:AddLine(word .. (q.title or "?"), 1, 1, 1)
  end
  if s.kind then GameTooltip:AddLine(s.label or s.kind, 1, 1, 1) end
  for _, l in ipairs(QR.StopDetails and QR.StopDetails(s) or {}) do
    if l.left then GameTooltip:AddDoubleLine(l.left, l.right, 0.7, 0.7, 0.7, 1, 1, 1) end
  end
  GameTooltip:Show()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function() pcall(Hook) end)
