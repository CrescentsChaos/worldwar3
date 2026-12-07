# v11 - smarter movement, real collision, real water, tile maps

## Movement (combatant.gd)
* **No more circling.** Wheeled vehicles that are closer to their aim point than their turning circle now swing round
  almost on the spot instead of orbiting it. Waypoint tolerance grows with the vehicle's turning circle and waypoints
  that were already passed are skipped. A watchdog gives up any chase that turns more than 450 degrees without getting closer.
* **Vehicles treat touching the target as arrived**: no more driving circles around a building they cannot get inside.
* **No more getting stuck on buildings**: buildings are obstacles for vehicle path planning (map_grid.gd `block_circle`),
  so convoys route around them. A jammed vehicle backs off and re-plans (alternating sides).

## Trees and rocks
* Forest and rock tiles block vehicles (body is probed, not just the centre) and path planning goes around them.
  Soldiers walk through forests at 55 % speed (data/logistics.json -> tiles). Rocks stop everyone.
* Trees are drawn from the forest tiles, so every drawn forest is a real obstacle. Amphibious vehicles use their own path level (6).

## Water (water_surface.gd)
* Rivers, lakes and the sea are one shader surface built from the tile grid: curved irregular coastlines, depth colour,
  moving swells with sun glints, caustics in shallows, foam rolling up the shore, wet sand on the bank.
  Custom `water_*` / `river` tiles still work as the surface colour.

## Tile maps (map_grid.gd, map_editor.gd)
* The battlefield is a 400 x 133 tile grid shared by drawing, collision, minimap and pathfinding.
* New in-game **MAP EDITOR** (brush / rectangle / fill / pick / mirror / undo / real-terrain preview / PNG import & export).
* `tools/map_png.py` converts maps to and from PNG. See **MAP_GUIDE.md**.
* Old maps keep working unchanged (the grid is derived from their rivers, roads and bridges); open one in the editor and save to get a tile map.
