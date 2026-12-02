-- Headway + GearScout. When GearScout is installed, its per-spec item scores replace Quest
-- Route's simpler gear checks:
--   * quest rewards: which quests give a real upgrade, and how big (worth more on the route)
--   * dungeons: which ones hold upgrades for you, and which bosses drop them
--   * your bags: upgrades you're carrying but haven't equipped
-- Only GearScout's read-only API (GearScoutAPI) is used. Without GearScout, nothing changes.

local _, ns = ...
local QR = ns.QR

QR.gsRules = {
  rewardBase = 0.5,     -- route value for any quest whose reward is an upgrade (same as before)
  rewardPerPct = 0.02,  -- plus this much per % better, up to...
  rewardMax = 1.5,      -- ...this much in total
  emptySlotPct = 30,    -- an empty slot counts as this big an upgrade
  bagMinPct = 3,        -- bag items smaller than this aren't worth a mention
  dungeonPerSlot = 0.3, -- dungeon priority score per slot it upgrades...
  dungeonMax = 1.5,     -- ...up to this much
}

local SLOT_NAME = {
  [1] = "head", [2] = "neck", [3] = "shoulders", [5] = "chest", [6] = "waist", [7] = "legs", [8] = "feet",
  [9] = "wrists", [10] = "hands", [11] = "ring", [12] = "ring", [13] = "trinket", [14] = "trinket",
  [15] = "back", [16] = "main hand", [17] = "off hand", [18] = "ranged",
}
function QR.GSSlotName(slot) return SLOT_NAME[slot] or "gear" end

-- GearScout's pct is gain / (your current item's score). When the current item scores almost
-- nothing for your spec (a ring with no useful stats), that explodes into numbers like +29900%.
-- Above this, describe it in words instead.
QR.gsRules.wordsAbovePct = 200

-- "+25% for your main hand", "fills your empty neck slot", "far better than your current ring"
function QR.GSDescribe(pct, slot)
  if not pct then return "fills your empty " .. slot .. " slot" end
  if pct > QR.gsRules.wordsAbovePct then return "far better than your current " .. slot end
  return string.format("+%d%% for your %s", math.floor(pct + 0.5), slot)
end

-- The API, when GearScout is installed, enabled in Options, and has finished its first scan.
function QR.GS()
  local api = rawget(_G, "GearScoutAPI")
  if not api or (api.version or 0) < 1 then return nil end
  if QR.Opt and QR.Opt("useGearScout") == false then return nil end
  local ok, ready = pcall(api.IsReady)
  if not (ok and ready) then return nil end
  return api
end

function QR.GSInstalled() return rawget(_G, "GearScoutAPI") ~= nil end

-- Opens GearScout's window through its own slash command (/gs ui), as if you'd typed it.
-- When it can't, it says why: no /gs command is registered (GearScout is off or failed to load),
-- or GearScout's own window raised an error (shown, so it can be reported to GearScout's author).
function QR.OpenGearScout()
  local found, lastErr
  for key, fn in pairs(SlashCmdList or {}) do
    for i = 1, 9 do
      local cmd = rawget(_G, "SLASH_" .. key .. i)
      if not cmd then break end
      if cmd:lower() == "/gs" then
        found = true
        local ok, err = pcall(fn, "ui")
        if ok then return true end
        lastErr = tostring(err)
      end
    end
  end
  if found then
    print("|cff9ad86bHeadway:|r GearScout's window gave an error: " .. (lastErr or "unknown") ..
      " (typing /gs ui does the same thing.)")
  else
    print("|cff9ad86bHeadway:|r GearScout's /gs command isn't there. Is GearScout enabled and loaded? Try /reload.")
  end
  return false
end

-- GearScout's latest results, sorted for lookups. Rebuilt after each GearScout scan.
local cache
function QR.GSClear() cache = nil end

