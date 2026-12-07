#!/usr/bin/env python3
"""Turns the old "generic slot + per-army override" unit system into fully separate units.

Before:  slot `stealth_bomber` (generic) + each army's `roster["stealth_bomber"]` override
         (so the US "B-2A Spirit" was really the `stealth_bomber` slot wearing another name).
After:   every army owns its own complete unit entry, e.g. `b2a_spirit` in data/units/us_army.json,
         with its own id, name, stats, sprite id and card. Nothing is classified by a shared slot any more.

What it does for every faction file in data/factions/*.json (skipped when already done):
  * for each unit slot the army customised (roster entry or `names` entry, not banned) it writes a
    complete unit to data/units/<army>.json   (id = slug of the real name, `exclusive` = army,
    `archetype` = old slot id, kept only as a behaviour template, `sprite_alias` = the art it used before)
  * units without any army-specific entry stay shared generic units (supply truck, UAV ...)
  * removes the migrated unit entries from `roster` / `names` (structures + missiles keep theirs; bans stay)
  * rewrites strategy `setup` lists and `id:` mods to the new ids, and `cargo` / `spawns` lists of the new units
Run from the project root:  python3 tools/separate_units.py
"""
import glob
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHORT = {"wehrmacht": "de", "red_army": "su", "ija": "jp", "british_army": "uk", "us_army": "us",
         "french_army": "fr", "italian_army": "it", "russian_gf": "ru"}


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def save(path, data):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
        f.write("\n")


def slug(name):
    s = name.lower()
    s = s.replace("&", " and ")
    s = re.sub(r"(?<=[a-z0-9])-(?=[a-z0-9])", "", s)      # "B-2A" -> "b2a", "Su-34" -> "su34"
    s = re.sub(r"[^a-z0-9]+", "_", s).strip("_")
    return s or "unit"


def remap_list(lst, mapping):
    return [mapping.get(x, x) if isinstance(x, str) else x for x in lst]


def main():
    slots = {}
    for p in sorted(glob.glob(os.path.join(ROOT, "data/units/*.json"))):
        base = os.path.basename(p)[:-5]
        if base in SHORT:           # an already generated army file
            continue
        for k, v in load(p).items():
            v["_file"] = base
            slots[k] = v
    used_ids = set(slots)
    done_any = False
    for fp in sorted(glob.glob(os.path.join(ROOT, "data/factions/*.json"))):
        fid = os.path.basename(fp)[:-5]
        fac = load(fp)
        if fac.get("separated"):
            print(fid, "already separated, skipped")
            continue
        roster = fac.get("roster", {})
        names = fac.get("names", {})
        ban = fac.get("ban", [])
        out_units = {}
        mapping = {}                    # old slot id -> new unit id (for this army)
        for sid, base in slots.items():
            if sid in ban:
                continue
            if sid not in roster and sid not in names:
                continue
            d = json.loads(json.dumps({k: v for k, v in base.items() if k != "_file"}))
            old_sprite = str(base.get("sprite", sid))
            if sid in roster:
                for k, v in roster[sid].items():
                    d[k] = v
                    if k == "sprite":
                        old_sprite = str(v)
            else:
                d["name"] = names[sid]
            nm = str(d.get("name", sid))
            uid = slug(nm)
            if uid in used_ids:
                uid = "%s_%s" % (uid, SHORT.get(fid, fid[:2]))
            n = 2
            while uid in used_ids:
                uid = "%s_%s%d" % (slug(nm), SHORT.get(fid, fid[:2]), n)
                n += 1
            used_ids.add(uid)
            d["archetype"] = sid            # behaviour template only (abilities / movement defaults)
            d["replaces"] = sid             # this army no longer sees the generic slot
            d["exclusive"] = fid
            d["sprite_alias"] = old_sprite
            d.pop("sprite", None)
            mapping[sid] = uid
            out_units[uid] = d
        # cargo / spawns lists point at other units: use this army's own version when it has one
        for uid, d in out_units.items():
            for key in ("cargo", "spawns"):
                if isinstance(d.get(key), list):
                    d[key] = remap_list(d[key], mapping)
        # strategies
        for sname, strat in fac.get("strategies", {}).items():
            for entry in strat.get("setup", []):
                if entry and entry[0] == "unit" and entry[1] in mapping:
                    entry[1] = mapping[entry[1]]
            for m in strat.get("mods", []):
                mt = m.get("match", "")
                if mt.startswith("id:") and mt[3:] in mapping:
                    m["match"] = "id:" + mapping[mt[3:]]
        for m in fac.get("mods", []):
            mt = m.get("match", "")
            if mt.startswith("id:") and mt[3:] in mapping:
                m["match"] = "id:" + mapping[mt[3:]]
        # clean the faction file
        for sid in mapping:
            roster.pop(sid, None)
            names.pop(sid, None)
        fac["ban"] = ban                                      # banned slots stay banned (those units were never migrated)
        fac["roster"] = roster
        fac["names"] = names
        fac["separated"] = True
        # exclusive units declared inside the faction file stay where they are, but get an archetype
        for uid, d in fac.get("units", {}).items():
            if "archetype" not in d and d.get("from"):
                d["archetype"] = d["from"]
        save(os.path.join(ROOT, "data/units/%s.json" % fid), out_units)
        save(fp, fac)
        print("%-14s -> %3d separate units" % (fid, len(out_units)))
        done_any = True
    if not done_any:
        print("nothing to do")


if __name__ == "__main__":
    main()
