-- Quest Route: talent suggestions while leveling.
--
-- Reads your talent tree (never changes it) and compares it with a recommended
-- leveling build from TalentBuilds.lua: which talent to take next, and a reminder
-- when you have points to spend. Spending points is always yours to do.

local _, ns = ...
local QR = ns.QR

local function Readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function Norm(s) return (tostring(s or ""):lower():gsub("[^%a]", "")) end
local function ClassFile() return UnitClass and select(2, UnitClass("player")) end

------------------------------------------------------------------------------------------
-- Reading the talent tree
------------------------------------------------------------------------------------------

local function SpellName(id)
  if not id then return end
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok and Readable(n) and n then return n end
  end
  if GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, id)
    if ok and Readable(n) and n then return n end
  end
end

local function EntryName(configID, entryID)
  if not (entryID and C_Traits and C_Traits.GetEntryInfo and C_Traits.GetDefinitionInfo) then return end
  local ok, e = pcall(C_Traits.GetEntryInfo, configID, entryID)
  if not ok or type(e) ~= "table" or not Readable(e.definitionID) then return end
  local ok2, d = pcall(C_Traits.GetDefinitionInfo, e.definitionID)
  if not ok2 or type(d) ~= "table" then return end
  if Readable(d.overrideName) and d.overrideName and d.overrideName ~= "" then return d.overrideName end
  return SpellName(Readable(d.spellID) and d.spellID or nil)
end

