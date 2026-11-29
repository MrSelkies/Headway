# Changelog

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
