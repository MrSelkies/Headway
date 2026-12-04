-- Headway: party sync. Shares which quests you have (and how far along) with party members
-- who also run Headway, through the game's addon message channel. Shared quests get a
-- higher priority so you and your group head the same way. Nothing is sent outside the group.

local _, ns = ...
local QR = ns.QR

local PREFIX = "QuestRoute1"
QR.party = {} -- [sender] = { quests = { [id] = "done/total" }, time = t }
local inbox = {} -- partial messages while they arrive
local lastSent = 0

local function Channel()
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
  return nil
end

local function Send(msg)
  local ch = Channel()
  if not ch then return end
  local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if fn then pcall(fn, PREFIX, msg, ch) end
end

local function ShortName(name) return (name or "?"):match("^[^-]+") or name end

function QR.PartyInit()
  local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
  if reg then pcall(reg, PREFIX) end
end

-- Sends your quest list in pieces small enough for addon messages ("P" = part, "E" = end).
function QR.PartyBroadcast(force)
  if not QR.Opt("partySync") or not Channel() then return end
  local now = GetTime and GetTime() or 0
  if not force and now - lastSent < 5 then return end
  lastSent = now
  local ok, quests = pcall(QR.ReadQuestLog)
  if not ok then return end
  local parts, cur = {}, ""
  for _, q in ipairs(quests) do
    if q.id then
      local done, total = 0, 0
      for _, o in ipairs(q.objectives) do
        total = total + 1
        if o.finished then done = done + 1 end
      end
      if q.complete then done = total end
      local entry = q.id .. ":" .. done .. "/" .. total
      if #cur + #entry + 1 > 230 then
        parts[#parts + 1] = cur
        cur = ""
      end
      cur = cur == "" and entry or (cur .. "," .. entry)
    end
  end
  parts[#parts + 1] = cur
  for i, p in ipairs(parts) do
    Send((i < #parts and "P" or "E") .. p)
  end
end

function QR.PartyRequest()
  if QR.Opt("partySync") and Channel() then Send("R") end
end

function QR.OnAddonMessage(prefix, msg, _, sender)
  if prefix ~= PREFIX or not msg or not QR.Opt("partySync") then return end
  local me = UnitName and UnitName("player")
  if ShortName(sender) == me then return end
  local kind, body = msg:sub(1, 1), msg:sub(2)
  if kind == "R" then
    QR.PartyBroadcast(true)
    return
  end
  inbox[sender] = (inbox[sender] or "") .. ((inbox[sender] and inbox[sender] ~= "" and body ~= "") and "," or "") .. body
  if kind == "E" then
    local quests = {}
    for id, prog in inbox[sender]:gmatch("(%d+):(%d+/%d+)") do quests[tonumber(id)] = prog end
    QR.party[ShortName(sender)] = { quests = quests, time = GetTime and GetTime() or 0 }
    inbox[sender] = nil
    if QR.RequestRefresh then QR.RequestRefresh() end
  end
end

-- Forget people who left the group.
function QR.PartyPrune()
  local present = {}
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  local unitPrefix = (IsInRaid and IsInRaid()) and "raid" or "party"
  for i = 1, n do
    local name = UnitName and UnitName(unitPrefix .. i)
    if name then present[ShortName(name)] = true end
  end
  for name in pairs(QR.party) do
    if not present[name] then QR.party[name] = nil end
  end
end

-- Who else has this quest?
function QR.SharedWith(qid)
  local names = {}
  for name, data in pairs(QR.party) do
    if data.quests[qid] then names[#names + 1] = name end
  end
  table.sort(names)
  return names
end

function QR.PartySummary(st)
  local members, shared = {}, {}
  for name, data in pairs(QR.party) do
    local count = 0
    for _, q in ipairs(st.quests) do
      if q.id and data.quests[q.id] then count = count + 1 end
    end
    members[#members + 1] = name .. " (" .. count .. " shared)"
  end
  table.sort(members)
  return members
end

------------------------------------------------------------------------------------------
-- Sharing quests with the group. One click shares one quest, exactly like selecting it in the
-- quest log and pressing Share: never several from one click (that would be the addon acting,
-- and the game only takes one share at a time anyway). Party sync says who already has what,
-- so only quests someone is missing are offered, the ones on your route first.
------------------------------------------------------------------------------------------

local sharedAt = {} -- [questID] = time you last shared it: the next click moves on to the next one
QR.shareAgain = 120 -- seconds before a quest you shared is offered again

-- Every quest in your log with its index (headers skipped), read fresh.
local function LogQuests()
  local out = {}
  local n = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries())
    or (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
  for i = 1, n do
    local title, isHeader, qid
    if C_QuestLog and C_QuestLog.GetInfo then
      local info = C_QuestLog.GetInfo(i)
      if info then title, isHeader, qid = info.title, info.isHeader, info.questID end
    elseif GetQuestLogTitle then
      local t, _, _, h, _, _, _, id = GetQuestLogTitle(i)
      title, isHeader, qid = t, h, id
    end
    if title and not isHeader and qid then out[#out + 1] = { index = i, id = qid, title = title } end
  end
  return out
end

-- Whether the game lets you share it (class quests, some story quests and failed ones can't be).
local function Pushable(q)
  if C_QuestLog and C_QuestLog.IsPushableQuest then return C_QuestLog.IsPushableQuest(q.id) and true or false end
  if SelectQuestLogEntry and GetQuestLogPushable then
    SelectQuestLogEntry(q.index)
    return GetQuestLogPushable() and true or false
  end
  return false
end

local function Selection() return GetQuestLogSelection and GetQuestLogSelection() or nil end
local function Restore(sel) if sel and SelectQuestLogEntry then SelectQuestLogEntry(sel) end end

-- The group (without you): who runs Headway and who doesn't.
local function Members()
  local withHW, without = {}, {}
  local n = GetNumGroupMembers and GetNumGroupMembers() or 0
  local raid = IsInRaid and IsInRaid()
  local me = UnitName and UnitName("player")
  for i = 1, n do
    local name = UnitName and UnitName((raid and "raid" or "party") .. i)
    name = name and ShortName(name)
    if name and name ~= me then
      if QR.party[name] then withHW[#withHW + 1] = name else without[#without + 1] = name end
    end
  end
  table.sort(withHW)
  table.sort(without)
  return withHW, without
end

-- Quests worth sharing: shareable, and someone in the group is missing them (or might be: we
-- can't see the quest log of anyone without Headway). Ordered by where they come on your route.
function QR.ShareCandidates(route)
  if not Channel() then return {}, {} end
  local withHW, without = Members()
  if #withHW == 0 and #without == 0 then return {}, without end
  local order = {}
  for i, s in ipairs(route and route.stops or {}) do
    for _, it in ipairs(s.items or {}) do
      if it.q and it.q.id and not order[it.q.id] then order[it.q.id] = i end
    end
  end
  local now = GetTime and GetTime() or 0
  local sel = Selection()
  local list = {}
  for _, q in ipairs(LogQuests()) do
    local missing = {}
    for _, name in ipairs(withHW) do
      if not QR.party[name].quests[q.id] then missing[#missing + 1] = name end
    end
    if (#missing > 0 or #without > 0) and Pushable(q) then
      q.missing, q.order = missing, order[q.id] or math.huge
      q.recent = sharedAt[q.id] and now - sharedAt[q.id] < QR.shareAgain
      list[#list + 1] = q
    end
  end
  Restore(sel)
  table.sort(list, function(a, b)
    if a.recent ~= b.recent then return not a.recent end
    if a.order ~= b.order then return a.order < b.order end
    return a.title < b.title
  end)
  return list, without
end

-- Share the next quest. Only ever called from a click on the Share row.
function QR.ShareNextQuest()
  if not QuestLogPushQuest then return end
  local list = QR.ShareCandidates(QR.last and QR.last.route)
  local q = list[1]
  if not q then return end
  local sel = Selection()
  if C_QuestLog and C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(q.id)
  elseif SelectQuestLogEntry then SelectQuestLogEntry(q.index) end
  QuestLogPushQuest()
  Restore(sel)
  sharedAt[q.id] = GetTime and GetTime() or 0
  if QR.Refresh then QR.Refresh() end
end

-- The row for the plan: nil when there's nothing to share.
function QR.ShareRow(route)
  if not (QR.Opt("partySync") and QuestLogPushQuest) then return nil end
  local list, without = QR.ShareCandidates(route)
  if #list == 0 then return nil end
  local fresh = 0
  for _, q in ipairs(list) do if not q.recent then fresh = fresh + 1 end end
  local nextQ = list[1]
  local text = "Share quests: " .. #list .. (#without > 0 and " you can offer" or " your party doesn't have") ..
    "  - click to share " .. nextQ.title .. (fresh == 0 and " again" or "")
  local tip = { "Click: share " .. nextQ.title .. " (one quest per click)" }
  for k, q in ipairs(list) do
    if k > 8 then tip[#tip + 1] = "...and " .. (#list - 8) .. " more" break end
    local who = {}
    if #q.missing > 0 then who[#who + 1] = table.concat(q.missing, ", ") .. " doesn't have it" end
    if #without > 0 then who[#who + 1] = "maybe new to " .. table.concat(without, ", ") end
    tip[#tip + 1] = q.title .. ": " .. table.concat(who, "; ") .. (q.recent and " (shared just now)" or "")
  end
  if #without > 0 then tip[#tip + 1] = "Headway can't see the quest logs of party members who don't run it." end
  return { kind = "meta", icon = "party", text = text, tip = tip, onClick = QR.ShareNextQuest }
end
