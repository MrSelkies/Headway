# What Headway is for

Agreed by the Headway devs (Sam, Remedyxz, Sixyn), December 2026. Every change, by people or agents, is
weighed against this. **When a nice-to-have competes with the core, the core wins.**

## Mission

Headway is a WoW Forever companion. It turns your session's objectives into a dynamic route and to-do
list, the best way to do them:
- **Efficient:** the fastest route.
- **Comprehensive:** includes all relevant information, such as why something was left out of the route,
  and picking up quests that aren't in your quest log yet.

## Core (must have, must be excellent)

- **What to do next.** A sensible order for your tasks that updates as you play, complete tasks and add new ones.
- **The right way to travel.** The call between walking, flying and hearthing for each leg, since it
  changes which route is the fastest.
- **The session types**, easy to switch between:
  - **Questing / leveling:** a route from your quest log and the quests available to you, in three styles:
    - Standard: the most efficient route.
    - Chill: avoids harder and grindier quests.
    - Legacy leveling: the standard route, with added stops for Legacy points on the way.
  - **Legacy point farming:** routes for exploring zones, and an option to add Legacy stops to leveling routes.
  - **Dungeon runs:** pick up the dungeon's available quests, then go to the dungeon you chose.
    - Shows when the dungeon's quests are locked behind an available quest chain.
    - The player can add those chains to the route (opt-in), before the dungeon.
- **Your route, your call.** Headway plans around where you're leveling, so detours don't lose your
  route. The player can choose the zone, and skip or hide any single quest (the route drops everything
  that depends on it). Every change is visible and easy to undo, with a clear way back to the
  recommended route.
- **Trustworthy.** Consistent, reliable, accurate information and routes. Avoids sending you on
  inefficient routes or giving bad advice. When quest data looks wrong, it's ranked lower or flagged,
  not followed blindly.
- **Minimal or no lag or stutters.**
- **Nothing that could get an account banned**, and nothing against WoW's terms of service (see `CLAUDE.md`).
- **Quiet by default.** Shows what matters now, never more than one popup at a time, and anything can be
  turned off. Detail is available but never forced on you.

## Next milestone: 4.0, "Take the Helm"

Agreed with Sam on 3 Dec 2026. Sam builds it with Claude; Remedy and Travis review and test.

- **#35 The plan:** Headway plans around the zone you're leveling in, not only where you're standing.
  Detours don't move it, and it asks (one line on the route card, no popup) before switching zones.
- **#36 The path map:** a leveling path from each starting zone, with alternatives, written by people
  in `PathData.lua` and checked against live quest data. Pick any zone and Headway carries on from there.
- **#37 Zone chooser:** zones ranked Best pick, Good pick, Fair, Not now, by what each holds for you
  as you level and by your leveling path; the route card asks when the best pick isn't your zone.
- **#31 Step control:** skip or hide single quests (with whatever depends on them), and a visible
  "Your changes" line with undo and reset. Hidden quests last until you unhide them; skips until logout.
- **#32 Patrolling NPCs:** say "Patrols" and aim at the nearest point of the patrol path. Questie draws
  the path itself; Headway doesn't.
- **#33 Training on a budget:** what to train now when you can't afford it all.
- **Current guide data:** every piece of guide data Headway writes itself (zone ranges, the path, talent
  builds, class quests, dungeon levels) checked against current leveling guides, and checked again
  before each major release (`docs/DATA-REVIEW.md`). Headway can't call its advice the best if it
  follows an outdated guide. (Sam, 4 Dec 2026.) Quest sharing (#7) waits for 4.1, after a group test.

Build order: the plan first, on today's zone ranking (so detours are fixed soonest), then step
control, then the path map and chooser, then patrols and training. Pieces merge as they're done;
the plan is always on (Sam, 3 Dec: no staged rollout).

## Nice to have

- **Map lines:** straight lines from stop to stop on the world map, drawn properly with or without OpenMap.
- **Companion info hub:** the window also serves as an info hub alongside the route.
  - Character info: experience and your projected level after the planned route, hearth location, quest
    log state, bag space with a low-space warning, and equipment durability.
  - Convenience: clickable lines that open game windows, and extras like pinning the nearest flight master.
- **Advice:**
  - **Zones:** where to level.
  - **Dungeons:** which level-appropriate dungeons are worth it, based on quests and gear upgrades.
  - **Gear:** when upgrades should come before moving on.
  - **Quests:** what to abandon, ordering that makes sense, and when to move to another hub or chain.
- **Class and talent guidance:**
  - Talent point suggestions.
  - Important class quests and trainer visits added to the route at the right levels.
- **Party sharing:**
  - Party members' shared quests are worked into each other's routes.
  - Easy quest sharing, showing which quests can be shared but haven't been.

## Extras

- Features outside the route and window, like tooltip info.
- The minimap button, its hover and click.
- Toast messages.
- Info about your other characters.
- **"Short on time" modes** for timed routes. These must be realistic: they build in picking up quests and the
  other things that naturally happen along the way, not just a timed slice of the current quest log.
- **Group questing mode** (adds group quests). Undecided. It might be replaced by a party mode that puts
  everyone on one route. Low priority.

## Not in scope

- **Finding the way.** Headway is a planner, not a guide: no live pathing over terrain and no compass arrow
  (both tried and removed in 3.4). Other addons solve pathing; Headway doesn't compete with them.
- **Acting for the player.** Headway only suggests. Anything protected happens through a button the player
  clicks (see `CLAUDE.md`).

## Dependencies

- **Questie is the only required addon.** The route is built from its quest data.
- Everything else is optional and Headway works fully without it: GearScout (gear scores),
  Shortest Path Forever (walks you to the step Headway pins), OpenMap (its stitched map shows
  Headway's route). Any new integration must be optional too, and a core feature never needs
  one: dungeon quest chains, for example, come from Questie's own data.
