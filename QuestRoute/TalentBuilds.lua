-- Quest Route: recommended leveling talent builds for WoW: Forever.
--
-- Each build combines several Forever leveling guides, not Classic ones; Forever
-- reworked the talent trees. A talent is in the build when most sources take it, at
-- the rank most of them take; the order follows where the sources place it.
-- When the sources split, the step lists the other picks under `alt`. Only talent
-- names, ranks and levels come from the guides; every note here is our own words.
--
-- In game, each talent name is checked against your actual talent tree before it's
-- suggested; anything that no longer matches the game is left out and reported in
-- /qr talents.
--
-- steps: { talent, rank after this step, level you'd have it by, note, alt }

local _, ns = ...
local QR = ns.QR

QR.talentBuildsAsOf = "2026-11-30"

QR.talentBuilds = {
  WARLOCK = {
    default = "affliction", -- most sources recommend Affliction for leveling
    {
      key = "affliction", name = "Affliction", tree = 1,
      summary = "DoTs and drains: low downtime, steady solo leveling.",
      sources = { "Icy Veins", "Method", "Mobalytics (Kargoz)", "Warcraft Tavern" },
      steps = {
        { "Improved Corruption", 5, 14, "Instant Corruption: every source starts here or close to it." },
        { "Suppression", 3, 17, nil, "Some sources take 4-5 points here right away." },
        { "Improved Bane of Agony", 2, 19 },
        { "Improved Life Tap", 2, 21 },
        { "Improved Drains", 3, 24, "Drain tanking gets much safer." },
        { "Nightfall", 2, 26 },
        { "Pandemic", 3, 29 },
        { "Siphon Life", 1, 30 },
        { "Soul Siphon", 3, 33 },
        { "Grim Reach", 2, 35, "Only some sources; any Affliction points that get you to the next row work." },
        { "Shadow Mastery", 5, 40 },
        { "Wrack", 1, 41, "The 31-point talent." },
        { "Malevolence", 5, 46 },
        { "Fel Concentration", 3, 49 },
        { "Suppression", 5, 51 },
        { "Amplify Curse", 1, 52 },
        { "Unholy Power", 5, 57, "Into Demonology for a stronger demon.", "One source takes these 5 points early, around level 18." },
        { "Demonic Energies", 2, 59 },
        { "?", 1, 60, "Your choice: the sources don't agree on the last point.",
          "Improved Shadow Bolt, Fel Vitality, Curse of Exhaustion or Shadowburn" },
      },
    },
    {
      key = "demonology", name = "Demonology", tree = 2,
      summary = "A tougher demon does the work; Affliction after 40.",
      sources = { "Icy Veins", "Mobalytics (Kargoz)", "Warcraft Tavern", "Method" },
      steps = {
        { "Unholy Power", 5, 14, "Your demon hits much harder from the start." },
        { "Demonic Energies", 2, 16 },
        { "Fel Vitality", 3, 19 },
        { "Improved Voidwalker", 3, 22, "For a Voidwalker as your main pet.", "Improved Sayaad if you'd rather run the Succubus or Incubus" },
        { "Master Summoner", 2, 24 },
        { "Demonic Brand", 3, 27 },
        { "Fel Domination", 1, 28 },
        { "Demonic Sacrifice", 1, 29, "Needed to unlock what comes next; most sources don't sacrifice until 40." },
        { "Soul Link", 1, 30 },
        { "Demonic Knowledge", 3, 33 },
        { "?", 1, 34, "Your choice: the sources don't agree on this point.",
          "Demonic Aegis, Improved Sayaad or Demonic Embrace" },
        { "Master Demonologist", 5, 39 },
        { "Demonic Pact", 1, 40, "The 31-point talent." },
        { "Improved Corruption", 5, 45 },
        { "Suppression", 4, 49 },
        { "Improved Life Tap", 1, 50 },
        { "Improved Bane of Agony", 2, 52 },
        { "Pandemic", 3, 55 },
        { "Nightfall", 2, 57 },
        { "Improved Life Tap", 2, 58 },
        { "Suppression", 5, 59 },
        { "?", 1, 60, "Your choice: the sources don't agree on the last point.",
          "Improved Drains, Fel Concentration or Grim Reach" },
      },
    },
  },
}
