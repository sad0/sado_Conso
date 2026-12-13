#!/usr/bin/env python3
"""gen_data.py -- builds sado_Conso_Data.lua from:
  - CraftersJournal Data/*.lua (Forever client DB2 via wago.tools): recipes, merchant prices
  - tools/catalog_spec.py, tools/presets_spec.py (curated, see doc/sado_Conso.md)
  - optionally the sado_ConsoProbe SavedVariables (live client): item use spells, existence

usage: python3 -I gen_data.py <CraftersJournal Data dir> <out.lua> [probe SavedVariables.lua]
Exits non-zero if a catalog or preset item is unknown, so a bad ID never ships.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from catalog_spec import CATALOG, SLOTS, DEFAULT_SLOT, SLOT_BY_ID, ALSO_SLOTS, TEXT_FR, QUEST_RECIPES, RECIPE_HOTFIXES, HOTFIX_SOURCE  # noqa: E402
from presets_spec import PRESETS, SPEC_PRESET, CLASS_ROLE_PRESET, BOOM, SPEEDRUN, LEGACY_BOOM, CLASS_SPECS  # noqa: E402

PROFS = ["Alchemy", "Cooking", "FirstAid", "Engineering", "Blacksmithing", "Enchanting",
         "Leatherworking", "Tailoring", "Mining"]


def lua_runtime():
    import lupa.lua51 as lupa51  # WoW runs Lua 5.1
    return lupa51.LuaRuntime(unpack_returned_tuples=True)


def to_py(lua, t):
    if lua.eval("type")(t) != "table":
        return t
    keys = list(t.keys())
    if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [to_py(lua, t[k]) for k in sorted(keys)]
    return {k: to_py(lua, v) for k, v in t.items()}


def load_cj(data_dir):
    lua = lua_runtime()
    ns = lua.eval("{}")
    loader = lua.eval("function(src, ns) local f, e = loadstring(src); if not f then error(e) end; f('CJ', ns) end")
    for name in PROFS + ["MatVendors"]:
        p = os.path.join(data_dir, name + ".lua")
        if os.path.exists(p):
            loader(open(p, encoding="utf-8").read(), ns)
    d = ns.Data
    out = {}
    for k in ["ItemNames", "VendorPrices"] + PROFS:
        if d[k] is not None:
            out[k] = to_py(lua, d[k])
    return out


def load_probe(path):
    """Returns {itemID: dict(name, spell, bind, tooltip)} from sado_ConsoProbe's dump."""
    if not path:
        return {}
    lua = lua_runtime()
    lua.execute(open(path, encoding="utf-8", errors="replace").read())
    db = lua.globals().sado_ConsoProbeDB
    items = {}
    if db is None or db.items is None:
        return items
    for _, line in db.items.items():
        f = str(line).split("|")
        if len(f) < 14:
            continue
        items[int(f[0])] = dict(name=f[1], quality=f[2], bind=f[6], spell=f[9], spellName=f[10],
                                ah=f[11], age=f[12], tooltip="|".join(f[13:]))
    return items


def recipes_by_output(cj):
    by = {}
    for prof in PROFS:
        for sid, r in (cj.get(prof, {}).get("recipes") or {}).items():
            o = r.get("out")
            if not o:
                continue
            cur = by.get(int(o[0]))
            cand = dict(s=int(sid), p=prof, n=int(o[1]), r=[(int(a), int(b)) for a, b in r["r"]],
                        bop=bool(r.get("bop")))
            if cur is None or (cur["bop"] and not cand["bop"]):
                by[int(o[0])] = cand
    return by


