# Changelog

## 5.0.0
**Play, don't plan.** Headway now works the way you play: a small tracker that says what to do now, and a full window for when you're deciding something.

- **The tracker comes first.** Headway opens as the tracker: **Now** (who to talk to or what to finish, pinned), **Then**, and a few lines not to miss while you're there: quests to pick up nearby, a new flight path, an upgrade in your bags, spells to train when you're in town, bags nearly full, setting your hearth.
  - Click a quest's line to open it in your quest log; right-click it to do it first, skip it or hide it.
  - `/hw` and a left-click on the minimap button show or hide it; right-click (or `/hw full`) opens the full window.
- **Do this first.** Make any quest lead your route, through its whole chain: right-click it, use the new button under the quest log, or `/hw first`.
  - Class quests are offered when you pick them up ("Class quest: Call of Fire").
  - Quick stops you pass on the way still come along; a much harder next step asks before it takes over; it's kept across logins.
- **Just your route.** No session picker and no route styles. Questing is the route.
  - **What else** in the full window has the other things that make sense now: a **Dungeon Run** (recommended ones first), **other zones** to level in (how many levels each would carry you, your quests there), your **group quests** (one click puts them on the route), and **exploring** for Legacy.
  - Chill is gone: hard quests stay on the route, marked hard or very hard, for you to skip if you like. Legacy leveling is the "Explore while questing" switch.
  - It replaces the Out of the way, Other zones, Other continent, Group / elite and No location cards.
- **Facts, not verdicts.**
  - **Dungeons** show tags you can hover: quests for you, levels they'd carry you (with Forever's real quest XP, and kill XP measured in play), gear upgrades, Legacy. Dungeons in the other faction's land are marked, and those inside the other faction's capitals aren't listed.
  - **Gear** isn't rated any more: no priority, no auction house stop. An upgrade in your bags is still said, and reward upgrades are marked on their quests.
  - Hard quests no longer pull the route toward them, and too-high quests aren't held back or suggested for abandoning.
  - No route time, XP total or pace in the header; no session card, check-in or recap.
