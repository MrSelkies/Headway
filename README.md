<p align="center"><img src="docs/logo.png" width="180" alt="Headway logo"></p>

# Headway

**Your leveling companion for WoW Forever.** Headway turns your quest log into a plan (where to go next, how to get there, what's worth your time) and knows your class: talent picks, training advice, class quests and supplies. Type `/headway` or `/hw`.

*Formerly Headway. The folder is still `QuestRoute`, your settings carry over, and `/hw` still works.*

Headway is read-only and suggestion-only: it never moves, clicks, accepts, turns in, abandons, buys or equips anything for you. You play; it plans.

<p align="center">
  <img src="docs/screenshots/main-window.png" width="400" alt="The Headway window">
  <img src="docs/screenshots/session-picker.png" width="420" alt="The session picker at login">
</p>

## Install

- **CurseForge app** (auto-updates): search for **Headway**.
- **WowUp** (auto-updates): Get Addons → Install from URL → paste this repository's URL, then tick **Auto Update**.
- **By hand:** download `QuestRoute-x.y.z.zip` from [Releases](../../releases/latest) and unzip it into `World of Warcraft\_forever_\Interface\AddOns`, so you have `AddOns\QuestRoute\QuestRoute.toc`. Restart the game.

Requires [Questie](https://github.com/Questie/Questie) (with QuestieDB, its quest database, which the CurseForge app installs along with it). Nothing else is needed.

Even better with [GearScout](https://github.com/Sixyn/GearScout) (gear scored for your spec), Shortest Path Forever (walks you to the step Headway pins) and OpenMap (your route on its stitched world map).

## What it does

### 🗺️ Plans the whole trip

<img src="docs/screenshots/map-route.png" width="420" alt="The route on the world map">

- Orders your quests by distance and value, and plans each quest's **turn-in** after its objectives, so times and XP cover the full trip.
- Tells you how to travel each leg (**walk, fly or hearth**), with your hearth planned across the route and advice on where to set it.
- Walks you through real passes, lifts and bridges between zones, and learns city gates and zone crossings as you play.
- Adds nearby quests to pick up, trainer, repair and vendor stops, and new flight paths you're passing.
- **Route styles:** Standard (recommended), Chill (no long grinds or hard quests), Group (elites go on the route) or Dungeon Run (pick a dungeon from a short list, best first with why; the route leads you there: its quests to pick up, then the entrance; your usual style comes back once you've been in and out). Start a run from the style menu, the session picker, or any dungeon in the Dungeons card. **Time budget:** 30–120 minutes, keeping the stops worth the most XP per minute.
- Quest chains, zone advice ("this zone is running dry"), the level where you'll ding, and when you'll be due new spells.

### 🧭 Leads the way

<img src="docs/screenshots/arrow.png" alt="The compass arrow"> <img src="docs/screenshots/minimap-tooltip.png" width="300" alt="Minimap button tooltip">

- A **compass arrow** at the top of the screen, which points to the flight master first when the plan flies.
- Your **route drawn on the world map** (works with OpenMap) and a dotted **trail on the minimap**.
- **"You're here"** checklist when you reach a stop, ticked off as you go.
- Notes on **NPC tooltips** ("turn in 2 here, +3,150 xp") and a bar under the **quest log** saying what the route plans for each quest.

### 🧙 Knows your class

<img src="docs/screenshots/talents.png" width="640" alt="Talent suggestions beside the talent window">

- **Talent suggestions** for all nine classes (17 leveling builds): open your talents and a small panel shows the next pick, what comes after, and what other guides take instead. Each build follows the Forever guide that agrees most with the others (Icy Veins, Method, Mobalytics creators), and every talent name is checked against your real tree. Automatic follows the tree you're spending in; or pick a build from the panel.
- **Training advice:** open your class trainer once, and from then on Headway says what's worth training (new spells, ranks of spells you use) and what you can skip, with the cost. It shows beside the trainer, on the trainer stop, in the check-in and when you level up.
- **Class quests:** the ones that matter (Bear and Cat Form, your demons, stances, totems, poisons, class weapons) move up the route. Optional ones, like Aquatic Form, are left off: add them from the **Class quests** card.
- **Supplies:** a reminder when you're out of reagents (Ankh, Soul Shards, runes...) or running low on ammo (under about two stacks). Reagents are read from your own spells, so it follows Forever's changes.
- **Talent milestones** in the check-in, like "Mortal Strike at 40".

### ⚔️ Gear and dungeons

<img src="docs/screenshots/dungeon-run.png" width="460" alt="Choosing a dungeon for a Dungeon Run"> <img src="docs/screenshots/cards.png" width="360" alt="Abandon, session and gear cards">

- Rates each dungeon as an option if you can get a group: your quests, level, gear, and which guildmates are online.
- Flags weak gear and quest rewards that are real upgrades. With **GearScout**, upgrades are scored for your spec, dungeons list the bosses that drop them, and upgrades sitting in your bags are pointed out.

### ✨ Feels like part of the game
- **Session picker at login:** standard leveling, chill questing, group questing, a Dungeon Run (with a ready-to-copy LFG line) or a short session, each with a live preview of stops, time, XP and levels.
- Projected XP on the XP bar, toasts when you finish a stop or level up, a session recap, and a check-in with 200+ greetings.
- Foldable cards, focus view, right-click menus, Shift-click to link quests, smooth motion, the game's own UI sounds, accent colors, and settings in **Esc → Options → AddOns**.
- Click the **Hearth** line to hearth, **Quest log** to open your quest log, and **Level** for your character window (secure game buttons you click, like an action bar).
- Pauses inside dungeons and battlegrounds, hides for cutscenes, and fades in combat.
- Refreshes every few seconds and right away when something changes, spreads heavy work across frames so the game never stutters, and never throws error pop-ups (`/hw errors` lists any problems).
- A first-run tour and a built-in guide (the **?** in the title bar).

### 🧰 More
- Quest log cleanup: what to abandon, and a warning when the route's pick-ups won't fit in your log.
- Compact tracker, minimap button, alts window, party sync with groupmates who also run Headway, keybindings, window size and opacity, and a color-blind palette.
- **Copy for Claude:** exports your situation as text you can paste to an AI for advice.

## Commands

| Command | What it does |
|---|---|
| `/hw` | Open or close the window |
| `/hw compact` | Small tracker |
| `/hw session` | Choose today's session |
| `/hw checkin` | Today's summary |
| `/hw talents` | Your leveling build; `/hw talents <build>`, `auto` or `off` to change it |
| `/hw new` | What's new in this version |
| `/hw help` · `/hw tour` | The guide, and the first-run tour again |
| `/hw options` | Settings (also in Esc → Options → AddOns) |
| `/hw lines` | Map lines on or off (or middle-click the minimap button) |
| `/hw arrow` | Quest arrow on or off (or Alt-click the minimap button) |
| `/hw mark` | Save a spot for the quest selected in your quest log |
| `/hw copy` · `/hw alts` · `/hw errors` | Copy for Claude, your characters, problems this session |

## Works with GearScout

If [GearScout](https://github.com/Sixyn/GearScout) 1.0 or later is installed, Headway uses its read-only API for per-spec item scores: rewards that are real upgrades rank higher on the route, dungeons show the slots and bosses with upgrades for you, and upgrades in your bags appear under High priority. Switch it off in Options with "Use GearScout for gear".

## Legacy challenges

Headway reads your Legacy progress from the game and routes the challenges that are about going places: **Explore** (a route style through the subzones you haven't discovered, for the Explorer point), exploring while questing (one click on the Legacy card), Spelunker dungeons marked in the Dungeon Run chooser, and the class levels that earn a point marked on your route.

Where to walk to reveal each subzone comes from [OpenMap](https://www.curseforge.com/wow/addons/openmap)'s data, generated from the game's own tables and terrain (MIT license, OpenMap contributors), with [Wayfaring](https://github.com/christopherboydbrooks-del/Wayfaring) by Remedyxz as a fallback, used with his permission. Thanks to both! Spots you walk into are learned in game and take priority.

## Flights

Headway plans flights on the real flight network (also from OpenMap's data): a flight goes only through flight masters you know, along the actual paths, and its time comes from the real distance flown.

## Releasing (for maintainers)

Bump `## Version:` in `QuestRoute/QuestRoute.toc`, add a section to `CHANGELOG.md`, and push to `main`. GitHub Actions builds the zip, publishes the GitHub release and uploads it to CurseForge.
