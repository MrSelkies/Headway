# Headway: notes for Claude (and anyone working on the code)

Headway is a WoW Forever leveling companion addon (Lua 5.1, Interface 16001). It plans a quest route from
your quest log and Questie's data, and adds travel, gear, talent, training, dungeon and Legacy advice.
Three people work on it, each often with a Claude agent: Sam (owner, merges and ships releases),
Remedyxz (Wayfaring's author; Wayfaring is merged into Headway) and GearScout's author (the GearScout
integration, `GearScout.lua`). Read this whole file before changing anything, and `docs/GOALS.md`: what Headway is for, what's core and
what's a nice-to-have. When a nice-to-have competes with the core, the core wins.

## The one hard rule: never anything that could get an account banned

Headway is **read-only and suggestion-only**. It never moves the character, clicks, casts, targets,
accepts or turns in quests, abandons, buys, sells, equips, or uses items by itself. Anything protected
happens only through a **secure game button the player clicks** (SecureActionButtonTemplate with
`type = "item"` or `type = "click"` on a micro button), the same as an action bar button. No exceptions,
however convenient. If a feature would need the addon to act, it shows the player what to do instead.

Related lessons:
- Never open Blizzard panels from addon code (it taints them). Use the secure `click` type on
  `CharacterMicroButton` / `QuestLogMicroButton` instead.
- Secure buttons can't be moved, shown or hidden in combat. Hide them **and ClearAllPoints them** on
  `PLAYER_REGEN_DISABLED` (an anchored secure button locks the row it's anchored to).
- Heavy work runs in slices (`QR.MaybeYield()` inside a coroutine, ~6 ms a frame) so the game never
  stutters. Never compute several routes in one frame (the session picker's previews run in the
  background with `QR.PreviewRouteAsync`).

## Repository layout

- `QuestRoute/`: the addon (folder, SavedVariables and internals keep the old name `QuestRoute`;
  namespace `QuestRouteCore` / `QR`; slash commands `/headway`, `/hw`, plus `/qr`, `/questroute`).
- `tests/`: the test suite (a mock WoW + Questie world, see below).
- `tools/luacheck.py`: syntax check for Lua files (`python3 tools/luacheck.py QuestRoute/*.lua`).
- `docs/`: CurseForge description, screenshots, plans.
- `.github/workflows/release.yml`: builds and publishes a release when the TOC version changes on `main`.
- `.github/workflows/tests.yml`: runs the checks and the test suite on every push and pull request.

## Workflow

1. **Branch for every change**: `git switch -c <who>/<topic>` (for example `claude/terrain-grid`,
   `remedyxz/explore-list`). Never push straight to `main`.
2. Make the change. Keep it focused: two people editing `Render.lua` or `Core.lua` at once is where
   conflicts come from. Say in the issue what you're working on.
3. Run the checks (below). Install into the game and try it. On WoW Forever, `/reload` picks up every
   change, including new files added to the TOC: no game restart needed (checked 3 Dec 2026).
4. Open a pull request: what changed, why, how it was tested, and any test result that changed on purpose.
5. Another contributor reviews; Sam merges. Agents can't talk to each other: write pull requests and
   issues so the next agent can pick them up cold.
6. **Before a major release (x.0):** check Headway's own guide data against current leveling guides
   (`docs/DATA-REVIEW.md`: what to check, sources, last dates) and log the review there.
7. **Releases are Sam's call** ("ship it"): bump `## Version:` in `QuestRoute/QuestRoute.toc`, add a
   section at the top of `CHANGELOG.md`, update `QR.whatsNew` in `Help.lua` for big features, merge to
   `main`. The release workflow builds `QuestRoute-<version>.zip`, publishes the GitHub release and
   uploads to CurseForge (project "quest-route-forever"). Merging without a version change ships nothing.

## Checks before every pull request

```
python3 tools/luacheck.py QuestRoute/*.lua
cd tests && python3 run_all.py
```

`run_all.py` runs every `tests/run*.py` and compares its output with `tests/expected/<name>.txt`.
A **CHANGED** test means behaviour changed. If the change is intended, save the new output with
`python3 run_all.py --update runNN` and say so in the pull request; otherwise it's a bug.
Needs Python 3 and `pip install lupa`.

### How the tests work

`tests/run6.py` loads the mocks (`mock*.lua`, `uistub.lua`) and then every addon file in TOC order (its
`FILES` list: **add new addon files there too**). `run20.py` builds on it, and most tests exec run20's
setup and then drive the addon from Lua (`rt.execute`), printing lines that the expected file pins down.
Known mock limits: `C_Timer.After` runs immediately; mock frames don't store their parent (find cards by
title text, not `GetParent`); map 1454 is Orgrimmar (a city), so use map 1413/1411 for field tests;
`legacymock.lua` is real Legacy data from Sam's account (`/hw legacy`).

To write a new test, copy a recent one (run59, run61, run62), keep its output deterministic, run it
once to save its expected result, and check that result by eye.

## Architecture (files in load order)

| File | What it does |
|---|---|
| Core.lua | Reading the quest log, Questie lookups (`QR.dbGet`, cached), positions (`QR.ToWorld`, `QR.Dist`), enclosed areas (valleys with exits), building the route (`QR.BuildRoute`: items, clustering, ordering with dependencies) |
| Options.lua | Settings (`QR.Opt` / `QR.SetOpt`), palettes, the options window |
| XP.lua | Quest XP and session pace |
| MapData.lua | **Generated** from OpenMap (MIT): flight network and explore spots. Regenerate, don't edit |
| Travel.lua | Hearth and flight paths learned by watching; walk / fly / hearth per leg on the real flight network |
| Gear.lua, GearScout.lua | Gear verdict; GearScout integration (item scores, bag upgrades, missing weapon skills) |
| Services.lua | Trainer / repair stops, nearest vendor, bag slots, quest reward upgrades |
| Pickup.lua | Which quests to pick up (on the way, hub first) |
| Learn.lua | Learning quest locations Questie lacks |
| Chains.lua, ClassQuests.lua | Quest chains; class quests (core vs optional) |
| Dungeon.lua | Dungeon analysis, Dungeon Run, DungeonJournal chains, route styles (`QR.SetRouteStyle`) |
| Abandon.lua, Zones.lua | What to abandon; when to change zones (zone level table `QR.levelZones`) |
| LegacyData.lua | **Generated** from Wayfaring: community subzone positions (fallback) |
| Legacy.lua | Legacy challenges: Explorer / Spelunker / class points, Explore route, explore-while-questing, Legacy leveling |
| Budget.lua, Plan.lua | Time budget; skipping, level-up markers, stop details |
| Moments.lua | Toasts, arrival checklist |
| Comfort.lua, Integration.lua | Combat fade, NPC tooltips, town summaries, quest log notes |
| Help.lua | Guide, tour, What's new |
| TalentBuilds.lua, Talents.lua, Training.lua, Supplies.lua | Class advice |
| Session.lua | Session picker and its sub-menus (Questing, Dungeon Run, Explore) |
| Party.lua, Alts.lua | Party sync; your characters |
| Skin.lua | Look and layout of rows and cards |
| Render.lua | Turns the plan into rows (`QR.Compute` is the whole pipeline) |
| MapRoute.lua | Route lines on the world map and the minimap trail |
| UI.lua | Windows, secure buttons, slash commands, refresh timing |
| Minimap.lua | Minimap button |

## Data sources and credits

Questie / QuestieDB (quests, NPCs, objects, townsfolk); OpenMap (MIT: flight network, explore spots;
keep its notice in MapData.lua); Wayfaring by Remedyxz (subzone positions, being merged into Headway);
DungeonJournal (read at runtime: dungeon quest chains; don't copy its data without permission);
GearScout (read-only API).

**No live pathing, no arrow.** Headway is a companion and planner, not a guide that finds the way: map
lines go straight from stop to stop, and there's no compass arrow (removed in 3.4.4). Path-finding over terrain was tried (3.4) and removed
because it made the game stutter; don't add it back. Distance estimates for planning (`QR.Dist`,
zone crossings, the flight network) stay.

## Style

- Player-facing text is plain, short and specific. No jargon, no exclamation marks, no blame.
- Comments say why, in full sentences.
- Anything that acts (that isn't a secure button) is one action per player click, like quest sharing.
- Watch Lua's multiple returns: `local a, b = f and f()` keeps only the first value. Use
  `if f then a, b = f() end`.
- Don't change a font's size with SetFont on a reused FontString (it stacks): use a separate font object.
