# WW3 - How to create and draw a map

A battlefield is a **grid of tiles**. One tile = 16 x 16 game pixels, the whole map is **400 x 133 tiles**
(6400 x 2128 px; the playable field is the middle 93 rows, the rows above and below are sea).
Everything reads the same grid - the drawing, the water, the minimap and the collision - so **what you see is what blocks you**.

## 1. The tiles

| tile | char | PNG colour | what it does |
|---|---|---|---|
| Grass | `.` | `#334C1F` | open ground |
| Dirt | `,` | `#6E5733` | open ground (looks like churned earth) |
| Forest | `T` | `#0D3312` | **vehicles cannot enter.** Soldiers walk through at 55 % speed |
| Rocks | `^` | `#73736B` | **nothing can enter** (cliffs, mountains) |
| Shallows | `~` | `#42858A` | ford: everybody can wade it slowly, boats can sail it |
| River | `=` | `#245991` | soldiers wade it, vehicles need a bridge, small ships sail it |
| Deep water | `#` | `#0A214F` | ships only (the sea) |
| Road | overlay `r` | `#948566` | faster travel, convoys route along roads |
| Bridge | overlay `b` | `#9E6B33` | sits on a water tile, lets vehicles cross |

Painting a road across water turns it into a bridge automatically. Roads clear forest/rocks under them.
Tune forest speed or make forests impassable to soldiers too in `data/logistics.json` -> `"tiles"`.

## 2. Way A - the in-game editor (easiest)

Main menu -> **MAP EDITOR**.

1. Pick a map in the drop-down (any bundled map is a good starting point) or start from one and *save under a new id*.
2. Pick a tile on the left, paint with the **left mouse button**. Right mouse drag or WASD = pan, wheel = zoom.
3. Tools: **B** brush (1/3/5/9 tiles), **R** rectangle, **F** flood fill, **I** pick the tile under the cursor.
4. **M** = mirror: everything you paint is copied point-symmetrically to the other side so both armies get a fair map.
5. **Ctrl+Z / Ctrl+Y** undo / redo. **G** grid. The yellow frame is the playfield, red squares are the army buildings,
   cyan circles the capture zones, gold circles the HQs - keep them free of trees and water.
6. **P** shows the *real* terrain (trees, water shader, roads) exactly like in battle. Press P again to continue editing.
7. Type a map id (e.g. `my_map`) and press **SAVE MAP**. It is written to
   `user://data/maps/my_map.json` and appears in the pre-match map list. Saving with an existing id (e.g. `dnieper`)
   replaces the bundled map for you; delete the file to get the original back. **OPEN MAP FOLDER** shows where it is.

## 3. Way B - draw it in an image editor (Aseprite, GIMP, Krita, Photoshop, even Paint)

1. In the editor press **EXPORT PNG** (writes `user://maps/<id>.png`), or run `python3 tools/map_png.py blank mymap.png`
   for a template with sea and land already laid out.
2. Open the 400 x 133 image, set the zoom to 800 %+, and paint with the **pencil tool, no anti-aliasing, no smoothing**,
   using exactly the colours from the table above. 1 pixel = 1 tile. Keep the picture 400 x 133.
3. Bring it in:
   * in the editor: save over `user://maps/<id>.png`, then **IMPORT PNG** (colours are matched to the nearest tile colour), or
   * from the command line:
     `python3 tools/map_png.py from-png mymap.png data/maps/mymap.json --base data/maps/steppe.json --name "My Map"`
     (`--base` copies army buildings, capture zones and biome from an existing map.)

## 4. Way C - edit the text grid by hand

A map file `data/maps/<id>.json` can contain

```json
"grid": {
  "terrain": [ "....T,,~~===...", "... 133 strings, 400 characters each ..." ],
  "overlay": [ "......rrrr......", "... same size: . nothing, r road, b bridge ..." ]
}
```

Row 0 is the northernmost row (y = -560 px), the middle row 66 is the centre line. Rows that are missing count as grass.
Use a monospace editor with a 400-column ruler; the char table is in section 1.

## 5. Everything that is not terrain (army buildings, capture zones, look)

These stay in the map json next to the grid:

* `country` - list of `[building_id, x, y]` for the left army (mirrored automatically for the right army), in game pixels.
  Pixel -> tile: `tile_x = x / 16`, `tile_y = (y + 560) / 16`.
* `sectors` - capture zones `{id, name, x, y, r, income}`.
* `biome` - ground/water/tree colours and `tree_style` (`round` / `pine`), `grade` colour grading. See ASSET_GUIDE.md section 4.
* `name`, `desc`, `seed`.

The old procedural keys `waterways`, `bridges`, `roads`, `forests` are ignored once a map has a `grid`.

## 6. Using your own art ("assets")

The tile *rules* come from the grid; the tile *pictures* can be replaced without code. Drop PNGs in `user://tiles/`
(or `res://assets/tiles/`), press F10 in battle:

| file | used for |
|---|---|
| `ground.png` | grass land (seamless, repeats) |
| `water_shallow.png`, `water_deep.png`, `river.png` | surface colour of the water; the shader still animates waves, glints and foam on top |
| `road.png` | road tiles |
| `tree.png` | one tree (drawn twice per forest tile, centred, transparent) |
| `rock.png` | one boulder (drawn twice per rock tile) |
| `bridge.png` | bridges |

Prefix with the map id (`my_map_ground.png`) to re-skin only that map. Optional `tiles.json` sets the repeat size:
`{"ground": {"scale": 2.0}}`. Water shader and colours: `biome.water` in the map json and `scripts/water_surface.gd`.

## 7. Making a good map

* Keep a clear lane to the capture zones: vehicles cannot drive through forest, so leave gaps (or roads) a few tiles wide.
  Gaps of 2 tiles or less are treated as closed by vehicles (they keep a safe distance from trees and buildings).
* Give vehicles at least one crossing per river: a bridge or a ford (shallows).
* Rivers 3-5 tiles wide look best; for small boats use shallows, destroyers need river, big ships deep water.
* Use forests and rocks as flanking walls, rivers as defensive lines, roads to create fast attack routes.
* Test: save, start a skirmish on the map, press F10 after edits.
