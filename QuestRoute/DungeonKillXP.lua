-- Headway: dungeon kill XP, measured by players (guide data, kept by hand).
--
-- No database has Forever's kill XP per dungeon (its mob XP is about 55% below Classic, and how
-- many mobs a dungeon holds isn't listed anywhere), so Headway measures it on your own runs (XP.lua)
-- and ships what players have measured here. Your own measurement always wins.
--
-- To add one: a player who has run the dungeon types /hw killxp and sends the line it shows, e.g.
-- "Headway kill xp: Wailing Caverns @18 0.36 | Ragefire Chasm @15 0.22". Each entry: the level it
-- was measured at, and the kill XP of one run as a share of that level. Log additions in
-- docs/DATA-REVIEW.md (who, when).

local _, ns = ...
local QR = ns.QR

QR.dungeonKillXPShipped = {
  -- ["Wailing Caverns"] = { { 18, 0.36 } },
}
