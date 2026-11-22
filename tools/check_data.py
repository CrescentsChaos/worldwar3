#!/usr/bin/env python3
"""Validates the game data after you add / edit nations, units, weapons or maps.  python3 tools/check_data.py
Prints ERROR lines (the game would misbehave) and WARN lines (probably a mistake). Exit code 1 if there are errors."""
import json, os, sys, glob
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
D = os.path.join(ROOT, "data")
err, warn = [], []

def load(p):
    try:
        return json.load(open(p, encoding="utf-8"))
    except Exception as e:
        err.append("%s: invalid JSON (%s)" % (os.path.relpath(p, ROOT), e)); return {}

def merged(sub):
    out = {}
    for p in sorted(glob.glob(os.path.join(D, sub, "*.json"))):
        out.update(load(p))
    return out

units, structs = merged("units"), merged("structures")
strategic = load(os.path.join(D, "strategic.json"))
national = load(os.path.join(D, "national.json"))
weapons = load(os.path.join(D, "weapons.json"))
projs = load(os.path.join(D, "projectiles.json"))
tabs = [t["id"] for t in load(os.path.join(D, "settings.json")).get("tabs", [])]
slots = {}
for g, kind in ((units, "unit"), (structs, "structure"), (strategic, "strategic")):
    for k, v in g.items():
        slots[k] = (kind, v)
caps = set(load(os.path.join(D, "settings.json")).get("capabilities", {}).keys())
sprite_dir = os.path.join(ROOT, "assets", "sprites")
have_art = os.path.isdir(sprite_dir)

for k, u in units.items():
    t = u.get("tab", "")
    if t not in tabs and t != "hidden":
        err.append("unit %s: tab '%s' is not in settings.json tabs" % (k, t))
    if u.get("proj") and u["proj"] not in projs:
        err.append("unit %s: unknown projectile '%s'" % (k, u["proj"]))
    w = u.get("weapon")
    if w and w not in weapons:
        err.append("unit %s: unknown weapon '%s' (data/weapons.json)" % (k, w))
    for c in u.get("cargo", []):
        if c not in units:
            err.append("unit %s: cargo '%s' is not a unit" % (k, c))
    if len(u.get("cargo", [])) > int(u.get("seats", 0)) and u.get("cargo"):
        warn.append("unit %s: more cargo than seats" % k)
    r = u.get("requires")
    for q in ([r] if isinstance(r, str) else (r or [])):
        if q not in caps and q not in ("barracks", "factory", "airbase", "port", "tech", "radar", "power", "silo"):
            warn.append("unit %s: requires '%s' which no building is known to provide" % (k, q))
    if u.get("seats") and u.get("role") not in ("transport", "light", "armor", "air", "ship", "infantry", None) and False:
        pass
for k, w in weapons.items():
    for f in ("dmg", "rng", "cd", "ammo"):
        if f not in w:
            err.append("weapon %s: missing '%s'" % (k, f))
    if w.get("proj") and w["proj"] not in projs:
        err.append("weapon %s: unknown projectile '%s'" % (k, w["proj"]))
for p in sorted(glob.glob(os.path.join(D, "factions", "*.json"))):
    fid = os.path.basename(p)[:-5]
    f = load(p)
    for need in ("name", "strategies"):
        if need not in f:
            err.append("army %s: missing '%s'" % (fid, need))
    for sec in ("roster", "names"):
        for k in f.get(sec, {}):
            if k not in slots:
                err.append("army %s: %s entry '%s' is not a unit / structure / missile slot" % (fid, sec, k))
    for k in f.get("ban", []):
        if k not in slots:
            err.append("army %s: ban '%s' is not a slot" % (fid, k))
    for m in f.get("mods", []):
        if not str(m.get("match", "all")).split(":")[0] in ("all", "kind", "tab", "role", "id"):
            err.append("army %s: bad mod match '%s'" % (fid, m.get("match")))
    for sid, s in f.get("strategies", {}).items():
        for row in s.get("setup", []):
            if len(row) != 5 or row[1] not in slots:
                err.append("army %s / strategy %s: bad setup row %s (need [kind, slot, x, y, count])" % (fid, sid, row))
    for k, row in f.get("roster", {}).items():
        sp = row.get("sprite")
        if sp and have_art and not os.path.exists(os.path.join(sprite_dir, sp + ".png")):
            warn.append("army %s: sprite %s.png not found (placeholder will be used)" % (fid, sp))
        if row.get("weapon") and row["weapon"] not in weapons:
            err.append("army %s: roster %s uses unknown weapon '%s'" % (fid, k, row["weapon"]))
        for c in row.get("cargo", []):
            if c not in units:
                err.append("army %s: roster %s cargo '%s' is not a unit" % (fid, k, c))
    if not f.get("roster") and not f.get("names"):
        warn.append("army %s has neither roster nor names: every unit will use the generic slot stats and names" % fid)
for e in err: print("ERROR", e)
for w in warn: print("WARN ", w)
print("%d errors, %d warnings" % (len(err), len(warn)))
sys.exit(1 if err else 0)