def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    cj = load_cj(sys.argv[1])
    probe = load_probe(sys.argv[3] if len(sys.argv) > 3 else None)
    names = {str(k): v for k, v in cj["ItemNames"].items()}
    byout = recipes_by_output(cj)
    errors = []
    warnings = []

    catalog = {}
    for c in CATALOG:
        iid = c["id"]
        if iid in catalog:
            errors.append(f"duplicate catalog id {iid}")
        known = str(iid) in names or iid in probe
        if not known:
            if c.get("src") and not probe:
                warnings.append(f"catalog item {iid} ({c['en']}, {c['src']}) not crafted: needs the probe to confirm")
            else:
                errors.append(f"catalog item {iid} ({c['en']}) unknown to the client data")
        if str(iid) in names and names[str(iid)] != c["en"]:
            errors.append(f"catalog item {iid}: name '{c['en']}' but client says '{names[str(iid)]}'")
        if probe and iid not in probe:
            errors.append(f"catalog item {iid} ({c['en']}) not found by the in-game probe")
        catalog[iid] = c

    for iid, q in QUEST_RECIPES.items():
        if iid not in catalog:
            errors.append(f"quest recipe {iid} not in catalog")
        if iid in byout:
            errors.append(f"quest recipe {iid} is also crafted")
    # recipe closure: every catalog item, then every crafted reagent, recursively
    recipes = {}
    todo = list(catalog)
    while todo:
        iid = todo.pop()
        if iid in recipes or iid not in byout:
            continue
        r = byout[iid]
        recipes[iid] = r
        for rid, _ in r["r"]:
            if rid not in recipes and rid in byout:
                todo.append(rid)

    # recipe hotfixes on top of the client data (see catalog_spec.RECIPE_HOTFIXES)
    hotfixed = 0
    for iid, changes in RECIPE_HOTFIXES.items():
        if iid not in recipes:
            errors.append(f"hotfix {iid}: no recipe in the client data")
            continue
        r = recipes[iid]
        qty = {a: b for a, b in r["r"]}
        order = [a for a, _ in r["r"]]
        done = all(qty.get(re, 0) == new for re, _, new in changes)
        if done:
            continue
        for re, old_q, new_q in changes:
            if qty.get(re, 0) != old_q:
                errors.append(f"hotfix {iid}: reagent {re} is {qty.get(re, 0)} in the client data, "
                              f"expected {old_q} (or {new_q} everywhere)")
                break
            if new_q == 0:
                qty.pop(re, None)
            else:
                if re not in qty:
                    order.append(re)
                qty[re] = new_q
        recipes[iid] = dict(r, r=[(a, qty[a]) for a in order if a in qty])
        hotfixed += 1

    for key, p in PRESETS.items():
        seen = set()
        for iid, _, _ in p["items"]:
            if iid not in catalog:
                errors.append(f"preset {key}: item {iid} not in catalog")
            if iid in seen:
                errors.append(f"preset {key}: item {iid} twice")
            seen.add(iid)
        if p.get("boom") not in (None, "melee", "ranged"):
            errors.append(f"preset {key}: boom must be melee or ranged")
    extra_sets = [("speedrun", SPEEDRUN)] + [(f"boom {k} {r}", BOOM[k][r]) for k in ("eng", "safe")
                                             for r in ("melee", "ranged")]
    for label, items in extra_sets:
        for iid, _, _ in items:
            if iid not in catalog:
                errors.append(f"{label}: item {iid} not in catalog")
    for k in ("melee", "ranged"):
        for iid, _, _ in BOOM["eng"][k]:
            if iid in catalog and not catalog[iid].get("eng"):
                errors.append(f"boom eng {k}: item {iid} not marked eng in the catalog")
        for iid, _, _ in BOOM["safe"][k]:
            if catalog.get(iid, {}).get("eng"):
                errors.append(f"boom safe {k}: item {iid} needs Engineering")
    for cls, specs in CLASS_SPECS.items():
        if cls not in CLASS_ROLE_PRESET:
            errors.append(f"CLASS_SPECS {cls}: unknown class")
        if not 1 <= len(specs) <= 4:
            errors.append(f"CLASS_SPECS {cls}: 1 to 4 specs (wizard slots)")
        keys = [sp[0] for sp in specs]
        if len(set(keys)) != len(keys):
            errors.append(f"CLASS_SPECS {cls}: duplicate key")
        for sp in specs:
            if sp[4] not in PRESETS:
                errors.append(f"CLASS_SPECS {cls}/{sp[0]}: unknown preset {sp[4]}")
    for cls in CLASS_ROLE_PRESET:
        if cls not in CLASS_SPECS:
            errors.append(f"CLASS_SPECS: no specs for {cls}")
    for sid, key in SPEC_PRESET.items():
        if key not in PRESETS:
            errors.append(f"spec {sid}: unknown preset {key}")
    for cls, roles in CLASS_ROLE_PRESET.items():
        for role, key in roles.items():
            if key not in PRESETS:
                errors.append(f"{cls}/{role}: unknown preset {key}")

    for wmsg in warnings:
        print("WARNING: " + wmsg)
    slot_keys = {k for k, _ in SLOTS}
    for c in CATALOG:
        slot = SLOT_BY_ID.get(c["id"]) or DEFAULT_SLOT.get(c["cat"])
        if slot not in slot_keys:
            errors.append(f"catalog item {c['id']} ({c['en']}): no stacking slot (cat {c['cat']})")
    for iid, also in ALSO_SLOTS.items():
        for x in also:
            if x not in slot_keys:
                errors.append(f"ALSO_SLOTS {iid}: unknown slot {x}")
    for c in CATALOG:
        for fld in ("src", "note"):
            if c.get(fld) and c[fld] not in TEXT_FR:
                errors.append(f"catalog item {c['id']}: no French text for {fld} {c[fld]!r}")
    for iid in SLOT_BY_ID:
        if not any(c["id"] == iid for c in CATALOG):
            errors.append(f"SLOT_BY_ID {iid}: not in the catalog")
    if errors:
        print("\n".join("ERROR: " + e for e in errors))
        return 1

    vendor = {int(k): int(v) for k, v in (cj.get("VendorPrices") or {}).items() if v}
    out = []
    w = out.append
    w("-- sado_Conso_Data.lua -- GENERATED by tools/gen_data.py, do not edit by hand.")
    w("-- Recipes and merchant prices: WoW Forever client data (CraftersJournal Data, from wago.tools DB2).")
    w("-- Catalog and presets: tools/catalog_spec.py, tools/presets_spec.py (sources in doc/sado_Conso.md).")
    w("local _, NS = ...")
    w("NS.Data = NS.Data or {}")
    w("local D = NS.Data")
    w("D.Catalog = {")
    for iid in sorted(catalog):
        c = catalog[iid]
        fields = [f"cat = {lua_str(c['cat'])}", f"en = {lua_str(c['en'])}"]
        if c.get("src"):
            fields.append(f"src = {lua_str(c['src'])}")
            fields.append(f"src_fr = {lua_str(TEXT_FR[c['src']])}")
        if c.get("note"):
            fields.append(f"note = {lua_str(c['note'])}")
            fields.append(f"note_fr = {lua_str(TEXT_FR[c['note']])}")
        slot = SLOT_BY_ID.get(iid) or DEFAULT_SLOT.get(c["cat"])
        fields.append(f"slot = {lua_str(slot)}")
        if iid in ALSO_SLOTS:
            fields.append("also = { " + ", ".join(lua_str(x) for x in ALSO_SLOTS[iid]) + " }")
        if c.get("noAH"):
            fields.append("noAH = true")
        if c.get("eng"):
            fields.append("eng = true")
        if c.get("qty"):
            fields.append(f"qty = {int(c['qty'])}")
        pr = probe.get(iid)
        if pr and pr["spell"].isdigit():
            fields.append(f"use = {pr['spell']}")
            if c["cat"] in ("flask", "elixir", "juju", "potion", "prot"):
                fields.append(f"aura = {pr['spell']}")
        w(f"  [{iid}] = {{ {', '.join(fields)} }},")
    w("}")
    w("D.Slots = {")
    for key, sec in SLOTS:
        w(f"  {{ {lua_str(key)}, {lua_str(sec)} }},")
    w("}")
    w(f"-- {hotfixed} recipes patched with {HOTFIX_SOURCE} (catalog_spec.RECIPE_HOTFIXES).")
    w("D.Recipes = {")
    for iid in sorted(recipes):
        r = recipes[iid]
        rs = ", ".join(f"{{ {a}, {b} }}" for a, b in r["r"])
        w(f"  [{iid}] = {{ s = {r['s']}, p = {lua_str(r['p'])}, n = {r['n']}, r = {{ {rs} }} }},"
          f" -- {names.get(str(iid), '?')}")
    # quest turn-ins (Blasted Lands buffs): q = quest ID, npc = quest giver
    for iid in sorted(QUEST_RECIPES):
        q = QUEST_RECIPES[iid]
        rs = ", ".join(f"{{ {a}, {b} }}" for a, b in q["r"])
        w(f"  [{iid}] = {{ q = {q['quest']}, npc = {lua_str(q['npc'])}, n = 1, r = {{ {rs} }} }}, -- {catalog[iid]['en']}")
    w("}")
    used = set()
    for r in recipes.values():
        for a, _ in r["r"]:
            used.add(a)
    w("D.Vendor = {")
    for iid in sorted(vendor):
        if iid in used:
            w(f"  [{iid}] = {vendor[iid]}, -- {names.get(str(iid), '?')}")
    w("}")
    w("D.UseSpell = {")
    for iid in sorted(catalog):
        pr = probe.get(iid)
        if pr and pr["spell"].isdigit():
            w(f"  [{pr['spell']}] = {iid},")
    w("}")
    w("D.Presets = {")
    for key in sorted(PRESETS):
        p = PRESETS[key]
        items = ", ".join(f"{{ {i}, {q}, {'true' if b else 'false'} }}" for i, q, b in p["items"])
        boom = f", boom = {lua_str(p['boom'])}" if p.get("boom") else ""
        w(f"  [{lua_str(key)}] = {{ name = {lua_str(p['name'])}{boom}, items = {{ {items} }} }},")
    w("}")

    def items_lua(items):
        return ", ".join(f"{{ {i}, {q}, {'true' if b else 'false'} }}" for i, q, b in items)
    w("D.Extras = {")
    w(f"  speedrun = {{ {items_lua(SPEEDRUN)} }},")
    w("  boom = {")
    for k in ("eng", "safe"):
        w(f"    {k} = {{ melee = {{ {items_lua(BOOM[k]['melee'])} }}, ranged = {{ {items_lua(BOOM[k]['ranged'])} }} }},")
    w("  },")
    legacy = ", ".join(f"{r} = {{ " + ", ".join(f"{{ {i}, {q} }}" for i, q in LEGACY_BOOM[r]) + " }"
                       for r in ("melee", "ranged"))
    w(f"  legacyBoom = {{ {legacy} }},")
    w("}")
    w("D.ClassSpecs = {")
    for cls in sorted(CLASS_SPECS):
        rows = ", ".join(
            f"{{ key = {lua_str(k)}, en = {lua_str(en)}, fr = {lua_str(fr)}, "
            f"icon = {lua_str('Interface/Icons/' + ic)}, preset = {lua_str(pr)} }}"
            for k, en, fr, ic, pr in CLASS_SPECS[cls])
        w(f"  {cls} = {{ {rows} }},")
    w("}")
    w("D.SpecPreset = {")
    for sid in sorted(SPEC_PRESET):
        w(f"  [{sid}] = {lua_str(SPEC_PRESET[sid])},")
    w("}")
    w("D.ClassRolePreset = {")
    for cls in sorted(CLASS_ROLE_PRESET):
        roles = ", ".join(f"{r} = {lua_str(k)}" for r, k in sorted(CLASS_ROLE_PRESET[cls].items()))
        w(f"  {cls} = {{ {roles} }},")
    w("}")
    open(sys.argv[2], "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(f"wrote {sys.argv[2]}: {len(catalog)} catalog items, {len(recipes)} recipes, "
          f"{len(PRESETS)} presets, probe items {len(probe)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
