# v13 - nation builder, separate units, display fix

## Nation builder (new)
* Main menu -> **NATION BUILDER** (also a button on the briefing screen). Tick exactly which units / defenses / missiles a
  nation may build - from every army - rename or re-balance any item (cost, HP, damage, speed), set name, motto, tag,
  flag (pattern / colours / emblem), income, start cash, AI style and free starting forces.
* Saved as `user://nations/<id>.json`; it appears in the briefing next to the historic armies (marked `*`) and can be your
  army or the enemy's. "Random" enemy still picks only historic armies. Code: `scripts/nation_builder.gd`,
  `GameData.new_nation / save_nation / nation_to_faction`.

## Separate units (no more generic slots)
* Every army now owns complete units: `b2a_spirit`, `b1b_lancer`, `b52h_stratofortress`, `m1a2_sepv3_abrams` ...
  in `data/units/<army>.json` (~500 units). They are NOT "bomber / stealth_bomber" slots with a different name.
* Units an army never customised (supply truck, UAVs ...) stay shared. Generic slots stay for the "Generic Army".
* `archetype` in a unit is only a behaviour template (abilities, set-up time); `replaces` hides the generic slot for that army.
* Art: a unit looks for `<unit_id>.png` first, then falls back to the picture the old slot used (`sprite_alias`), so existing art
  keeps working. Same fallback for fire_/die_/deploy_ sounds. Old saves are mapped to the new ids automatically.
* `tools/separate_units.py` did the conversion (already run). Python roster generators in `tools/rosters` are now legacy.

## Replaceable sprites
* New: `airdrop_canopy`, `airdrop_trooper`, `airdrop_crate`, `airdrop_shadow` (parachutes) and `smoke_cloud`.
  Drop PNGs in the sprites folder or use Asset Manager > Sprites. Without a file the old drawn version is used.

## 1920 x 1080 hover / click fix
* The game used to switch the window's content size between 1280x720 (menus) and 1920x1080 (battle) while running, which
  left the hover / click areas out of step. Now ONE fixed 1280x720 canvas is scaled by the engine (aspect keep) and nothing
  changes it at runtime. The window opens 1920x1080 on a big enough desktop; **F11 / Alt+Enter** = full screen.
* Battle HUD is back on its 1280x720 layout; Kills / Lost / FPS moved to a slim strip under the top bar. `default_zoom` 1.15
  shows the same battlefield area as before.

## Unit creator (new)
* Main menu / Nation Builder -> **UNIT CREATOR**: pick any unit as a template (it supplies flight, drive, weapon details), edit
  name, category, role, projectile, all stats, targets, required buildings, picture id - or every key in the JSON box.
* Saved to `user://data/units/my_units.json`; the picture is `<unit id>.png` (falls back to the template's art). Custom units
  show under "Custom" in the Nation Builder and are only available to nations that tick them.
