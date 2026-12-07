# v12 - sharper art, 1920x1080, bigger infantry, rice field sprites

* **Pixelation fix**: every picture loaded from disk (sprites, tiles, flags, effects) now gets mipmaps + alpha-edge fixing
  (`SpriteLib.mip_texture`), unit sprites use trilinear/anisotropic filtering, and the project default canvas filter is
  "Linear Mipmap". High-resolution art shrunk to unit size is now smooth instead of jagged.
* **Window**: default window is 1920 x 1080 (`window_width/height_override`); the UI layout still designs against 1280 x 720
  and scales up, so nothing moves. Change the two override values in project.godot for another size.
* **Infantry**: `data/settings.json` -> `infantry_scale` (1.6) enlarges soldiers on screen only (hit radius unchanged);
  `zoom_max` raised to 6.0 (`Battle.ZOOM_MAX` too) so you can zoom in much closer.
* **Rice fields**: drop `rice_field.png` (and `rice_field_2.png` ... `_9`) into `user://tiles/`; each field is covered by one
  picture, rotated with the field. Listed in Asset Manager > Map tiles. `<map>_rice_field.png` for a single map.
- v12b: trees block infantry, heli z 28 vs planes 31, structure overlap + shadows

## Army-exclusive units (v12c)
* A faction file can now have a `"units"` block: complete units that exist only for that army, with their own id, dock card
  and sprite (`"from": "<slot>"` is only a copy-this-first template). See `data/factions/us_army.json` -> `f15e_strike_eagle`.
* The US no longer has the generic `light_bomber` slot (banned); the F-15E Strike Eagle is its own unit instead.
* v12d: buildings have no shadow at all (units and aircraft keep theirs).
* v12e: pointing-hand cursor on all buttons (autoload UiFeel), dock cards fire on mouse-down, hover state refreshed after the dock rebuilds.

## v12f - HUD laid out for the real 1920 x 1080 canvas
* The battle scene now renders on a native 1920 x 1080 canvas (menus / briefing / editors keep the 1280 x 720 design size).
  The HUD panels, authored at 1280 x 720, are moved to their corner or edge (`Hud._layout_for_canvas`), so nothing is
  crammed into the top-left or cut off. The top bar spans the full width; the 3x speed button no longer pokes out.
* New top-bar readouts in the freed space: Kills, Lost, frame rate.
* `default_zoom` 1.7 (the bigger canvas shows more of the battlefield; zoom in/out as before).
* v12g: window size is now the project size (1920 x 1080, no window_*_override, which offset the mouse); menus / briefing / map editor set their own 1280 x 720 content size.
