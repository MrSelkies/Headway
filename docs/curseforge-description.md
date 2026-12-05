# Headway

**A leveling companion for WoW Forever that plans the trip and leaves you at the wheel.**

Headway reads your quest log and works out a plan: where to level, what to do next, who to talk to and how to get there. It's built on Questie's quest data and checked against current leveling guides. Change the plan whenever you like: skip a quest, pick a different zone, do things in your own order. Headway adjusts instead of breaking.

Type **/hw** to open it.

![The Headway window: Now, on the way to Ratchet](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/main-window.png)

---

## You choose where to level

![Where to level: every zone ranked for you](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/where-to-level.png)

Click "Questing in ..." at the top of your route to see every zone worth your time, ranked for you:

- **Best pick, Good pick, Fair, Not now**, based on what each zone holds for your level now and over the next few levels. Each zone's level range is colored for you.
- **Your leveling path:** for every starting zone and race (Horde, Alliance and Skyborne), with the usual next zone and the good alternatives, all the way to 60.
- **Plain reasons:** "next on your path (Splintertree Post)", "~13 quests for you", "2 already in your log".

Pick a zone and the route stays there. Quests elsewhere wait under Other zones, and turn-ins you'll pass on the way still come along, so you never run past a reward. When another zone becomes the better choice, a line on your route says so: click it to switch, or right-click to stay.

## One thing at a time

![Now and Then in Brill](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/now-step.png)

The top of your route is always **Now**: the one person to talk to or the one objective to finish. Below it, **Then** says who's next.

- **The pin lands on the right spot:** the NPC you need, or the nearest place their mobs actually are. When Headway doesn't know where something is, it says "No location yet" instead of guessing, and learns the spot as you play it.
- **Do things in any order.** Headway works like GPS, not printed directions. Finish steps however you like, wander off, come back: Now is always the best next move from where you are.
- **It doesn't jump around** while you walk, and it never tells you you're going the wrong way.
- **Your call.** Open "The rest of ..." and click any step to make it your Now.
- **On the way to a town,** you see what's waiting there ("5 turn-ins, 3 pick-ups, train") and who's first.

## Your route, your way

![The Your changes bar](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/your-changes-bar.png)

![Your changes, each with undo](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/your-changes.png)

- **Skip** a quest until you log out, or **hide** it from your route, along with whatever depends on it. Right-click a quest to do it.
- **The bar at the bottom** shows everything you've changed, with undo and a reset.
- **Play your way today:** Standard (the most XP for your time), Chill (no long grinds or hard quests), Group (elite quests and dungeons rank higher), a time limit of 30 to 120 minutes, or Legacy leveling.
- **Choose a session when you log in:** questing, a Dungeon Run or exploring for Legacy, each with a preview of the time and XP.

## Getting there

![The route on the world map](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/map-route.png)

- **Walk, fly or hearth** for each leg, using the flight paths you actually know. Click the hearth line to use your Hearthstone.
- **Your route on the world map,** and an optional trail on the minimap.
- **The next step pinned** for you on the game's own map. With Shortest Path Forever, that pin is where it walks you.
- **Advice along the way:** a new flight path nearby, where to set your hearth, and NPCs who walk a path ("Patrols").

## Sound advice for your class

![The next talent, beside the talent window](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/talents.png)

- **Talents:** the next pick from a leveling build for your spec, shown right beside your talent window.
- **Training:** what's worth training and what you can skip, based on the spells you actually use. Short on money? It says what to train first.
- **Class quests that matter** (forms, pets, stances, totems, poisons) move up your route; optional ones wait until you want them.
- **Supplies:** a reminder when you're out of reagents or low on ammo.

Talent builds, zone ranges, the leveling path and dungeon levels come from current guides (Icy Veins, Method, wow.gg, Wowhead, Blizzard's notes), and are checked again before every major update.

## Gear and dungeons

![Dungeon Run: pick a dungeon](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/dungeons.png)

![A Dungeon Run to Wailing Caverns](https://raw.githubusercontent.com/MrSelkies/Headway/main/docs/screenshots/dungeon-run.png)

- **Which dungeons are worth a group right now,** and why.
- **Dungeon Run:** every quest for the dungeon you can grab on the way, from quest givers, wanted posters and items that drop outside, then the entrance.
  - **Quest chains** that open a dungeon quest are shown with their steps and a rough time. Short ones near you join the run; add or drop any with a click.
  - **Work you can do outside** for dungeon quests you already have is done on the way.
  - **Nothing hidden:** it says how many quests are picked up inside, and why any others aren't on the run.
- **Weak gear slots, and quest rewards that are real upgrades.**
- **Works with GearScout:** upgrades scored for your spec, the bosses that drop them, and upgrades already in your bags.
- **What to abandon** when your quest log fills up.

## Legacy

- **Explorer and Spelunker:** what's left, with a route through the subzones you haven't found.
- **Explore while questing:** undiscovered subzones near your route, picked up on the way.

## Fits in

- **NPC tooltips and the quest log** say what your route plans for them.
- **Projected XP** on your XP bar, short toasts for level-ups and finished stops, and a session recap.
- **Fades in combat, pauses in dungeons and hides during cutscenes.** Heavy work runs in the background, so the game doesn't stutter.
- **A compact tracker,** a minimap button, your alts at a glance, party sync and keybindings.
- **Settings** in Esc → Options → AddOns, with accent colors, window size and opacity, and a color-blind palette.
- **A short first-run tour,** and a guide behind the **?** in the title bar.

## Safe by design

Headway only plans and suggests. It never moves your character, clicks, targets, accepts or turns in quests, buys, sells, equips or uses anything on its own. The few lines that use something, like your Hearthstone or a quest item, are ordinary game buttons that only act when you click them, just like an action bar button.

---

## What you need

**Requires Questie.** The CurseForge app installs QuestieDB, Questie's quest database, along with it. Nothing else is needed.

**Even better with:**
- **GearScout:** quest rewards, dungeon drops and bag upgrades scored for your spec.
- **Shortest Path Forever:** walks you to the step Headway pins on your map.
- **OpenMap:** your route drawn on its stitched world map.

**Commands:** /hw · /hw session · /hw changes · /hw talents · /hw compact · /hw help · /hw options  (/headway works too)

*Formerly Quest Route: your settings carry over, and /qr still works.*
