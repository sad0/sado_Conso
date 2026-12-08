# presets_spec.py -- starting lists per spec. The player gets a COPY the first time a spec is
# played, then edits it freely ("Reset to preset" brings it back).
# Item lines: (itemID, wanted quantity, on the bar). Order = display order.
# Reasons and sources per spec: doc/sado_Conso.md, "Dossier BIS".

# Shared tails
SURVIVAL = [(13446, 5, True), (5634, 2, True), (3387, 1, False)]
FIRE_RES = [(13457, 3, False)]
MELEE_BOOM = [(10646, 5, False), (18641, 10, False)]

PRESETS = {
    "warrior_dps": dict(name="Warrior DPS", items=[
        (13510, 1, True), (274274, 1, False),
        (250351, 2, True), (13452, 2, True), (246948, 2, True),
        (250071, 3, True),
        (18262, 2, True),
        (13442, 3, True), (250943, 3, True),
    ] + SURVIVAL + FIRE_RES + MELEE_BOOM),
    "tank_warrior": dict(name="Warrior Tank", items=[
        (13510, 1, True), (274275, 1, False),
        (250329, 2, True), (13453, 2, True), (20004, 2, True), (250351, 2, True), (13452, 2, True),
        (250068, 3, True), (21151, 2, True),
        (12404, 2, True),
        (13455, 2, True), (13442, 3, True),
    ] + SURVIVAL + FIRE_RES + MELEE_BOOM),
    "tank_paladin": dict(name="Paladin Tank", items=[
        (13510, 1, True), (274275, 1, False),
        (250329, 2, True), (13453, 2, True), (20004, 2, True), (13454, 2, True),
        (250068, 3, True), (21151, 2, True),
        (12404, 2, True),
        (13455, 2, True), (13444, 3, True),
    ] + SURVIVAL + FIRE_RES),
    "tank_druid": dict(name="Druid Bear", items=[
        (13510, 1, True), (274275, 1, False),
        (250329, 2, True), (13453, 2, True), (20004, 2, True), (13452, 2, True), (250351, 2, True),
        (250068, 3, True), (21151, 2, True),
        (13455, 2, True), (13442, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "paladin_ret": dict(name="Paladin Retribution", items=[
        (13510, 1, True), (274274, 1, False),
        (250351, 2, True), (13452, 2, True), (246948, 2, True), (21546, 2, True), (13454, 2, True),
        (250071, 3, True),
        (18262, 2, True),
        (250943, 3, True), (13444, 5, True),
    ] + SURVIVAL + FIRE_RES),
    "shaman_enh": dict(name="Shaman Enhancement", items=[
        (13510, 1, True), (274274, 1, False),
        (250351, 2, True), (13452, 2, True), (246948, 2, True),
        (250071, 3, True),
        (250943, 3, True), (13444, 5, True),
    ] + SURVIVAL + FIRE_RES),
    "rogue": dict(name="Rogue", items=[
        (13510, 1, True), (274274, 1, False),
        (8928, 20, True), (20844, 20, True),  # Instant MH / Deadly OH (to confirm on Forever)
        (13452, 2, True), (250351, 2, True), (246948, 2, True),
        (250072, 3, True),
        (250943, 3, True),
    ] + SURVIVAL + FIRE_RES + MELEE_BOOM),
    "druid_cat": dict(name="Druid Cat", items=[
        (13510, 1, True), (274274, 1, False),
        (13452, 2, True), (250351, 2, True), (246948, 2, True),
        (250072, 3, True),
        (250943, 3, True), (13444, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "hunter": dict(name="Hunter", items=[
        (13510, 1, True), (274273, 1, False),
        (13452, 2, True), (250328, 2, False),
        (250072, 3, True),
        (250943, 3, True), (13444, 5, True),
        (274387, 1000, False), (274388, 1000, False),
    ] + SURVIVAL + FIRE_RES + [(18641, 10, False)]),
    "mage": dict(name="Mage", items=[
        (13512, 1, True), (274276, 1, False),
        (13454, 2, True), (6373, 2, True), (17708, 2, True), (250337, 2, True), (250341, 2, True),
        (13935, 3, True),
        (20749, 2, True),
        (250937, 3, True), (13444, 5, True), (12662, 3, True), (20520, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "warlock": dict(name="Warlock", items=[
        (13512, 1, True), (274276, 1, False),
        (13454, 2, True), (9264, 2, True), (6373, 2, False), (250337, 2, True), (250341, 2, True),
        (13935, 3, True),
        (20749, 2, True),
        (250937, 3, True), (13444, 5, True), (12662, 3, True), (20520, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "priest_shadow": dict(name="Priest Shadow", items=[
        (13512, 1, True), (274276, 1, False),
        (13454, 2, True), (9264, 2, True), (250337, 2, True), (250341, 2, True),
        (13935, 3, True),
        (20749, 2, True),
        (250937, 3, True), (13444, 5, True), (12662, 3, True), (20520, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "druid_balance": dict(name="Druid Balance", items=[
        (13512, 1, True), (274276, 1, False),
        (13454, 2, True), (250343, 2, True), (250337, 2, True), (250341, 2, True),
        (13935, 3, True),
        (20749, 2, True),
        (250937, 3, True), (13444, 5, True), (12662, 3, True), (20520, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "shaman_ele": dict(name="Shaman Elemental", items=[
        (13512, 1, True), (274276, 1, False),
        (13454, 2, True), (250343, 2, True), (6373, 2, False), (250337, 2, True), (250341, 2, True),
        (13935, 3, True),
        (20749, 2, True),
        (250937, 3, True), (13444, 5, True), (12662, 3, True), (20520, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "healer": dict(name="Healer", items=[
        (13511, 1, True), (274276, 1, False),
        (250333, 2, True), (250341, 2, True), (250337, 2, True), (250338, 2, True),
        (249870, 3, True),
        (20748, 2, True),
        (250949, 3, True), (13444, 5, True), (12662, 3, True), (20520, 3, False),
    ] + SURVIVAL + FIRE_RES),
    "generic": dict(name="Consumables", items=SURVIVAL),
}

# Retail spec IDs (to be confirmed by the probe dump on the Forever client).
SPEC_PRESET = {
    71: "warrior_dps", 72: "warrior_dps", 73: "tank_warrior",
    65: "healer", 66: "tank_paladin", 70: "paladin_ret",
    253: "hunter", 254: "hunter", 255: "hunter",
    259: "rogue", 260: "rogue", 261: "rogue",
    256: "healer", 257: "healer", 258: "priest_shadow",
    262: "shaman_ele", 263: "shaman_enh", 264: "healer",
    62: "mage", 63: "mage", 64: "mage",
    265: "warlock", 266: "warlock", 267: "warlock",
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
