-- Quest Route: party sync. Shares which quests you have (and how far along) with party members
-- who also run Quest Route, through the game's addon message channel. Shared quests get a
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
