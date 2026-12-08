# presets_spec.py -- starting lists per spec. The player gets a COPY the first time a spec is
# played, then edits it freely ("Reset to preset" brings it back).
# Item lines: (itemID, wanted quantity, on the bar). Order = display order.
# Reasons and sources per spec: doc/sado_Conso.md, "Dossier BIS".

# Shared tails
SURVIVAL = [(13446, 5, True), (5634, 2, True), (3387, 1, False)]
FIRE_RES = [(13457, 3, False)]

# Extras chosen in the setup wizard (author, 2026-12-08), added to the spec preset:
#  - explosives: presets with boom="melee" or "ranged" get the Engineering set when the
#    character is an engineer, else the EZ-Thro / SAF-T set (usable without Engineering);
#  - speedrun: every run-speed item.
BOOM = {
    "eng": {"melee": [(10646, 5, True), (18641, 10, True), (15993, 10, True)],
            "ranged": [(18641, 10, True), (15993, 10, True)]},
    "safe": {"melee": [(260817, 5, True), (260814, 10, True), (260816, 10, True)],
             "ranged": [(260814, 10, True), (260816, 10, True)]},
}
SPEEDRUN = [(2820, 1, True), (7189, 1, True), (10724, 1, True), (4984, 1, True), (2459, 5, True)]
# Before the wizard, the presets carried the Engineering explosives below (kept for the
# one-time quantity migration of old lists).
LEGACY_BOOM = {"melee": [(10646, 5), (18641, 10)], "ranged": [(18641, 10)]}

# Presets from the WoWSims Forever ranking (2026-12-08, thread "Trouver les sims de chaque spé
# Forever": journal/sims-forever-data/recommandations.md, method and limits in
# journal/sims-forever.md). Per spec: flask, the best elixirs picked one by one (one per stacking
# slot, gains >= 0.3 %), food, combat / resource potion, weapon stone or oil, class imbue.
# Explosives come from the setup wizard (boom). Jujus, R.O.I.D.S. and Ground Scorpok Assay are
# obtainable on Forever (author, 2026-12-08): added from the sims' "also a gain" line. The holy priest result applies to every healer
# (author, 2026-12-08). Kept although not simmed: survival tail, tank defensive items, caster
# runes, hunter ammunition.
TANK_SURVIVAL = [(250329, 2, True), (13455, 2, True)]
CASTER_RUNES = [(12662, 3, True), (20520, 3, False)]
NATURAL = 1  # Hyjal / Barrow Deeps flasks: listed, off the bar (zone-only bonus)

