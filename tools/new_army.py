#!/usr/bin/env python3
"""Scaffold a new nation / army so it shows up in the prematch screen (and as a random AI opponent).

    python3 tools/new_army.py poland "Polish Army" --from us_army --era "Modern (2020s)"

Creates data/factions/poland.json as a copy of the base army (default us_army): same roster rows, strategies and perks,
renamed. Sprites keep pointing at the base army's art (so nothing is missing), edit the file afterwards:
rename units, change stats, add perks / bans, replace `sprite` ids when you have your own art.
Then run  python3 tools/check_data.py  to validate. Full walkthrough: MODDING_GUIDE.md
"""
import argparse, json, os, re, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
FAC = os.path.join(ROOT, "data", "factions")

ap = argparse.ArgumentParser()
ap.add_argument("id", help="file / id of the army, lowercase letters, digits and _ (e.g. poland)")
ap.add_argument("name", help="display name (e.g. 'Polish Army')")
ap.add_argument("--from", dest="base", default="us_army", help="army to copy (default us_army)")
ap.add_argument("--era", default="Modern (2020s)")
ap.add_argument("--tagline", default="Describe your army in one line.")
a = ap.parse_args()
if not re.fullmatch(r"[a-z][a-z0-9_]*", a.id):
    sys.exit("id must be lowercase letters, digits and _")
dst = os.path.join(FAC, a.id + ".json")
src = os.path.join(FAC, a.base + ".json")
if os.path.exists(dst):
    sys.exit(dst + " already exists")
if not os.path.exists(src):
    sys.exit("base army not found: " + src)
d = json.load(open(src, encoding="utf-8"))
d["name"] = a.name
d["era"] = a.era
d["tagline"] = a.tagline
d["desc"] = "Write a short description of %s here: doctrine, strengths, weaknesses." % a.name
for k, strat in d.get("strategies", {}).items():
    strat["desc"] = strat.get("desc", "")
json.dump(d, open(dst, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
open(dst, "a").write("\n")
print("created", dst)
print("next: edit it, drop art in assets/sprites/%s_<slot>.png (optional), run tools/check_data.py" % a.id)
