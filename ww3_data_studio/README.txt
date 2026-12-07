WW3 Data Studio
===============
1. Open index.html in a browser (needs internet: it loads JSZip from cdnjs).
2. Load data: "Load ww3.zip", "Load JSON files" (select several, or drop them), or "Load folder / sprites".
3. Sprites are read from assets/sprites/<id>.png (flags from assets/flags/<id>.png), never from data/.
   "Load folder / sprites": pick your project folder, assets folder or just assets/sprites (nothing is marked changed).
4. Paste JSON: Units tab -> "Paste JSON" box (one unit, a map of units, or a roster/units block;
   merge into the selected unit, replace it, or add as new). Nations tab -> "Paste nation JSON".
5. Edit, then Check tab, then export "Patch zip" (changed files + new images) or "Full zip".
Then run: python3 tools/check_data.py
Changes live in the page only - export before closing it.
