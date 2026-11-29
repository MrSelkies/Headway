<p align="center"><img src="docs/logo.png" width="180" alt="Quest Route logo"></p>

# Quest Route

A World of Warcraft: Forever addon that turns your quest log into a leveling route. Type `/qr`.

It's read-only and suggestion-only: it never moves, clicks, accepts, turns in, abandons, buys or equips anything for you.

## Install

**With the CurseForge app (auto-updates):** search for Quest Route once it's published there.

**With WowUp (auto-updates):** WowUp → Get Addons → Install from URL → paste this repository's URL. Then right-click Quest Route in My Addons and tick **Auto Update**.

**By hand:** download `QuestRoute-x.y.z.zip` from [Releases](../../releases/latest) and unzip it into `World of Warcraft\_forever_\Interface\AddOns`, so you end up with `AddOns\QuestRoute\QuestRoute.toc`. Restart WoW.

Works best with [Questie](https://github.com/Questie/Questie) installed. TomTom is optional.

## Features

**Routing**
- Orders your quests by distance and value, and shows what to do at each stop
- Pulls in nearby quests you can pick up (skips PvP quests), plus trainer, repair and vendor stops when needed
- Tells you how to travel each leg: walk, fly or hearth, with your hearth planned across the whole route
- Knows capital cities are only walkable through their gates and elevators, and learns where they are
- Shows XP per quest, route XP, estimated route time, XP/hour and time to level
- A compass arrow at the top of the screen points to your next stop
- Your route is drawn on the world map (works with OpenMap), with a dotted trail on the minimap

**Gear and dungeons**
- HIGH PRIORITY banner for anything urgent
- Flags weak or empty gear slots and when to stop at the AH; highlights quest rewards that upgrade a weak slot
- Rates each dungeon HIGH/MEDIUM/LOW for whether it's worth forming a group (your quests, level, gear, guildmates online by name)

**Quest log cleanup**
- Quests to abandon, and ones worth considering dropping

**Quality of life**
- Full window, compact tracker, minimap button
- Click a quest to open it in your log (Shift-click for the map); Pin sets a waypoint (TomTom supported) that moves on as you finish stops
- Party sync with groupmates who also run Quest Route
- Alts window, keybindings, text size, color-blind palette, adjustable thresholds
- Copy for Claude: exports your situation as text for asking an AI

## Commands

`/qr` toggle · `/qr compact` · `/qr full` · `/qr copy` · `/qr alts` · `/qr options` · `/qr arrow` · `/qr maproute` · `/qr trail` · `/qr minimap` · `/qr refresh` · `/qr reset` · `/qr clickdebug`

## Releasing (for maintainers)

Bump `## Version:` in `QuestRoute/QuestRoute.toc`, add a section to `CHANGELOG.md`, and push to `main`. GitHub Actions builds the zip and publishes the release automatically.

## Works with GearScout

If [GearScout](https://github.com/Sixyn/GearScout) (1.0 or later) is installed, Quest Route uses its per-spec item scores: quest rewards that are real upgrades rank higher on the route (and show how much better they are), dungeons show which slots and bosses have upgrades for you, and upgrades already in your bags appear under High priority. Turn it off in Options with "Use GearScout for gear". Without GearScout, Quest Route uses its own gear checks.
