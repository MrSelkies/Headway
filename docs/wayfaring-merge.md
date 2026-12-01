# Merging Wayfaring into Headway

Wayfaring (by Remedyxz) tracks the subzones still needed for the Explorer Legacy point and routes to
them. It's being merged into Headway, which already has much of it. This is what's left, so the two
addons become one and Wayfaring's users lose nothing.

## Already in Headway

| Wayfaring | Headway |
|---|---|
| Reads Explore achievement progress | `Legacy.lua`: `QR.LegacyData()` (Explorer, Spelunker, class points) |
| Subzone positions (community map, estimates, overlay centres) | Bundled in `LegacyData.lua`; OpenMap's game-generated spots (`MapData.lua`) take priority |
| Learns positions in game | `Legacy.lua`: spots you walk into (`QuestRouteDB.subzoneSeen`) come first |
| Route to a subzone (towns, flights) | Explore route style: the shortest way through all of a zone's subzones, on the real flight network |
| Arrow and map pin | Headway's arrow, map lines and pins |
| Walking speed setting | `QR.TravelSpeed(level)` (riding at 40 and 60) |

## Still to do

1. **A list of every missing subzone** (Wayfaring's main window): by continent and zone, with counts,
   click a subzone to pin it or route to it. In Headway this fits as a "Subzones" view from the Legacy
   card or the Explore zone chooser (`Session.lua`). *Suggested owner: Remedyxz.*
2. **Group sharing** (Wayfaring's addon messages): party members see who still needs which subzones,
   and learned subzone spots are shared. Headway's `Party.lua` already syncs quest progress over addon
   messages; extend it rather than adding a second channel. *Suggested owner: Remedyxz.*
3. **Bring over Wayfaring's saved spots**: if `WayfaringDB.locs` exists (spots learned from 3+ visits),
   copy them into `QuestRouteDB.subzoneSeen` once, on first load.
4. **Boats and zeppelins**: OpenMap's data has every dock and sailing route. Use them so the Explore
   route (and the questing route's "Other continent" stops) can cross the sea. *Suggested owner: Claude/Sam.*
5. **Retire Wayfaring**: a last Wayfaring release whose window says it's now part of Headway (with a
   link), and that steps aside when Headway is loaded so the two don't both draw arrows.

## Also in progress

**Walkable terrain** (Claude/Sam): a walking grid built from the game's own terrain (exported with
wow.export), so routes and the arrow go around mountains and steep ground. Separate from the merge;
touches `Core.lua` (distances) and `Travel.lua`.