- **Where to level.** Zones are ranked by how far their quests carry you. Choosing a zone with none of your quests yet takes the route there. Zones you've outgrown aren't listed.
- **Every quest in town.** When the route stops in a town, every quest to pick up there comes along, up to what your quest log holds.
- **Training.** A line says when new spells are waiting (from your spellbook, before you've ever visited a trainer); click it to add a trainer stop. Druid spell data, with key spells for feral and balance first.
- **Hearth.** A suggestion to set your hearth where you're questing, when it's set far away.
- **Kill XP.** `/hw killxp` gives your measured dungeon kill XP, to share; shared numbers ship with Headway.
- **Fixes.** Quests Questie wrongly held back for your race are back. Auto-pin keeps going after a `/reload`. Explore steps no longer say "Sell junk". Tags wrap in a narrow window.

## 4.0.1
- **Hearth planned even if you haven't been back.** Headway now finds where your hearth is set from the town's innkeeper, so a hearth set in a town you haven't stood in since (with no flight path there yet) is on the route, instead of "location not learned yet".

## 4.0.0
**Take the Helm.**

- **Your zone, your route.** Headway plans around the zone you're leveling in, not just where you're standing. The route stays there, wherever you wander; quests in other zones wait under **Other zones**.
  - Turn-ins you'll pass, and errands in a city you're in or heading to, still come along, so you never run past a reward.
  - Another zone's quest only joins the route when the route also turns it in.
- **Where to level.** Click "Questing in ..." on your route for zones ranked for you: **Best pick**, **Good pick**, **Fair** and **Not now**, with each zone's level range colored for you.
  - The ranking weighs what a zone holds for you now and over the next few levels, by XP rather than by count. Quests you already have count, but no longer dominate.
  - It follows a **leveling path** from your starting zone, with alternatives, for every race: Horde, Alliance and Skyborne, all the way to Mount Hyjal. A zone you've already passed on your path counts for less.
  - When another zone becomes the better pick, a line on your route says so. Click it to switch, right-click to stay.
  - This replaces the Zones card.
- **One thing at a time.** The top of your route is **Now**: the one person to talk to (everything you do with them: turn in, pick up, train) or the one objective to finish, with **Then** below it and the rest of the place folded away.
  - The pin lands on that NPC's exact spot, or the nearest spot where the mobs are, and moves on by itself as you finish each step.
  - Do things in any order: Now is the best next move from where you are, doesn't jump about while you walk, and any step can be clicked to make it Now.
  - Stops right next to each other (a trainer beside your turn-ins) are one place, named after its subzone.
  - A quest with no known location says "No location yet" instead of a guessed pin. When you talk to an NPC Questie has in the wrong spot, Headway remembers where they really are.
- **Your route, your way.** Right-click a quest to **skip it for now** (until you log out) or **hide it** from your route, along with what depends on it. The bar at the bottom of the window shows your changes, with undo and a reset (`/hw changes`).
- **Dungeon Run, complete with Questie alone.** No other addon needed.
  - **Quest chains:** quests that open only after a chain show their steps and a rough time. Short chains near you or the entrance join the run by themselves; click any chain to add it or take it off.
  - **Work outside first:** dungeon quests in your log with objectives outside are done on the way.
  - **Every kind of quest giver:** wanted posters and other objects, and items that drop outside, are on the route too, at the spot nearest you.
  - **Nothing hidden:** the run says how many quests are picked up inside, and lists the dungeon's other quests with why each isn't on the run (too low, a later level, no location yet, needs reputation).
  - Dungeon Journal is no longer read: everything comes from Questie.
  - Starting a run no longer pops up an LFG line to copy.
- **Patrols.** When the NPC you need walks a path, the quest says "Patrols" and the route aims at the nearest point of its path.
- **Training on a budget.** Short of money at the trainer? Headway says what to train now (new spells first, then the spells you cast most) and how much more the rest needs.
- **Click to hearth.** Click the route's hearth line to use your Hearthstone. Like every Headway button that uses something, it's a game button you click yourself (left-click only, not in combat).
- **Checked against current guides.** Zone ranges, the leveling path, talent builds, class quests and dungeon levels were checked against Icy Veins, Method, wow.gg, Wowhead and Blizzard's notes, and will be again before each major update. Excavation Site: Wetlands is now 24-29.
- **Shorter toasts and check-in.** Toasts stay up 3 seconds (hover to keep one). The login check-in is four short lines at most.
- **Help, tour and What's new** cover all of the above.

## 3.4.6
- **Fixed:** the Zones card could tell you a zone was nearly done and suggest moving on to the same zone (seen in Tirisfal Glades). Quests filed under a zone's subzones now count toward the zone, and the zone you're in is never suggested as the next one.

## 3.4.5
- **Your next stop is pinned automatically.** Each new stop gets a pin (TomTom if you have it, otherwise the game's map pin) that moves along as you go. A pin you set yourself is left alone, and a stop you unpin stays unpinned. Turn it off in Options, under Map.
- **Training on WoW Forever:** the trainer panel no longer says "Nothing new to train" when there are spells to learn. It now reads Forever's trainer list, which arrives a moment after the window opens, and new ranks of spells you know show up too. Visiting a trainer no longer changes its filters.
- **Fixed a crash** (`Travel.lua:190`) when saved flight paths included an entry Headway couldn't read. That entry is dropped and learned again at the next flight map.
- **Quest route card:** the header shows just the stop count.
- **`/hw trainer`** shows what the trainer reports, for reporting a wrong training list.

## 3.4.4
- **Cleaner main window.**
  - **Session button:** the title bar's style dropdown and ★ are now one button that names your session ("Questing: Standard", "Dungeon: Wailing Caverns", "Explore") and opens the session picker. The time dropdown is gone; short timed sessions are in the picker, and `/hw budget` still works.
  - **Quick styles:** while questing, the Quest route card has Standard, Chill and Legacy buttons to switch with one click.
  - **Title bar order:** session, refresh | compact tracker, your characters | options, guide.
  - **Less above the route:** the hearth and quest log lines show only when there's something to know, and the flight path count is gone. The route line is shorter; hover it for the exact XP and your pace.
  - **Distances** are rounded: "~1,200 yd".
- **Map lines work without OpenMap.** On the default world map, long legs were cut short and flights were missing. Lines now draw whole, with the stop numbers on top.
- **No more arrow.** Headway plans your route; it doesn't steer you. The arrow, its option, `/hw arrow` and its key binding are removed. Map lines and pins stay.
- **Reload UI** moved to the bottom of the options window, and opens on the first click.
- **Minimap button:** middle-click opens the options. Map lines are in the options, or `/hw lines`.

## 3.4.3
- **Smoother login and /reload.** Headway's startup work is spread out and much lighter:
  - Its lookup lists from Questie are saved between sessions instead of being rebuilt at every login. They're rebuilt only after Questie or the game updates.
  - Legacy progress is read in the background a few seconds after login. Your class's Legacy tiers are looked up once.
  - Ordering your stops and adding nearby subzones no longer repeat the same distance calculations.
- **Minimap trail off by default.** The route on the world map stays on. Turn the trail on in the options or with `/hw trail`.
- **Take the tour any time:** a button at the bottom of the guide (the **?** in the title bar).
- **Options window:** wider, so nothing overlaps.
- **`/hw profile startup`** shows what Headway does in the first 20 seconds after a reload, for reporting a slow login.

## 3.4.2
- **No more stutter every few seconds.** Working out which quests to pick up along your route could freeze the game for over half a second on each refresh. It now does far less work and spreads what's left over several frames, so refreshes no longer hitch.
- **No live pathing.** Headway is a planner, not a guide that finds the way: the arrow points straight at the next stop, and map lines go straight from stop to stop. The walking map from 3.4.0 is removed. Walk, fly and hearth advice for each leg stays.
- **`/hw profile`** shows which parts of Headway take the most time, for reporting a slowdown.

## 3.4.1
- **Training:** the trainer panel no longer says "Nothing new to train" when there are new spells to learn. Spells shown greyed out in your spellbook, not learned yet, were counted as learned.
- **CurseForge:** Headway now lists Questie as a required dependency and OpenMap as optional, so the CurseForge app installs them with it.

## 3.4.0
**Walking over real ground**
- Routes, world map lines and the arrow now go around cliffs, mesas and steep hills instead of straight over them. Headway has a walking map of Kalimdor and the Eastern Kingdoms built from the game's own terrain: how steep the ground is, where you'd swim, and where lava blocks the way.
- Walking times use the real distance, so flights and hearths are suggested where they actually save time, including from WoW Forever's own zones like the Riverglades.
- Routes are worked out in the background a little at a time, so the game never stutters. A new leg can take a second or two to bend around the terrain.
- Bridges, tunnels and lifts aren't part of the terrain (Thandol Span, the Great Lift, the tunnel from Dun Morogh to Loch Modan). There Headway keeps its usual estimate.

**Flights**
- Flight times follow the real flight network (from [OpenMap](https://www.curseforge.com/wow/addons/openmap), MIT licence), along the paths you know. No flight is suggested when the flight paths you know don't connect, for example across continents.

**Legacy**
- Undiscovered subzones are routed to the exact spot that reveals them (from OpenMap).
- If you used Wayfaring, the subzone spots it learned are brought over once.
- The Explore toast shows the subzone count for the zone you picked.

**Session picker**
- It opens without a stall: route previews are worked out in the background.
- Standard, Chill, Group and Legacy leveling sit behind one Questing button, like Dungeon Runs. Long titles wrap, and the preview numbers sit in a fixed column.

**More**
- The Copy for Claude export says whether the walking map is loaded.

## 3.3.0
**Legacy challenges**
- Headway reads your Legacy progress from the game (it works before the Legacy window unlocks). A new **Legacy** card shows Explorer progress by continent, the subzones left in your zone, your next Spelunker tier and your next class point, with one-click shortcuts.
- **Explore** route style: the shortest way through a zone's undiscovered subzones, then on to the next zone. Choose the zone from a list ordered by fit (your faction's zones in your level range first, enemy territory last), then by how close you are to finishing it, then by distance. Each zone shows how far away it is. Change zone any time from the Explore card.
- **Legacy leveling** route style: Standard questing that also works on Legacy. Quests whose giver, turn-in or mobs are in an undiscovered subzone go first ("Legacy: reveals ..."), nearby subzones join the route, and dungeons you still need for Spelunker rank higher.
- **Explore while questing:** one click on the Legacy card adds undiscovered subzones that are a short detour from your normal route.
- Walking into a subzone counts it at once and learns its exact spot.
- The Dungeon Run chooser marks dungeons Spelunker still needs; the route marks the level that earns a class point ("Legacy point: Novice Shaman").
- Subzone positions come from [Wayfaring](https://github.com/christopherboydbrooks-del/Wayfaring) by Remedyxz, with permission. Thanks!

**Dungeon Runs**
- With DungeonJournal installed, the run lists the dungeon's quests that are locked behind a chain. Click one to add the chain to the run; each step leads until the quest unlocks.

**More**
- The session picker opens any time from the new star button in the title bar.
- No more "Equip from your bags" for items you can't use yet (weapon or armor skill not trained, or too high a level): they're noted in the Gear card with what's needed. Quest rewards say "needs X training" too.
- `/hw legacy` copies everything the game reports about Legacy challenges.

## 3.2.2
**The main window**
- **Bags line:** "Bags: used/total" above the Quest route card. At 5 or fewer free slots it turns into a warning (red count, bigger text, "Sell junk") with a pin button for the nearest vendor. Click the line to open your backpack. Junk is no longer a route stop.
- **Flight paths line:** a pin button for the nearest flight master. The hint is now "open a flight map to sync".
- **Use: lines** for quest items in your bags can be clicked to use the item, through a secure game button like the Hearth line (out of combat).
- **Tooltips:** hover a Reward line for the item's tooltip (Shift-click links it), and a Leads to line for the follow-up quests and their XP.
- **Gear card:** an Open GearScout line (/gs ui).
- **Zones card** now says whether to stay or move on, using real leveling zone ranges. Other races' starting zones and the other faction's zones are never suggested; when it's time to move, it suggests zones that fit your level, same continent first.

**The arrow**
- Among a quest's mobs it shows what's left to do ("Practical Prey: 0/4 Durotar Tiger Fur") instead of a bare "You're here".
- A pin you set elsewhere (a vendor, a flight master) leads, even while you're at a stop. Vendor and flight master pins stay until you've sold your junk or learned a flight path.

**Fixes**
- The Valley of Trials area no longer covers Kolkar Crag, which sent work there through the valley exit or by hearth.

## 3.2.1
- **Take a hub's quests before you leave.** Quest givers within 200 yards of you (quests to pick up, quests ready to hand in) come first, before the route heads out to the field.
- Turn-ins you can only make after finishing a quest get their own stop, so they no longer pull a hub's pick-ups to the end of the route. When nothing falls between the two visits, they're shown as one stop.
- Fixed an "action blocked" error (Button:ClearAllPoints) when the main window updated during combat.

## 3.2.0
**Smarter routes**
- **Starting valleys have walls.** Valley of Trials, Coldridge Valley, Red Cloud Mesa, Deathknell, Northshire and Shadowglen are walked in and out through their exits: the route, the arrow ("via the Valley of Trials exit"), the map lines and the minimap trail follow the road instead of crossing the mountains. Exits are learned as you walk through them. Quest givers beside the road out count as on the way (A Peon's Burden on the way to Sen'jin).
- **Town and field stay apart.** A quest hub's turn-ins are no longer merged with kill and collect work nearby, so the route doesn't send you back to town while you still have quests out in the field.
- **Pick-ups wait their turn.** While you have quests open, new quests only join the route when they're on the way. A quest whose work is where you're heading is picked up first, but only when that's clearly cheaper than coming back for it.
- **Sell junk only in passing:** a vendor stop is added only when a vendor is right by you or by a stop you're already going to.

**The arrow**
- For kill and collect quests, it leads to the nearest mobs you still need, named after that quest, not to a spot behind you.
- "You're here" now starts at 100 yards, and the arrow turns into an icon for what to do there: turn in, pick up, quest work, a service, or a check when you're done.

**Smaller things**
- Options: an **Opacity in combat** slider under "Fade windows in combat".
- The Hearth line shows just the location, plus a cooldown or a note only when there is one.

## 3.1.1
- **Clickable lines at the top of the main window:** click **Hearth** to use your Hearthstone, **Quest log** to open your quest log, and **Level** to open your character window. Each works through a secure game button you click (like an action bar or micro menu button), so Headway never uses an item or opens a window by itself. They step aside during combat.
- The dungeon chooser has a **Back** button when you opened it from the session picker.
- Dungeon reasons read "N quests you can pick up", and each starts with a capital letter in the chooser.

## 3.1.0
**Dungeon Run, a new route style**
- Route styles are now **Standard, Chill, Group and Dungeon Run**, in the title bar menu and in Options.
- Pick Dungeon Run and choose your dungeon from a short list: every dungeon in your range, best first, rated GOOD, MAYBE or IF INVITED, with a **Recommended** tag and the reasons (quests in your log, quests to pick up, gear, guildmates online).
- The route then leads you there: the dungeon's quests to pick up, in the shortest order, then the entrance. The entrance is pinned and an LFG line is ready to copy.
- Your questing route waits in the **Quest route** card. Its **Switch** button takes you back any time, and it comes back on its own once you've been inside and come back out, in the style you had before.
- Every dungeon in the Dungeons card has a **Start a Dungeon Run** line.

**Session picker**
- **Group questing** has its own card, and Dungeon Run opens the dungeon chooser.
- Longer descriptions no longer overlap the stats or spill out of their cards.

**Calmer dungeon advice**
- A good dungeon is an option, not a priority: it no longer appears under High priority, in the check-in's Priority lines or the minimap tooltip. The Dungeons card rates dungeons GOOD, MAYBE or IF INVITED.

**Smaller things**
- Alt-click the minimap button to show or hide the quest arrow.
- The Route card is now called **Quest route**.
- Card headers stay on one line; long titles and summaries end in "..." instead of wrapping.

## 3.0.1
- **Fixed a stutter when opening the map or quest log.** Headway now reads your quest log once per burst of updates instead of on every one, remembers Questie's quest data instead of looking it up again each time, and no longer reopens quest log headers you've collapsed while the log is open.
- Refreshes are lighter: your spellbook and spell reagents are read only when you learn something, and the work is spread more evenly across frames.
- **The route refreshes every few seconds again** while the window or tracker is open (5 seconds by default; set it from 3 to 15 in Options). It still updates right away when you make quest progress, gain XP or arrive somewhere, and holds off on timed refreshes while the world map is open.
- `/hw perf` shows how long refreshes and map drawing take, for bug reports.

## 3.0.0
**A new name: Headway**
- Quest Route is now **Headway**, since it does a lot more than plan routes. Open it with `/headway` or `/hw`. `/qr` still works, and your settings and progress carry over.

**Knows your class**
- **Talent suggestions for every class.** A panel beside your talent window shows the next pick from a leveling build made from several Forever guides (Icy Veins, Method, Mobalytics creators), plus what other guides take instead. Choose another build from the panel, or with `/hw talents`. You always spend the points yourself.
- **Training advice.** Open your class trainer once, and from then on Headway says what's worth training (new spells, and ranks of spells you actually cast) and what you can skip, with the cost. Shown beside the trainer, on the trainer stop, at level-up and in the check-in.
- **Class quests.** The ones that matter (Cat Form, your demons, stances, totems, poisons) move up the route, even from farther away, with a "Class:" badge. Optional ones are left off; add any of them from the new Class quests card.
- **Supplies.** A reminder when you're out of reagents for spells you know (Ankh, Rune of Teleportation, Soul Shards and more) or running low on ammo, in the check-in and when you reach a town.
- **Talent milestones.** The check-in shows big talents coming up on today's route, like Mortal Strike at 40.

**Smaller things**
- A What's new window the first time you log in after a big update (`/hw new` any time).
- The "Efficient" style is now **Standard**, marked Recommended in the session picker.
- Click the compass arrow to open the current quest in your quest log.

## 2.8.1
- New minimap button tooltip: the version number, your next stop and how to get there, today's route (stops, time, levels, where you'll ding), high-priority items, this session's progress, and the click actions laid out in two columns.

## 2.8.0
**Choose your session**
- At login, a session picker: efficient leveling, chill questing, a dungeon, or a short session (30/45/60 min). Each shows a live preview of stops, time, XP and levels.
- The dungeon choice pins the entrance and offers a ready-to-copy LFG line with your role (tank, healer or DPS) when your class has a choice.
- `/qr session` opens it any time. Switch it off in Options or with "Ask me at login".

**Feels like part of the game**
- Settings appear in Esc > Options > AddOns.
- Right-click a stop or quest for Pin, Show on map, Link in chat and Skip. Shift-click a quest to link it in chat.
- A bar under the quest log says what the route plans for the selected quest. Numbered stops on the world map show details on hover.
- The route pauses inside dungeons and battlegrounds. Quest Route hides for cutscenes, and the tracker and arrow step aside for the mailbox, auction house and bank.
- The game's own UI sounds on buttons, menus, cards and pins.
- A first-run tour (`/qr tour`) and a guide behind the ? in the title bar (`/qr help`).
- A Reload UI button in the title bar.

**Smoother and sturdier**
- Refreshes when something changes instead of on a timer, and spreads big refreshes across frames so a full quest log never stutters.
- A failed update keeps the last good plan on screen with a quiet note. `/qr errors` lists any problems.

**Fixes**
- Class greetings and the Class accent color now work.

## 2.7.0
- Login check-in: opens with a greeting (209 of them, by time of day, faction, class and how your character is doing; none of your last 15 repeat). High-priority items come first, and a Dungeons line lists the dungeons worth considering at your level. It's 30% larger and waits for Questie's dungeon data and GearScout's first scan (up to 30 s) so nothing's missing.
- Dropdown menus for Style and Time in the title bar, and for the choices in Options.
- Cards fold and unfold smoothly.
- Toasts follow the Window size setting.
- The clock is gone from the title bar.

## 2.6.0
**A full plan, start to finish**
- Turn-ins are planned ahead: each unfinished quest's turn-in goes on the route after its objectives, so the route, times and XP cover the whole trip.
- Hearth advice: when setting your hearth at an inn you pass would save real time, the route says where and how much.
- New flight paths within a short walk of a stop are flagged.
- "Use: [item]" on quests whose usable item is in your bags.
- The route time now includes the time hearthing saves.

**Feels better to play**
- Login check-in: a 60-second panel with the route, your next level, where you'll finish, rested XP, training, what's coming up (dungeons, gear), where the time goes, and tips. `/qr checkin` shows it again.
- The XP bar shows what the route will earn, and the Route card counts stops done this session.
- Toasts when you finish a stop or level up, a note of errands when you enter a town, and a session recap when you rest after a while. Toasts stay up 10-60 s, pause on hover, and have an X.
- Focus view: the next stop in full, later stops one line each (click to open).
- "You're here" checklist on the arrow and compact tracker when you reach a stop.
- Hints on NPC tooltips: "Quest Route: turn in 2 here (+3,150 xp) - stop 3".
- Windows fade back in combat. Gentle motion for rows, windows and the arrow.
- Route styles: Efficient, Chill (no long grinds or hard quests) and Group (elites on the route, dungeons favored).
- Accent colors: gold, class, blue, green, purple, teal.
- A "This session" card with XP, XP/hour, stops, turn-ins, time and your best stop.
- Middle-click the minimap button (or `/qr lines`) to switch the map lines on or off.
- Options are laid out in two columns.

## 2.5.1
- The arrow follows the first leg of the trip. When the plan flies, it points to the flight master ("then fly to Ratchet") and says "Talk to the flight master" when you're there. When the plan hearths, it says "Use your Hearthstone". After you land or hearth, it points to the stop.

## 2.5.0
**Works with GearScout**
- When GearScout (1.0+) is installed, its per-spec item scores replace Quest Route's own gear checks. Quests whose rewards are real upgrades rank higher and show how much better they are.
- Dungeons list how many slots have upgrades for you and which bosses drop them. Upgrades already in your bags show under High priority.
- Turn it off in Options ("Use GearScout for gear"). Without GearScout nothing changes.

**New**
- Skip a stop: right-click any stop to drop it for this session. A row in the route brings skipped stops back.
- Level-up marker: "Level 19 around here" on the stop where you'll level. If that level brings new spells and a trainer is close, a trainer stop is added right after it.
- Hover a stop to see when you'll get there, how, time spent there, XP, XP per minute and what's there.

**Fixes**
- Dungeon advice says "too easy now" (not "too high") for dungeons you've moved past.
- A long grind that's on your route isn't also suggested for abandoning unless your log is nearly full.
- Stops reached by flight or hearth show "fly, ~2 min" instead of a walking distance.

## 2.4.0
**New look**
- Dark, flat window with a thin gold border and a title bar holding the logo and icon buttons (refresh, compact, copy for Claude, characters, options, close).
- Sections are foldable cards that remember whether you left them open. Warnings open themselves.
- Route stops have numbered badges (next stop in gold) with distance and a pin on the right. The route shows 3 stops and folds the rest behind "N more stops".
- Icons for turn-ins, pick-ups, hearth, flights, trainer, repair, vendor and AH, plus thin progress bars on objectives and an XP bar with rested XP.
- The compact tracker is now a small "Next stop" card.
- New options: Window size (70-160%) and Window opacity.

**Smarter routes**
- Walking between zones follows the real passes, lifts and bridges (no more straight lines over mountains), and learns each crossing as you walk through it.
- Flights compare the nearest few flight masters at each end (for example, Sun Rock Retreat for Desolace instead of Thunder Bluff).
- When the route hearths, stops in your hearth city join the route instead of sitting in "out of the way".
- Time budget: a Time button in the title bar keeps the stops with the most XP per minute that fit in 30-120 minutes.
- Zone advice: tells you when a zone is running dry and which zone to head to next. Skips cities and the other faction's zones.
- Quest chains: quests that lead to valuable follow-ups rank higher and show "Leads to:".
- Learned quest locations: Quest Route remembers where you progress and turn in quests that Questie has no location for. `/qr mark` saves a spot for the selected quest.

**Fixes**
- The Abandon card warns when the route's pick-ups won't fit in your quest log and names the stop where it fills up.
- Quests for the other faction, race or class no longer show up (for example, Westfall for a Troll).

## 2.3.0
- New: your route is drawn on the world map: numbered stops joined in order, walking legs in gold, flights dashed in blue, and an H where your hearth lands. Works with Blizzard's map and with OpenMap.
- New: a dotted gold trail on the minimap leads to your next stops (works with rotating minimaps).
- Toggle both in Options, or with `/qr maproute` and `/qr trail`.

## 2.2.2
- First release on CurseForge. No gameplay changes.

## 2.2.1
- Gear advice now allows for level: below 10 starter gear is never a priority, and slots that stay empty early (back, head, shoulder, neck, rings) don't count until items for them show up.
- No more long auction house detours: an AH stop is added only when one is within about 6 minutes on foot, or your hearth goes straight to one.

## 2.2.0
- New: compass arrow at the top of the screen pointing to your next stop (or your pin), with distance. Shift-drag to move; `/qr arrow` or Options to toggle; keybinding available.

## 2.1.0
- New characters get a class trainer reminder at level 2.
- Escape no longer closes the main window.
- Quest clicks now make sure the quest's details actually show on the map-integrated quest log. New `/qr clickdebug`.
- Pick-up suggestions skip PvP and battleground quests (option).
- HIGH PRIORITY banner at the top of the window.
- Walking distances go through capital-city gates and elevators, learned as you play.
- The hearth is planned across the whole route and can be used more than once.
- Dungeon guildmate counts name who they count and exclude you and mobile-app members.

## 2.0.0
- Pick-up quests, real XP and pace, alts window, quest reward upgrades, trainer/repair/vendor stops, party sync, auto-advancing pins, keybindings, options window with a color-blind palette.

## 1.x
- Route planning, travel advice (walk/fly/hearth), gear verdict, Copy for Claude, map pins, compact tracker, dungeon analysis, minimap button, resizable window, abandon suggestions.