PRESETS = {
    # Warrior Fury (Arms uses it too: only Fury is simmed)
    "warrior_dps": dict(name="Warrior DPS", boom="melee", items=[
        (13510, 1, True), (274274, NATURAL, False),
        (250351, 2, True), (9187, 2, True), (246948, 2, True),
        (250071, 3, True),
        (13442, 3, True),
        (12404, 2, True),     # Elemental Sharpening Stone (simmed first) not obtainable yet: see catalog
        (8410, 5, True), (12460, 5, True), (12451, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + SURVIVAL + FIRE_RES),
    "tank_warrior": dict(name="Warrior Tank", boom="melee", items=[
        (13510, 1, True), (274275, NATURAL, False),
        (250351, 2, True), (246948, 2, True), (9187, 2, True), (9088, 2, True),
        (20452, 3, True),
        (13442, 3, True),
        (12404, 2, True),     # Elemental Sharpening Stone (simmed first) not obtainable yet: see catalog
        (9421, 1, True),
        (8410, 5, True), (12460, 5, True), (12451, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + TANK_SURVIVAL + SURVIVAL + FIRE_RES),
    "paladin_ret": dict(name="Paladin Retribution", boom="melee", items=[
        (13512, 1, True),
        (250351, 2, True), (21546, 2, True), (13454, 2, True), (9187, 2, True), (246948, 2, True),
        (13935, 3, True),
        (250937, 3, True),
        (3829, 2, True),
        (8410, 5, True), (12460, 5, True), (12451, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + SURVIVAL + FIRE_RES),
    "tank_paladin": dict(name="Paladin Tank", boom="ranged", items=[
        (13512, 1, True),
        (21546, 2, True), (13454, 2, True), (250351, 2, True), (9088, 2, True), (246948, 2, True),
        (9187, 2, True),
        (13933, 3, True),
        (250937, 3, True), (18253, 3, True),
        (20749, 2, True),
        (9421, 1, True),
        (8410, 5, True), (12460, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + TANK_SURVIVAL + SURVIVAL + FIRE_RES),
    "rogue": dict(name="Rogue", boom="melee", items=[
        (13510, 1, True), (274274, NATURAL, False),
        (13452, 2, True), (246948, 2, True), (9206, 2, True),
        (13934, 3, True),
        (250943, 3, True),
        (20844, 20, True),     # Deadly Poison V on both hands (simmed); ID to confirm on Forever
        (12404, 2, True),
        (8412, 5, True), (12460, 5, True), (12451, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + SURVIVAL + FIRE_RES),
    "hunter": dict(name="Hunter", boom="ranged", items=[
        (13510, 1, True), (274273, NATURAL, False),
        (13452, 2, True), (246948, 2, True), (9206, 2, True),
        (250072, 3, True),
        (250943, 3, True),
        (12404, 2, True),     # Elemental Sharpening Stone (simmed first) not obtainable yet: see catalog
        (274387, 1000, False), (274388, 1000, False),
        (8412, 5, True), (12460, 5, True), (12451, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + SURVIVAL + FIRE_RES),
    "druid_cat": dict(name="Druid Cat", boom="melee", items=[
        (13510, 1, True), (274274, NATURAL, False),
        (13452, 2, True), (9206, 2, True), (246948, 2, True),
        (250069, 3, True),
        (13442, 3, True),
        (12643, 2, True),
        (12451, 5, True), (8412, 5, True), (12460, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + SURVIVAL + FIRE_RES),
    "tank_druid": dict(name="Druid Bear", items=[
        (13510, 1, True), (274275, NATURAL, False),
        (250351, 2, True), (246948, 2, True), (9088, 2, True), (9187, 2, True),
        (250070, 3, True),
        (12404, 2, True),     # Elemental Sharpening Stone (simmed first) not obtainable yet: see catalog
        (9421, 1, True),
        (8410, 5, True), (12460, 5, True), (12451, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + TANK_SURVIVAL + SURVIVAL + FIRE_RES),
    "shaman_enh": dict(name="Shaman Enhancement", boom="ranged", items=[
        (13512, 1, True),
        (250351, 2, True), (13454, 2, True), (250343, 2, True), (9187, 2, True), (246948, 2, True),
        (13935, 3, True),
        (250943, 3, True),
        (3829, 2, True),
        (12460, 5, True), (12451, 5, True), (8423, 5, True),  # jujus / Blasted Lands (sims: also a gain)
    ] + SURVIVAL + FIRE_RES),
    "shaman_ele": dict(name="Shaman Elemental", boom="ranged", items=[
        (13512, 1, True),
        (250343, 2, True), (13454, 2, True), (13452, 2, True),
        (13933, 3, True),
        (250937, 3, True), (13444, 5, True),
        (20749, 2, True),
        (8423, 5, True),  # Cerebral Cortex Compound (Blasted Lands; sims: also a gain)
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    "mage": dict(name="Mage", boom="ranged", items=[
        (13512, 1, True),
        (13454, 2, True), (13452, 2, True), (250341, 2, True),
        (13935, 3, True),
        (13444, 5, True), (250937, 3, True),
        (20749, 2, True),
        (8423, 5, True),  # Cerebral Cortex Compound (Blasted Lands; sims: also a gain)
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    "warlock_aff": dict(name="Warlock Affliction", boom="ranged", items=[
        (13512, 1, True),
        (9264, 2, True), (13454, 2, True), (13452, 2, True), (250341, 2, True),
        (13933, 3, True),
        (13444, 5, True),
        (20749, 2, True), (13603, 1, True),
        (8423, 5, True),  # Cerebral Cortex Compound (Blasted Lands; sims: also a gain)
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    "warlock": dict(name="Warlock", boom="ranged", items=[
        (13512, 1, True),
        (13454, 2, True), (13452, 2, True), (9264, 2, True), (250341, 2, True),
        (13933, 3, True),
        (13444, 5, True),
        (20749, 2, True), (13701, 1, True),
        (8423, 5, True),  # Cerebral Cortex Compound (Blasted Lands; sims: also a gain)
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    "priest_shadow": dict(name="Priest Shadow", boom="ranged", items=[
        (13512, 1, True),
        (9264, 2, True), (13454, 2, True), (13452, 2, True),
        (13933, 3, True),
        (250937, 3, True), (13444, 5, True),
        (20749, 2, True),
        (8423, 5, True),  # Cerebral Cortex Compound (Blasted Lands; sims: also a gain)
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    "druid_balance": dict(name="Druid Balance", boom="ranged", items=[
        (13512, 1, True),
        (13454, 2, True), (13452, 2, True), (250343, 2, True),
        (13933, 3, True),
        (250937, 3, True), (13444, 5, True),
        (20749, 2, True),
        (8423, 5, True),  # Cerebral Cortex Compound (Blasted Lands; sims: also a gain)
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    # Holy priest sim, used for every healer (author, 2026-12-08)
    "healer": dict(name="Healer", items=[
        (13511, 1, True),
        (250333, 2, True), (250341, 2, True), (13452, 2, True),
        (249870, 3, True),
        (13444, 5, True),
        (20748, 2, True),
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    "healer_disc": dict(name="Priest Discipline", items=[
        (13511, 1, True),
        (250341, 2, True), (250333, 2, True), (13452, 2, True),
        (250075, 3, True),
        (13444, 5, True),
        (20748, 2, True),
    ] + CASTER_RUNES + SURVIVAL + FIRE_RES),
    "generic": dict(name="Consumables", items=SURVIVAL),
}

# Retail spec IDs (to be confirmed by the probe dump on the Forever client).
SPEC_PRESET = {
    71: "warrior_dps", 72: "warrior_dps", 73: "tank_warrior",
    65: "healer", 66: "tank_paladin", 70: "paladin_ret",
    253: "hunter", 254: "hunter", 255: "hunter",
    259: "rogue", 260: "rogue", 261: "rogue",
    256: "healer_disc", 257: "healer", 258: "priest_shadow",
    262: "shaman_ele", 263: "shaman_enh", 264: "healer",
    62: "mage", 63: "mage", 64: "mage",
    265: "warlock_aff", 266: "warlock", 267: "warlock",
    102: "druid_balance", 103: "druid_cat", 104: "tank_druid", 105: "healer",
}

# Fallback when the spec ID is unknown: class file + role.
CLASS_ROLE_PRESET = {
    "WARRIOR": {"TANK": "tank_warrior", "DAMAGER": "warrior_dps"},
    "PALADIN": {"TANK": "tank_paladin", "HEALER": "healer", "DAMAGER": "paladin_ret"},
    "HUNTER": {"DAMAGER": "hunter"},
    "ROGUE": {"DAMAGER": "rogue"},
    "PRIEST": {"HEALER": "healer", "DAMAGER": "priest_shadow"},
    "SHAMAN": {"HEALER": "healer", "DAMAGER": "shaman_ele"},
    "MAGE": {"DAMAGER": "mage"},
    "WARLOCK": {"DAMAGER": "warlock"},
    "DRUID": {"TANK": "tank_druid", "HEALER": "healer", "DAMAGER": "druid_cat"},
}

# Specs offered by the setup wizard, per class (author, 2026-12-08). On WoW Forever the client
# does not tell the spec (C_SpecializationInfo.GetSpecialization answers 1 in both talent
# groups, measured 2026-11-28 by sado_Rota): the player picks the spec of each talent group.
# (key, English name, French name, icon file, preset)
CLASS_SPECS = {
    "WARRIOR": [("arms", "Arms", "Armes", "Ability_Warrior_SavageBlow", "warrior_dps"),
                ("fury", "Fury", "Fureur", "Ability_Warrior_InnerRage", "warrior_dps"),
                ("prot", "Protection", "Protection", "Ability_Warrior_DefensiveStance", "tank_warrior")],
    "PALADIN": [("holy", "Holy", "Sacré", "Spell_Holy_HolyBolt", "healer"),
                ("prot", "Protection", "Protection", "Spell_Holy_DevotionAura", "tank_paladin"),
                ("ret", "Retribution", "Vindicte", "Spell_Holy_AuraOfLight", "paladin_ret")],
    "HUNTER": [("bm", "Beast Mastery", "Maîtrise des bêtes", "Ability_Hunter_BeastTaming", "hunter"),
               ("mm", "Marksmanship", "Précision", "Ability_Marksmanship", "hunter"),
               ("surv", "Survival", "Survie", "Ability_Hunter_SwiftStrike", "hunter")],
    "ROGUE": [("assa", "Assassination", "Assassinat", "Ability_Rogue_Eviscerate", "rogue"),
              ("combat", "Combat", "Combat", "Ability_BackStab", "rogue"),
              ("sub", "Subtlety", "Finesse", "Ability_Stealth", "rogue")],
    "PRIEST": [("disc", "Discipline", "Discipline", "Spell_Holy_WordFortitude", "healer_disc"),
               ("holy", "Holy", "Sacré", "Spell_Holy_Renew", "healer"),
               ("shadow", "Shadow", "Ombre", "Spell_Shadow_ShadowWordPain", "priest_shadow")],
    "SHAMAN": [("ele", "Elemental", "Élémentaire", "Spell_Nature_Lightning", "shaman_ele"),
               ("enh", "Enhancement", "Amélioration", "Spell_Nature_LightningShield", "shaman_enh"),
               ("resto", "Restoration", "Restauration", "Spell_Nature_MagicImmunity", "healer")],
    "MAGE": [("arcane", "Arcane", "Arcanes", "Spell_Holy_MagicalSentry", "mage"),
             ("fire", "Fire", "Feu", "Spell_Fire_FireBolt02", "mage"),
             ("frost", "Frost", "Givre", "Spell_Frost_FrostBolt02", "mage")],
    "WARLOCK": [("aff", "Affliction", "Affliction", "Spell_Shadow_DeathCoil", "warlock_aff"),
                ("demo", "Demonology", "Démonologie", "Spell_Shadow_Metamorphosis", "warlock"),
                ("destro", "Destruction", "Destruction", "Spell_Shadow_RainOfFire", "warlock")],
    "DRUID": [("balance", "Balance", "Équilibre", "Spell_Nature_StarFall", "druid_balance"),
              ("cat", "Feral (cat)", "Farouche (félin)", "Ability_Druid_CatForm", "druid_cat"),
              ("bear", "Feral (bear)", "Farouche (ours)", "Ability_Racial_BearForm", "tank_druid"),
              ("resto", "Restoration", "Restauration", "Spell_Nature_HealingTouch", "healer")],
}