local function Build(api)
  local ups = api.GetUpgrades() or {}
  local dungeons = api.GetDungeonUpgrades() or {}
  local d = { byQuest = {}, bags = {}, dungeonByName = {}, dungeonByArea = {}, bossesByDungeon = {} }
  for _, u in ipairs(ups) do
    local src = u.source or {}
    if src.kind == "quest" and src.questID then
      local old = d.byQuest[src.questID]
      if not old or (u.pct or 100) > (old.pct or 100) then d.byQuest[src.questID] = u end
    elseif src.kind == "bag" and not u.later and (u.pct == nil or u.pct >= QR.gsRules.bagMinPct) then
      d.bags[#d.bags + 1] = u
    end
    if (src.kind == "dungeon" or src.kind == "drop") and src.dungeonName and src.npcID then
      local list = d.bossesByDungeon[src.dungeonName] or {}
      d.bossesByDungeon[src.dungeonName] = list
      local seen = false
      for _, id in ipairs(list) do if id == src.npcID then seen = true end end
      if not seen then list[#list + 1] = src.npcID end
    end
  end
  for _, g in ipairs(dungeons) do
    if g.dungeonName then d.dungeonByName[g.dungeonName] = g end
    if g.areaID then d.dungeonByArea[g.areaID] = g end
  end
  return d
end

-- Checked on every call, so turning the option off (or GearScout going away) takes effect at once.
-- Anything going wrong inside GearScout just means Headway uses its own checks.
local function Data()
  local api = QR.GS()
  if not api then return nil end
  if cache then return cache end
  local ok, d = pcall(Build, api)
  if not ok or type(d) ~= "table" then return nil end
  cache = d
  return d
end

local function ItemName(u)
  local name = u.link and u.link:match("%[(.-)%]")
  if not name and u.itemID then name = QR.dbGet and QR.dbGet("Item", u.itemID, "name") end
  return name or "item"
end

-- For QR.RewardUpgrade: nil when GearScout isn't in use (Headway's own check runs),
-- false when GearScout says the quest's rewards aren't upgrades, or the reward.
function QR.GSReward(qid)
  local d = Data()
  if not d then return nil end
  local u = qid and d.byQuest[qid]
  if not u then return false end
  return {
    gs = true, item = u.itemID, link = u.link, name = ItemName(u), slot = QR.GSSlotName(u.slot),
    pct = u.pct, later = u.later, state = u.pct == nil and "empty" or "upgrade",
  }
end

-- Extra route value for a quest reward.
function QR.RewardValue(rw)
  if not rw then return 0 end
  if not rw.gs then return QR.gsRules.rewardBase end
  if rw.later then return QR.gsRules.rewardBase * 0.5 end -- usable a level or two from now
  local pct = math.min(rw.pct or QR.gsRules.emptySlotPct, 100)
  return math.min(QR.gsRules.rewardMax, QR.gsRules.rewardBase + pct * QR.gsRules.rewardPerPct)
end

-- The weapon or armor skill an item needs that you haven't learned yet ("Two-Handed Axes"), or nil.
-- Each proficiency is a spell you know once trained, so this asks the game directly (the skill
-- list can't be trusted: it hides skills under collapsed headers and is empty at login).
local PROFICIENCY = {
  [2] = { [0] = { 196, "One-Handed Axes" }, [1] = { 197, "Two-Handed Axes" }, [2] = { 264, "Bows" }, [3] = { 266, "Guns" },
    [4] = { 198, "One-Handed Maces" }, [5] = { 199, "Two-Handed Maces" }, [6] = { 200, "Polearms" },
    [7] = { 201, "One-Handed Swords" }, [8] = { 202, "Two-Handed Swords" }, [10] = { 227, "Staves" },
    [13] = { 15590, "Fist Weapons" }, [15] = { 1180, "Daggers" }, [16] = { 2567, "Thrown" },
    [18] = { 5011, "Crossbows" }, [19] = { 5009, "Wands" } },
  [4] = { [1] = { 9078, "Cloth" }, [2] = { 9077, "Leather" }, [3] = { 8737, "Mail" }, [4] = { 750, "Plate Mail" },
    [6] = { 9116, "Shield" } },
}
function QR.MissingSkill(item)
  if not item then return nil end
  local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local knows = IsPlayerSpell or IsSpellKnown
  if not (info and knows) then return nil end
  local ok, _, _, _, _, _, classID, subID = pcall(info, item)
  local p = ok and PROFICIENCY[classID] and PROFICIENCY[classID][subID]
  if not p then return nil end
  local okK, known = pcall(knows, p[1])
  if not okK or known then return nil end
  -- every character knows some weapon: if the game says none, it isn't answering; don't guess
  local anyWeapon = false
  for _, w in pairs(PROFICIENCY[2]) do
    local okW, k = pcall(knows, w[1])
    if okW and k then anyWeapon = true break end
  end
  if not anyWeapon then return nil end
  return p[2]
end

-- Upgrades sitting in your bags. Ones you can't wear yet (a weapon skill to train, a level to
-- reach) come back with `needs` set, so they're shown as a note, not "equip now".
function QR.GSBagUpgrades()
  local d = Data()
  if not d then return {} end
  local out = {}
  local level = UnitLevel and UnitLevel("player") or 0
  for _, u in ipairs(d.bags) do
    local item = u.link or u.itemID
    local needs = QR.MissingSkill(item)
    if not needs and GetItemInfo and item then
      local okI, _, _, _, _, minLevel = pcall(GetItemInfo, item)
      if okI and minLevel and minLevel > level then needs = "level " .. minLevel end
    end
    out[#out + 1] = { name = ItemName(u), link = u.link, item = u.itemID, slot = QR.GSSlotName(u.slot), pct = u.pct, needs = needs }
  end
  return out
end

-- For one dungeon: { slots, bestPct, bosses = { names } } or nil.
function QR.GSDungeon(name, area)
  local d = Data()
  if not d then return nil end
  local g = (area and d.dungeonByArea[area]) or (name and d.dungeonByName[name])
  if not g or (g.slots or 0) == 0 then return nil end
  local bosses = {}
  for _, id in ipairs(d.bossesByDungeon[g.dungeonName or name] or {}) do
    local n = QR.dbGet and QR.dbGet("Npc", id, "name")
    if n then bosses[#bosses + 1] = n end
    if #bosses >= 3 then break end
  end
  return { slots = g.slots, bestPct = g.bestPct, bosses = bosses }
end

function QR.GSDungeonBonus(gd)
  if not gd then return 0 end
  return math.min(QR.gsRules.dungeonMax, gd.slots * QR.gsRules.dungeonPerSlot)
end

-- Listen for GearScout's scans so the plan updates when your gear or role changes.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  local api = rawget(_G, "GearScoutAPI")
  if api and api.RegisterCallback then
    pcall(api.RegisterCallback, function()
      cache = nil
      if QR.RequestRefresh then QR.RequestRefresh() elseif QR.Refresh then QR.Refresh() end
    end)
  end
end)
