# Walking grid (TerrainData.lua)

`QuestRoute/TerrainData.lua` is generated from the game's own terrain. Rebuild it only when the
game's terrain changes (a new client with map changes) or the rules below change.

## 1. Export the terrain (Windows, about 30 minutes)

In wow.export, on the WoW Forever install:
- Settings, off: Export WMO, WMO Sets, M2, Foliage, G-Objects, Textures, Texture Alpha.
- Settings, on: Liquids, Include Holes.
- Maps tab: pick **Azeroth** (Eastern Kingdoms), select every tile (Ctrl+A), **Export Raw**. Same for
  **Kalimdor**.

Only the root tiles are used (`azeroth_X_Y.adt`, `kalimdor_X_Y.adt`), not `_lod`, `_obj` or `_tex`.

## 2. Build

```
python3 build.py kalimdor <folder with kalimdor_*.adt> /tmp/terrain/kalimdor.npz
python3 build.py azeroth  <folder with azeroth_*.adt>  /tmp/terrain/azeroth.npz
python3 walk.py kalimdor 8      # reads/writes /tmp/terrain/
python3 walk.py azeroth 8
python3 encode.py /tmp/terrain ../../QuestRoute/TerrainData.lua
```

Needs numpy (and Pillow if you want to draw the grid). `walk.py` holds the rules: 50° steepest
walkable slope, 1.5 yd of water before you swim, lava and slime blocked, 33-yard cells.

## What the grid can't see

Buildings, bridges, tunnels and lifts are game objects, not terrain: Thandol Span, the Great Lift,
Thunder Bluff's lifts, the tunnel from Dun Morogh to Loch Modan, city interiors. Where the grid has
no route, or only a much longer one, Headway keeps its zone-connection estimate (`Terrain.lua`,
`QR.terrain.suspect`).