-- Forever keeps talents in the modern Traits system: one tree per class, the three
-- classic trees side by side as bands of node columns. (The column approach is the
-- one GearScout uses, learned from ForeverAuras.)
local function ReadTraits()
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits
      and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then return end
  local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
  if not ok or not Readable(configID) or type(configID) ~= "number" then return end
  local ok2, info = pcall(C_Traits.GetConfigInfo, configID)
  local treeID = ok2 and type(info) == "table" and type(info.treeIDs) == "table" and info.treeIDs[1]
  if not Readable(treeID) or type(treeID) ~= "number" then return end
  local ok3, nodes = pcall(C_Traits.GetTreeNodes, treeID)
  if not ok3 or type(nodes) ~= "table" or #nodes == 0 then return end

  local t = { byName = {}, spent = 0, nodes = 0 }
  local byX, xs, nodeX = {}, {}, {}
  for _, nodeID in ipairs(nodes) do
    local okN, node = pcall(C_Traits.GetNodeInfo, configID, nodeID)
    if okN and type(node) == "table" then
      local ranks = Readable(node.ranksPurchased) and tonumber(node.ranksPurchased) or 0
      local maxR = Readable(node.maxRanks) and tonumber(node.maxRanks) or nil
      local canBuy = Readable(node.canPurchaseRank) and node.canPurchaseRank
      t.spent = t.spent + ranks
      -- a node can offer a choice of talents; only the chosen one has the ranks
      local active = type(node.activeEntry) == "table" and Readable(node.activeEntry.entryID) and node.activeEntry.entryID
      local entries = type(node.entryIDs) == "table" and node.entryIDs or { active }
      for _, entryID in ipairs(entries) do
        local name = Readable(entryID) and EntryName(configID, entryID)
        if name then
          t.nodes = t.nodes + 1
          local key = Norm(name)
          local rank = (ranks > 0 and (not active or active == entryID or #entries == 1)) and ranks or 0
          local prev = t.byName[key]
          if not prev or rank > prev.rank then
            t.byName[key] = { name = name, rank = rank, max = maxR, canBuy = canBuy }
          end
        end
      end
      if Readable(node.posX) and type(node.posX) == "number" then
        if not byX[node.posX] then byX[node.posX] = 0; xs[#xs + 1] = node.posX end
        byX[node.posX] = byX[node.posX] + ranks
      end
    end
  end

  -- points in each of the three classic trees
  if #xs >= 3 then
    table.sort(xs)
    local step
    for i = 2, #xs do
      local gap = xs[i] - xs[i - 1]
      if gap > 0 and (not step or gap < step) then step = gap end
    end
    if step then
      local pts = { byX[xs[1]] }
      for i = 2, #xs do
        if xs[i] - xs[i - 1] > step * 2 then pts[#pts + 1] = 0 end
        pts[#pts] = pts[#pts] + byX[xs[i]]
      end
      if #pts == 3 then t.trees = pts end
    end
  end

  -- unspent points
  if C_Traits.GetTreeCurrencyInfo then
    local okC, cur = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
    local c = okC and type(cur) == "table" and cur[1]
    if type(c) == "table" and Readable(c.quantity) and type(c.quantity) == "number" then t.unspent = c.quantity end
  end
  return t
end

-- The classic talent API, in case the client fills it in.
local function ReadClassic()
  if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return end
  local okT, tabs = pcall(GetNumTalentTabs)
  if not okT or type(tabs) ~= "number" or tabs < 1 then return end
  local t = { byName = {}, spent = 0, nodes = 0, trees = {} }
  for tab = 1, tabs do
    t.trees[tab] = 0
    local okN, n = pcall(GetNumTalents, tab)
    for i = 1, (okN and type(n) == "number" and n or 0) do
      local ok, name, _, _, _, rank, maxRank = pcall(GetTalentInfo, tab, i)
      if ok and Readable(name) and type(name) == "string" then
        rank = tonumber(rank) or 0
        t.nodes = t.nodes + 1
        t.spent = t.spent + rank
        t.trees[tab] = t.trees[tab] + rank
        t.byName[Norm(name)] = { name = name, rank = rank, max = tonumber(maxRank) }
      end
    end
  end
  if t.nodes == 0 then return end
  if #t.trees ~= 3 then t.trees = nil end
  return t
end

local cache
function QR.ReadTalents()
  if cache then return cache end
  local ok, t = pcall(ReadTraits)
  t = ok and t or nil
  if not t or t.nodes == 0 then
    local ok2, c = pcall(ReadClassic)
    t = ok2 and c or t
  end
  t = t or { byName = {}, spent = 0, nodes = 0 }
  if not t.unspent and UnitCharacterPoints then
    local ok3, p = pcall(UnitCharacterPoints, "player")
    if ok3 and Readable(p) and type(p) == "number" then t.unspent = p end
  end
  if t.nodes == 0 and t.unspent then
    -- no tree to read: points spent is your level's points minus what's left
    local level = UnitLevel and UnitLevel("player") or 1
    t.spent = math.max(0, level - 9 - t.unspent)
  end
  if not t.unspent and t.nodes > 0 then
    local level = UnitLevel and UnitLevel("player") or 1
    t.unspent = math.max(0, level - 9 - t.spent)
  end
  cache = t
  return t
end

function QR.ClearTalentCache() cache = nil end

-- Points in each classic tree, left to right, or nil if the game won't say.
function QR.TalentTreePoints()
  local t = QR.ReadTalents()
  return t and t.trees
end

------------------------------------------------------------------------------------------
-- Which build to follow
------------------------------------------------------------------------------------------

function QR.ClassBuilds()
  return QR.talentBuilds and QR.talentBuilds[ClassFile() or ""]
end

local function FindBuild(builds, key)
  for _, b in ipairs(builds) do if b.key == key then return b end end
end

-- How much of a build's final talents you already have.
local function Fit(b, t)
  local final = {}
  for _, s in ipairs(b.steps) do if s[1] ~= "?" then final[Norm(s[1])] = s[2] end end
  local n = 0
  for key, r in pairs(final) do
    local have = t.byName[key]
    if have then n = n + math.min(have.rank, r) end
  end
  return n
end

-- The build to follow, and why: "chosen" by you, "matched" to your talents, or the class "default".
function QR.ActiveBuild()
  local builds = QR.ClassBuilds()
  if not builds then return end
  local choice = QuestRouteCharDB and QuestRouteCharDB.talentBuild
  if choice == "off" then return nil, "off" end
  if choice then
    local b = FindBuild(builds, choice)
    if b then return b, "chosen" end
  end
  local t = QR.ReadTalents()
  local best, bestFit = nil, 0
  -- the tree you've put the most points in decides, when a build is centred on it
  if t.trees then
    local top, most = nil, 0
    for i = 1, 3 do if (t.trees[i] or 0) > most then top, most = i, t.trees[i] end end
    if top then
      for _, b in ipairs(builds) do
        local f = b.tree == top and Fit(b, t) or 0
        if f > bestFit then best, bestFit = b, f end
      end
      if best then return best, "matched" end
    end
  end
  if t.spent > 0 then
    for _, b in ipairs(builds) do
      local f = Fit(b, t)
      if f > bestFit then best, bestFit = b, f end
    end
  end
  if best then return best, "matched" end
  return FindBuild(builds, builds.default) or builds[1], "default"
end

function QR.SetTalentBuild(key)
  QuestRouteCharDB = QuestRouteCharDB or {}
  QuestRouteCharDB.talentBuild = key -- nil = automatic
  QR.ClearTalentCache()
  if QR.UpdateTalentPanel then QR.UpdateTalentPanel() end
end

------------------------------------------------------------------------------------------
-- What to take next
------------------------------------------------------------------------------------------

-- {
--   build, why, unspent, spent,
--   next = { { name, from, to, max, note, alt, level, choice }, ... }  -- one entry per point, in order
--   missing = { names in the build the game's tree doesn't have },
--   checked = true when the names were checked against your tree,
-- }
function QR.TalentAdvice(maxPoints)
  if QR.Opt and QR.Opt("talentAdvice") == false then return end
  local level = UnitLevel and UnitLevel("player") or 1
  local b, why = QR.ActiveBuild()
  if not b then return end
  local t = QR.ReadTalents()
  local checked = t.nodes > 0
  local adv = { build = b, why = why, unspent = t.unspent or 0, spent = t.spent, next = {}, missing = {}, checked = checked,
    level = level }
  maxPoints = maxPoints or 51

  local planned, seenMissing, total = {}, {}, 0
  for _, s in ipairs(b.steps) do
    local name, target = s[1], s[2]
    local prevTarget = name ~= "?" and planned[Norm(name)] or 0
    local stepPoints = name == "?" and target or (target - prevTarget)
    total = total + stepPoints
    if name == "?" then
      -- a free choice: done once you've spent that many points
      if t.spent < total and #adv.next < maxPoints then
        adv.next[#adv.next + 1] = { name = "?", choice = true, note = s[4], alt = s[5], level = s[3] }
      end
    else
      local key = Norm(name)
      planned[key] = target
      local have = t.byName[key]
      if checked and not have then
        if not seenMissing[key] then seenMissing[key] = true; adv.missing[#adv.missing + 1] = name end
      else
        local maxR = have and have.max
        local goal = maxR and math.min(target, maxR) or target
        local cur = have and have.rank or nil
        if not checked then
          -- can't read your tree: go by how many points you've spent
          cur = math.max(prevTarget, math.min(goal, prevTarget + math.max(0, t.spent - (total - stepPoints))))
        end
        -- ranks an earlier step of the same talent already covers aren't listed twice
        local start = math.max(cur or 0, prevTarget)
        for r = start + 1, goal do
          if #adv.next >= maxPoints then break end
          adv.next[#adv.next + 1] = { name = have and have.name or name, from = r - 1, to = r, max = maxR,
            note = r == start + 1 and s[4] or nil, alt = s[5], level = s[3], canBuy = have and have.canBuy }
        end
      end
    end
  end
  -- if the game says the next talent isn't open yet (a row locked), lead with one that is
  local first = adv.next[1]
  if first and first.canBuy == false then
    local open
    for i = 2, #adv.next do
      if adv.next[i].canBuy == true then open = adv.next[i].name; break end
    end
    if open then
      -- move every planned point of that talent up front together, keeping the rest in order
      local front, rest = {}, {}
      for _, p in ipairs(adv.next) do
        if p.name == open and not p.choice then front[#front + 1] = p else rest[#rest + 1] = p end
      end
      for _, p in ipairs(rest) do front[#front + 1] = p end
      adv.next = front
    end
  end
  return adv
end

-- "Improved Corruption (3/5)"
function QR.TalentPointText(p)
  if not p then return "" end
  if p.choice then return "a point of your choice" end
  return p.name .. (p.max and (" (" .. p.to .. "/" .. p.max .. ")") or (" (rank " .. p.to .. ")"))
end

-- "Improved Corruption (3/5), then Suppression (1/5)"; counts runs of the same talent once.
function QR.TalentNextText(adv, count)
  if not adv or #adv.next == 0 then return nil end
  count = count or 2
  local parts, lastName, run = {}, nil, nil
  for _, p in ipairs(adv.next) do
    if p.name == lastName and not p.choice then
      run.to = p.to
    else
      if #parts >= count then break end
      run = { name = p.name, from = p.from, to = p.to, max = p.max, choice = p.choice }
      parts[#parts + 1] = run
      lastName = p.name
    end
  end
  for i, r in ipairs(parts) do
    if r.choice then parts[i] = "a point of your choice"
    else
      local rank = r.max and (r.to .. "/" .. r.max) or ("rank " .. r.to)
      if r.to - r.from > 1 then parts[i] = r.name .. " (" .. (r.to - r.from) .. " points, " .. rank .. ")"
      else parts[i] = r.name .. " (" .. rank .. ")" end
    end
  end
  return table.concat(parts, ", then ")
end

-- Big talents coming up: one-point talents in your build (abilities and capstones such as
-- Mortal Strike or Shadowform) you'd reach after `fromLevel`, up to `toLevel`.
function QR.TalentMilestones(fromLevel, toLevel)
  local okB, b = pcall(QR.ActiveBuild)
  if not okB or not b or (QR.Opt and QR.Opt("talentAdvice") == false) then return {} end
  local final, at = {}, {}
  for _, s in ipairs(b.steps) do
    if s[1] ~= "?" then final[s[1]] = s[2]; at[s[1]] = at[s[1]] or s[3] end
  end
  local t = QR.ReadTalents()
  local out = {}
  for _, s in ipairs(b.steps) do
    local name, lvl = s[1], s[3]
    if name ~= "?" and final[name] == 1 and at[name] == lvl and lvl > fromLevel and lvl <= toLevel then
      local have = t.byName[Norm(name)]
      if not (have and have.rank >= 1) and not (t.nodes > 0 and not have) then
        out[#out + 1] = { name = have and have.name or name, level = lvl }
      end
    end
  end
  return out
end

-- For the check-in, toasts and tooltip: "2 points to spend: X, then Y", or nil.
function QR.TalentReminder()
  local ok, adv = pcall(QR.TalentAdvice, 8)
  if not ok or not adv or adv.unspent <= 0 then return nil end
  local pts = adv.unspent
  local nextText = QR.TalentNextText(adv, 2)
  return pts .. " talent point" .. (pts == 1 and "" or "s") .. " to spend" .. (nextText and (": " .. nextText) or ""), adv
end

------------------------------------------------------------------------------------------
-- A small panel beside the game's talent window
------------------------------------------------------------------------------------------

local panel, host
local TALENT_FRAMES = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame" }

local function WHY(why, b)
  if why == "chosen" then return "your choice" end
  if why == "matched" then return "matches your talents" end
  return "recommended start"
end

local function BuildPanel()
  panel = CreateFrame("Frame", "QuestRouteTalentPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(250, 120)
  panel:SetFrameStrata("HIGH")
  if panel.SetClampedToScreen then panel:SetClampedToScreen(true) end
  panel.logo = panel:CreateTexture(nil, "ARTWORK")
  panel.logo:SetSize(16, 16); panel.logo:SetPoint("TOPLEFT", 10, -9)
  panel.logo:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\logo")
  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  panel.title:SetPoint("LEFT", panel.logo, "RIGHT", 6, 0)
  panel.title:SetText("Leveling talents")

  panel.buildBtn = CreateFrame("Button", nil, panel)
  panel.buildBtn:SetSize(110, 18); panel.buildBtn:SetPoint("TOPRIGHT", -8, -8)
  panel.buildBtn.text = panel.buildBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.buildBtn.chev = panel.buildBtn:CreateTexture(nil, "ARTWORK")
  panel.buildBtn.chev:SetSize(10, 10); panel.buildBtn.chev:SetPoint("RIGHT", 0, 0)
  panel.buildBtn.chev:SetTexture("Interface\\AddOns\\QuestRoute\\Media\\Icons\\chevron_down")
  panel.buildBtn.text:SetPoint("RIGHT", panel.buildBtn.chev, "LEFT", -3, 0); panel.buildBtn.text:SetJustifyH("RIGHT")
  panel.buildBtn:SetScript("OnClick", function(self)
    local builds = QR.ClassBuilds() or {}
    local items = { { label = "Automatic", desc = "Follow the build that matches your talents", value = "auto" } }
    for _, b in ipairs(builds) do items[#items + 1] = { label = b.name, desc = b.summary, value = b.key } end
    items[#items + 1] = { label = "Off", desc = "No talent suggestions for this character", value = "off" }
    local cur = QuestRouteCharDB and QuestRouteCharDB.talentBuild or "auto"
    QR.Dropdown(self, items, cur, function(v) QR.SetTalentBuild(v ~= "auto" and v or nil) end, 230)
  end)
  panel.buildBtn:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
  panel.buildBtn:SetScript("OnLeave", function(self) local g = QR.Theme.gold; self.text:SetTextColor(g[1], g[2], g[3]) end)

  panel.body = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.body:SetPoint("TOPLEFT", 12, -34); panel.body:SetWidth(226)
  panel.body:SetJustifyH("LEFT"); panel.body:SetJustifyV("TOP")
  if panel.body.SetSpacing then panel.body:SetSpacing(3) end
  panel.foot = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  panel.foot:SetPoint("TOPLEFT", panel.body, "BOTTOMLEFT", 0, -8); panel.foot:SetWidth(226)
  panel.foot:SetJustifyH("LEFT")
  panel:Hide()
end

function QR.TalentPanelLines(adv)
  local lines = {}
  local GREYC, WHITEC, GOLDC = "|cff9e9e9e", "|cffffffff", "|cffffd100"
  if adv.unspent > 0 then
    lines[#lines + 1] = GOLDC .. adv.unspent .. " point" .. (adv.unspent == 1 and "" or "s") .. " to spend|r"
  end
  local shown, lastName = 0, nil
  for _, p in ipairs(adv.next) do
    if shown >= 5 then break end
    if p.choice or p.name ~= lastName then
      shown = shown + 1
      local label = shown == 1 and "Next" or "Then"
      local lvl = p.level and p.level > adv.level and (GREYC .. "  by " .. p.level .. "|r") or ""
      if p.choice then
        lines[#lines + 1] = GREYC .. label .. ":|r " .. WHITEC .. "your choice|r" .. lvl
        if p.alt then lines[#lines + 1] = GREYC .. "    " .. p.alt .. "|r" end
      else
        lines[#lines + 1] = GREYC .. label .. ":|r " .. WHITEC .. QR.TalentPointText(p) .. "|r" .. lvl
        if shown == 1 and p.note then lines[#lines + 1] = GREYC .. "    " .. p.note .. "|r" end
        if shown == 1 and p.alt then lines[#lines + 1] = GREYC .. "    Or: " .. p.alt .. "|r" end
      end
      lastName = p.name
    end
  end
  if #adv.next == 0 then lines[#lines + 1] = WHITEC .. "Build complete.|r" end
  return lines
end

function QR.UpdateTalentPanel()
  if not panel or not host then return end
  if not (host.IsShown and host:IsShown()) or QR.Opt("talentAdvice") == false then panel:Hide() return end
  QR.ClearTalentCache()
  local ok, adv = pcall(QR.TalentAdvice, 40)
  local builds = QR.ClassBuilds()
  if not builds then panel:Hide() return end
  QR.SkinFlat(panel, QR.Theme.winBg, QR.Theme.winBorder, 0.95)
  local g = QR.Theme.gold
  panel.buildBtn.text:SetTextColor(g[1], g[2], g[3])
  panel.buildBtn.chev:SetVertexColor(g[1], g[2], g[3])
  if not ok or not adv then
    panel.buildBtn.text:SetText("Off")
    panel.body:SetText("|cff9e9e9eTalent suggestions are off for this character.|r")
    panel.foot:SetText("")
  else
    panel.buildBtn.text:SetText(adv.build.name)
    panel.body:SetText(table.concat(QR.TalentPanelLines(adv), "\n"))
    local foot = "From " .. table.concat(adv.build.sources, ", ") .. " (" .. WHY(adv.why, adv.build) .. ")."
    if adv.build.others then foot = foot .. "\nOther guides also take: " .. adv.build.others .. "." end
    if #adv.missing > 0 then foot = foot .. "\nNot in your tree, skipped: " .. table.concat(adv.missing, ", ") .. "." end
    panel.foot:SetText(foot)
  end
  local h = 34 + (panel.body:GetStringHeight() or 40) + 8 + (panel.foot:GetStringHeight() or 12) + 12
  panel:SetHeight(h)
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, -4)
  panel:Show()
end

local function TryHook()
  for _, name in ipairs(TALENT_FRAMES) do
    local f = _G[name]
    if f and f.HookScript and not f.qrHooked then
      f.qrHooked = true
      if not panel then BuildPanel() end
      f:HookScript("OnShow", function(self) host = self; QR.UpdateTalentPanel() end)
      f:HookScript("OnHide", function(self) if host == self then panel:Hide() end end)
      if f:IsShown() then host = f; QR.UpdateTalentPanel() end
    end
  end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "ADDON_LOADED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED",
  "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
  QR.ClearTalentCache()
  if event == "PLAYER_LOGIN" or event == "ADDON_LOADED" then
    pcall(TryHook)
  elseif panel and panel:IsShown() then
    pcall(QR.UpdateTalentPanel)
  end
end)

------------------------------------------------------------------------------------------
-- /qr talents
------------------------------------------------------------------------------------------

function QR.TalentsCommand(arg)
  local Say = function(s) print("|cffffd100Quest Route|r: " .. s) end
  local builds = QR.ClassBuilds()
  if not builds then Say("No leveling builds for your class yet.") return end
  if arg and arg ~= "" then
    if arg == "auto" then QR.SetTalentBuild(nil); Say("Talent build: automatic.")
    elseif arg == "off" then QR.SetTalentBuild("off"); Say("Talent suggestions off for this character.")
    elseif FindBuild(builds, arg) then QR.SetTalentBuild(arg); Say("Talent build: " .. FindBuild(builds, arg).name .. ".")
    else
      local keys = {}
      for _, b in ipairs(builds) do keys[#keys + 1] = b.key end
      Say("Usage: /qr talents [" .. table.concat(keys, " | ") .. " | auto | off]")
    end
    return
  end
  QR.ClearTalentCache()
  local adv = QR.TalentAdvice(60)
  if not adv then Say("Talent suggestions are off. /qr talents auto turns them back on.") return end
  Say(adv.build.name .. " leveling build (" .. WHY(adv.why, adv.build) .. ")")
  for _, l in ipairs(QR.TalentPanelLines(adv)) do print("  " .. l) end
  print("  |cff9e9e9eFrom " .. table.concat(adv.build.sources, ", ") .. "; data as of " .. QR.talentBuildsAsOf .. ".|r")
  if adv.build.others then print("  |cff9e9e9eOther guides also take: " .. adv.build.others .. ".|r") end
  if not adv.checked then print("  |cff9e9e9eCouldn't read your talent tree, so this goes by points spent.|r") end
  if #adv.missing > 0 then print("  |cffff9b30Not in your talent tree, skipped:|r " .. table.concat(adv.missing, ", ")) end
end
