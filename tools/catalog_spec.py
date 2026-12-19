# catalog_spec.py -- the curated consumable catalog of sado_Conso (WoW Forever).
# Every item here is checked by tools/gen_data.py against:
#   - the Forever client data (CraftersJournal Data/*.lua, generated from wago.tools DB2)
#   - the in-game probe dump (sado_ConsoProbe SavedVariables) when available
# Fields: id, cat, en (English name, fallback only: the client name is always shown),
#         roles (preset tags), src (where it comes from, when not crafted), note, noAH (bind on
#         pickup: never searched at the AH), qty (default wanted quantity).
# Evidence for each line is in doc/sado_Conso.md ("Dossier BIS").

# Wowhead "How consumables stack in WoW Forever" and WoWSims R-0054 (in-game checks)
CRIT_NOTE = "+2% crit: counts only once among Mongoose, Grizzly, Owl, Sages and Whale (their other stat still stacks)."

CATALOG = [
    # ---- Flasks (one active at a time)
    dict(id=13510, cat="flask", en="Flask of the Titans", roles="tank str agi hunter"),
    dict(id=13512, cat="flask", en="Flask of Supreme Power", roles="caster"),
    dict(id=13511, cat="flask", en="Flask of Distilled Wisdom", roles="healer"),
    dict(id=13513, cat="flask", en="Flask of Chromatic Resistance", roles="all"),
    dict(id=274274, cat="flask", en="Flask of Natural Aggression", roles="str agi hunter",
         note="Bonus only in Mount Hyjal, Hyjal Summit and the Barrow Deeps."),
    dict(id=274273, cat="flask", en="Flask of Natural Accuracy", roles="str agi hunter caster",
         note="Bonus only in Mount Hyjal, Hyjal Summit and the Barrow Deeps."),
    dict(id=274275, cat="flask", en="Flask of Natural Precision", roles="str agi tank",
         note="Bonus only in Mount Hyjal, Hyjal Summit and the Barrow Deeps."),
    dict(id=274276, cat="flask", en="Flask of Natural Swiftness", roles="str agi hunter caster healer",
         note="Bonus only in Mount Hyjal, Hyjal Summit and the Barrow Deeps."),
    # ---- Elixirs (stack, except two of the same stat)
    dict(id=250351, cat="elixir", en="Elixir of the Grizzly", roles="str", note=CRIT_NOTE),
    dict(id=13452, cat="elixir", en="Elixir of the Mongoose", roles="agi hunter str", note=CRIT_NOTE),
    dict(id=250350, cat="elixir", en="Elixir of Ferocity", roles="agi"),
    dict(id=250328, cat="elixir", en="Elixir of Cunning", roles="hunter"),
    dict(id=246948, cat="elixir", en="Distilled Firewater", roles="str agi"),
    dict(id=9206, cat="elixir", en="Elixir of Greater Strength", roles="str"),
    dict(id=9187, cat="elixir", en="Elixir of Greater Agility", roles="agi"),
    dict(id=13453, cat="elixir", en="Elixir of Brute Force", roles="tank"),
    dict(id=250329, cat="elixir", en="Elixir of the Phalanx", roles="tank"),
    dict(id=250335, cat="elixir", en="Elixir of Greater Fortitude", roles="tank"),
    dict(id=13445, cat="elixir", en="Elixir of Greater Defense", roles="tank"),
    dict(id=20004, cat="elixir", en="Major Troll's Blood Elixir", roles="tank"),
    dict(id=9088, cat="elixir", en="Gift of Arthas", roles="tank"),
    dict(id=13454, cat="elixir", en="Greater Arcane Elixir", roles="caster"),
    dict(id=9264, cat="elixir", en="Elixir of Shadow Power", roles="shadow"),
    dict(id=17708, cat="elixir", en="Elixir of Frost Power", roles="frost"),
    dict(id=6373, cat="elixir", en="Elixir of Fire Power", roles="fire"),
    dict(id=250343, cat="elixir", en="Elixir of Nature Power", roles="nature"),
    dict(id=21546, cat="elixir", en="Elixir of Holy Power", roles="holy"),
    dict(id=250337, cat="elixir", en="Elixir of the Owl", roles="caster healer", note=CRIT_NOTE),
    dict(id=9179, cat="elixir", en="Elixir of Greater Intellect", roles="caster healer"),
    dict(id=13447, cat="elixir", en="Elixir of the Sages", roles="healer"),
    dict(id=250338, cat="elixir", en="Elixir of Sages", roles="healer", note=CRIT_NOTE),
    dict(id=250348, cat="elixir", en="Elixir of the Whale", roles="healer", note=CRIT_NOTE),
    dict(id=250333, cat="elixir", en="Greater Cleric's Elixir", roles="healer"),
    dict(id=250341, cat="elixir", en="Greater Mageblood Elixir", roles="healer caster"),
    dict(id=20007, cat="elixir", en="Mageblood Elixir", roles="healer"),
    dict(id=250336, cat="elixir", en="Elixir of Wicked Regeneration", roles="healer"),
    # ---- Potions
    dict(id=250943, cat="potion", en="Major Frenzy Potion", roles="str agi hunter"),
    dict(id=13442, cat="potion", en="Mighty Rage Potion", roles="str tank"),
    dict(id=250937, cat="potion", en="Major Spellblasting Potion", roles="caster"),
    dict(id=250949, cat="potion", en="Major Mender's Potion", roles="healer"),
    dict(id=13444, cat="potion", en="Major Mana Potion", roles="caster healer hunter", qty=5),
    dict(id=13446, cat="potion", en="Major Healing Potion", roles="all", qty=5),
    dict(id=18253, cat="potion", en="Major Rejuvenation Potion", roles="caster healer"),
    dict(id=13455, cat="potion", en="Greater Stoneshield Potion", roles="tank"),
    dict(id=5634, cat="potion", en="Free Action Potion", roles="all"),
    dict(id=20008, cat="potion", en="Living Action Potion", roles="all"),
    dict(id=3387, cat="potion", en="Limited Invulnerability Potion", roles="all"),
    dict(id=13462, cat="potion", en="Purification Potion", roles="all"),
    dict(id=9036, cat="potion", en="Magic Resistance Potion", roles="all"),
    # ---- Protection potions
    dict(id=13457, cat="prot", en="Greater Fire Protection Potion", roles="all"),
    dict(id=13458, cat="prot", en="Greater Nature Protection Potion", roles="all"),
    dict(id=13456, cat="prot", en="Greater Frost Protection Potion", roles="all"),
    dict(id=13459, cat="prot", en="Greater Shadow Protection Potion", roles="all"),
    dict(id=13461, cat="prot", en="Greater Arcane Protection Potion", roles="all"),
    dict(id=13460, cat="prot", en="Greater Holy Protection Potion", roles="all"),
    # ---- Food (one Well Fed at a time)
    dict(id=250071, cat="food", en="Steaming Stag Steak", roles="str tank"),
    dict(id=250072, cat="food", en="Swiftstrike Steak", roles="agi hunter"),
    dict(id=13934, cat="food", en="Mightfish Steak", roles="str agi hunter"),
    dict(id=13932, cat="food", en="Poached Sunscale Salmon", roles="str agi"),
    dict(id=13928, cat="food", en="Grilled Squid", roles="agi str"),
    dict(id=13935, cat="food", en="Baked Salmon", roles="caster"),
    dict(id=13931, cat="food", en="Nightfin Soup", roles="caster"),
    dict(id=250075, cat="food", en="Prehistoric Pulled Raptor", roles="caster healer"),
    dict(id=249870, cat="food", en="Sage's Tea", roles="healer"),
    dict(id=249869, cat="food", en="Sunny Tea", roles="healer"),
    dict(id=249876, cat="food", en="Wicked Smoothie", roles="healer"),
    dict(id=250068, cat="food", en="Savory Turtle Stew", roles="tank"),
    dict(id=21023, cat="food", en="Dirge's Kickin' Chimaerok Chops", roles="tank"),
    dict(id=20452, cat="food", en="Smoked Desert Dumplings", roles="str"),
    dict(id=12217, cat="food", en="Dragonbreath Chili", roles="tank str"),
    dict(id=13933, cat="food", en="Lobster Stew", roles="healer caster"),
    # ---- Drinks / alcohol
    dict(id=21151, cat="drink", en="Rumsey Rum Black Label", roles="tank", src="vendor / drop"),
    dict(id=18269, cat="drink", en="Gordok Green Grog", roles="tank", src="Dire Maul tribute", noAH=True),
    dict(id=18284, cat="drink", en="Kreeg's Stout Beatdown", roles="healer", src="Dire Maul tribute", noAH=True),
    # ---- Weapon oils and stones
    dict(id=18262, cat="weapon", en="Elemental Sharpening Stone", roles="str agi tank",
         note="Not obtainable on Forever yet: its plans drop in Molten Core in Classic; never seen at the AH (scans of 2026-12-08)."),
    dict(id=12404, cat="weapon", en="Dense Sharpening Stone", roles="str agi tank"),
    dict(id=12643, cat="weapon", en="Dense Weightstone", roles="str tank"),
    dict(id=23122, cat="weapon", en="Consecrated Sharpening Stone", roles="str agi tank", src="Argent Dawn"),
    dict(id=20749, cat="weapon", en="Brilliant Wizard Oil", roles="caster"),
    dict(id=20748, cat="weapon", en="Brilliant Mana Oil", roles="healer"),
    dict(id=23123, cat="weapon", en="Blessed Wizard Oil", roles="caster healer", src="Argent Dawn"),
    # ---- Jujus and zone items
    dict(id=12451, cat="juju", en="Juju Power", roles="str", src="Winterspring", noAH=True),
    dict(id=12460, cat="juju", en="Juju Might", roles="str agi hunter", src="Winterspring", noAH=True),
    dict(id=12455, cat="juju", en="Juju Ember", roles="all", src="Winterspring", noAH=True),
    dict(id=12820, cat="juju", en="Winterfall Firewater", roles="str agi", src="Winterfall furbolgs (drop)"),
    dict(id=8410, cat="juju", en="R.O.I.D.S.", roles="str", src="Blasted Lands quest"),
    dict(id=8412, cat="juju", en="Ground Scorpok Assay", roles="agi hunter", src="Blasted Lands quest"),
    dict(id=8423, cat="juju", en="Cerebral Cortex Compound", roles="caster", src="Blasted Lands quest"),
    dict(id=8411, cat="juju", en="Lung Juice Cocktail", roles="tank", src="Blasted Lands quest"),
    dict(id=8424, cat="juju", en="Gizzard Gum", roles="healer", src="Blasted Lands quest"),
    # ---- Runes and stones
    dict(id=20520, cat="rune", en="Dark Rune", roles="caster healer", src="drop (Scholomance, Stratholme)"),
    dict(id=12662, cat="rune", en="Demonic Rune", roles="caster healer", src="drop (demons)"),
    # ---- Explosives / engineering. eng=True: the Classic bombs still need Engineering to be used
    # on Forever; the new EZ-Thro and SAF-T versions do not ("non-engineers can use EZ-Thro and
    # SAF-T engineering tools and explosives": wowhead.com/forever/guide/consumables-elixirs-
    # stacking-overview-guide; x.com/wowforeverNOW/status/2118924197716255158). Pairs used by the
    # setup wizard (presets_spec.BOOM): Sapper -> EZ-Thro Dark Bomb, Dense Dynamite -> SAF-T
    # Clever Dynamite, Thorium Grenade -> EZ-Thro Thorium Grenade.
    dict(id=10646, cat="explosive", en="Goblin Sapper Charge", roles="str agi tank", eng=True),
    dict(id=18641, cat="explosive", en="Dense Dynamite", roles="str agi tank hunter", eng=True),
    dict(id=15993, cat="explosive", en="Thorium Grenade", roles="str agi tank hunter", eng=True),
    dict(id=260817, cat="explosive", en="EZ-Thro Dark Bomb", roles="str agi tank"),
    dict(id=260814, cat="explosive", en="SAF-T Clever Dynamite", roles="str agi tank hunter"),
    dict(id=260816, cat="explosive", en="EZ-Thro Thorium Grenade", roles="str agi tank hunter"),
    # ---- Ammunition
    dict(id=274387, cat="ammo", en="Swiftfeather Arrow", roles="hunter", qty=1000),
    dict(id=274388, cat="ammo", en="Swiftstrike Shot", roles="hunter", qty=1000),
    dict(id=15997, cat="ammo", en="Thorium Shells", roles="hunter", qty=1000),
    # ---- Added 2026-12-07 from the author's Auctionator import lists (Raid melee, Caster, Ret)
    dict(id=13443, cat="potion", en="Superior Mana Potion", roles="caster healer hunter"),
    dict(id=2459, cat="potion", en="Swiftness Potion", roles="all"),
    dict(id=9172, cat="potion", en="Invisibility Potion", roles="all"),
    dict(id=9224, cat="potion", en="Potion of Demon Slaying", roles="str agi"),
    dict(id=247240, cat="potion", en="Discolored Healing Potion", roles="all"),
    dict(id=247241, cat="potion", en="Greater Discolored Healing Potion", roles="all"),
    dict(id=247242, cat="potion", en="Superior Discolored Healing Potion", roles="all"),
    dict(id=20750, cat="weapon", en="Wizard Oil", roles="caster"),
    # ---- Rogue poisons (author, 2026-12-07). Items applied to a weapon on Forever, crafted by the
    # rogue's Poisons skill (warcrafttavern.com/forever/guides/poisons/). Highest Classic ranks;
    # the Forever rank list and the IDs are NOT confirmed yet: the probe dump will check them.
    dict(id=8928, cat="weapon", en="Instant Poison VI", roles="rogue", src="Rogue (Poisons skill)",
         note="Rogue only. Classic rank ID, to confirm on Forever."),
    dict(id=20844, cat="weapon", en="Deadly Poison V", roles="rogue", src="Rogue (Poisons skill)",
         note="Rogue only. Classic rank ID, to confirm on Forever."),
    dict(id=10922, cat="weapon", en="Wound Poison IV", roles="rogue", src="Rogue (Poisons skill)",
         note="Rogue only. Classic rank ID, to confirm on Forever."),
    dict(id=3776, cat="weapon", en="Crippling Poison II", roles="rogue", src="Rogue (Poisons skill)",
         note="Rogue only. Classic rank ID, to confirm on Forever."),
    dict(id=9186, cat="weapon", en="Mind-numbing Poison III", roles="rogue", src="Rogue (Poisons skill)",
         note="Rogue only. Classic rank ID, to confirm on Forever."),
    dict(id=3824, cat="weapon", en="Shadow Oil", roles="str"),
    dict(id=13929, cat="food", en="Hot Smoked Bass", roles="caster"),
    dict(id=250069, cat="food", en="Flank au Poivre", roles="str agi"),
    dict(id=18254, cat="food", en="Runn Tum Tuber Surprise", roles="caster"),
    dict(id=14530, cat="misc", en="Heavy Runecloth Bandage", roles="all", qty=10),
    dict(id=232433, cat="misc", en="Dense Runecloth Bandage", roles="all", qty=10),
    dict(id=16023, cat="explosive", en="Masterwork Target Dummy", roles="tank str agi"),
    # ---- Added 2026-12-07 (author): items from his lists I had wrongly dropped
    dict(id=250936, cat="potion", en="Superior Spellblasting Potion", roles="caster"),
    dict(id=18841, cat="potion", en="Combat Mana Potion", roles="caster healer", noAH=True,
         src="bind on pickup (source to confirm)"),
    # ---- Added 2026-12-08 from the WoWSims Forever ranking (journal/sims-forever-data/recommandations.md)
    dict(id=250070, cat="food", en="Bear Bruscitti", roles="tank"),
    dict(id=250951, cat="potion", en="Caustic Smog Potion", roles="str agi"),
    dict(id=3829, cat="weapon", en="Frost Oil", roles="str agi"),
    dict(id=9421, cat="misc", en="Major Healthstone", roles="all", noAH=True, src="Warlock (Create Healthstone)"),
    dict(id=13603, cat="misc", en="Major Spellstone", roles="caster", noAH=True, src="Warlock (Create Spellstone)",
         note="Warlock class imbue (simmed on the main hand). How it is applied on Forever is not confirmed."),
    dict(id=13701, cat="misc", en="Major Firestone", roles="caster", noAH=True, src="Warlock (Create Firestone)",
         note="Warlock class imbue (simmed on the main hand). How it is applied on Forever is not confirmed."),
    # ---- Gadgets: reusable items with a cooldown, shown on the bar's second row
    dict(id=2820, cat="gadget", en="Nifty Stopwatch", roles="all", noAH=True,
         src="quest This Is Going to Be Hard (Badlands, 45)", note="+40% run speed 10 s, 6 min cooldown on Forever."),
    dict(id=16022, cat="gadget", en="Arcanite Dragonling", roles="str agi tank hunter"),
    dict(id=10725, cat="gadget", en="Gnomish Battle Chicken", roles="str agi tank hunter"),
    dict(id=4397, cat="gadget", en="Gnomish Cloaking Device", roles="all"),
    dict(id=10724, cat="gadget", en="Gnomish Rocket Boots", roles="all"),
    dict(id=7189, cat="gadget", en="Goblin Rocket Boots", roles="all"),
    dict(id=4984, cat="gadget", en="Skull of Impending Doom", roles="all", src="drop"),
    # ---- Lower ranks (author, 2026-12-19: "the cheaper versions are missing, like Iron Grenade").
    # Every recipe below is in the Forever client data (CraftersJournal Data/*.lua, wago.tools DB2)
    # and learnable on Forever (trainer, or a recipe with a known source in Sources.lua, QuestieDB
    # Forever); effects and the Engineering requirement read from wowhead.com/forever tooltips
    # (nether.wowhead.com/forever/tooltip/item/<id>, 2026-12-19). Left out: recipes without a
    # known source (Greater Mender's Potion, Prowler Steak...), fishing and speed foods, equipment.
    # Not used by the presets: the player adds them from the catalog.
    # Explosives
    dict(id=4358, cat="explosive", en="Rough Dynamite", roles="str agi tank hunter", eng=True),
    dict(id=4360, cat="explosive", en="Rough Copper Bomb", roles="str agi tank hunter", eng=True),
    dict(id=4365, cat="explosive", en="Coarse Dynamite", roles="str agi tank hunter", eng=True),
    dict(id=4370, cat="explosive", en="Large Copper Bomb", roles="str agi tank hunter", eng=True),
    dict(id=4374, cat="explosive", en="Small Bronze Bomb", roles="str agi tank hunter", eng=True),
    dict(id=4378, cat="explosive", en="Heavy Dynamite", roles="str agi tank hunter", eng=True),
    dict(id=4380, cat="explosive", en="Big Bronze Bomb", roles="str agi tank hunter", eng=True),
    dict(id=4384, cat="explosive", en="Explosive Sheep", roles="str agi tank hunter", eng=True),
    dict(id=4390, cat="explosive", en="Iron Grenade", roles="str agi tank hunter", eng=True),
    dict(id=4394, cat="explosive", en="Big Iron Bomb", roles="str agi tank hunter", eng=True),
    dict(id=4395, cat="explosive", en="Goblin Land Mine", roles="str agi tank hunter", eng=True),
    dict(id=10507, cat="explosive", en="Solid Dynamite", roles="str agi tank hunter", eng=True),
    dict(id=10514, cat="explosive", en="Mithril Frag Bomb", roles="str agi tank hunter", eng=True),
    dict(id=10562, cat="explosive", en="Hi-Explosive Bomb", roles="str agi tank hunter", eng=True),
    dict(id=16005, cat="explosive", en="Dark Iron Bomb", roles="str agi tank hunter", eng=True),
    dict(id=16040, cat="explosive", en="Arcane Bomb", roles="caster healer", eng=True),
    dict(id=6714, cat="explosive", en="Ez-Thro Dynamite", roles="str agi tank hunter"),
    dict(id=18588, cat="explosive", en="Ez-Thro Dynamite II", roles="str agi tank hunter"),
    dict(id=260792, cat="explosive", en="SAF-T Dynamite", roles="str agi tank hunter"),
    dict(id=260793, cat="explosive", en="SAF-T Copper Bomb", roles="str agi tank hunter"),
    dict(id=260795, cat="explosive", en="EZ-Thro Copper Bomb XL", roles="str agi tank hunter"),
    dict(id=260797, cat="explosive", en="SAF-T Bronze Bomb", roles="str agi tank hunter"),
    dict(id=260798, cat="explosive", en="SAF-T Jumbo Dynamite", roles="str agi tank hunter"),
    dict(id=260803, cat="explosive", en="EZ-Thro Grenade", roles="str agi tank hunter"),
    dict(id=260805, cat="explosive", en="SAF-T Bomb", roles="str agi tank hunter"),
    dict(id=260809, cat="explosive", en="Tru-Trigger Frag Bomb", roles="str agi tank hunter"),
    dict(id=260818, cat="explosive", en="EZ-Thro Mana Bomb", roles="caster healer"),
    dict(id=4366, cat="explosive", en="Target Dummy", roles="tank str agi"),
    dict(id=4392, cat="explosive", en="Advanced Target Dummy", roles="tank str agi"),
    # Potions
    dict(id=4596, cat="potion", en="Minor Discolored Healing Potion", roles="all"),
    dict(id=247239, cat="potion", en="Lesser Discolored Healing Potion", roles="all"),
    dict(id=241650, cat="potion", en="Major Discolored Healing Potion", roles="all"),
    dict(id=118, cat="potion", en="Minor Healing Potion", roles="all", src="drop"),
    dict(id=858, cat="potion", en="Lesser Healing Potion", roles="all", src="drop"),
    dict(id=929, cat="potion", en="Healing Potion", roles="all", src="drop"),
    dict(id=1710, cat="potion", en="Greater Healing Potion", roles="all", src="drop"),
    dict(id=3928, cat="potion", en="Superior Healing Potion", roles="all", src="drop"),
    dict(id=2455, cat="potion", en="Minor Mana Potion", roles="caster healer hunter"),
    dict(id=3385, cat="potion", en="Lesser Mana Potion", roles="caster healer hunter"),
    dict(id=3827, cat="potion", en="Mana Potion", roles="caster healer hunter"),
    dict(id=6149, cat="potion", en="Greater Mana Potion", roles="caster healer hunter"),
    dict(id=5631, cat="potion", en="Rage Potion", roles="str tank"),
    dict(id=5633, cat="potion", en="Great Rage Potion", roles="str tank"),
    dict(id=250932, cat="potion", en="Minor Spellblasting Potion", roles="caster"),
    dict(id=250933, cat="potion", en="Lesser Spellblasting Potion", roles="caster"),
    dict(id=250934, cat="potion", en="Spellblasting Potion", roles="caster"),
    dict(id=250935, cat="potion", en="Greater Spellblasting Potion", roles="caster"),
    dict(id=250938, cat="potion", en="Minor Frenzy Potion", roles="str agi hunter"),
    dict(id=250939, cat="potion", en="Lesser Frenzy Potion", roles="str agi hunter"),
    dict(id=250940, cat="potion", en="Frenzy Potion", roles="str agi hunter"),
    dict(id=250941, cat="potion", en="Greater Frenzy Potion", roles="str agi hunter"),
    dict(id=250942, cat="potion", en="Superior Frenzy Potion", roles="str agi hunter"),
    dict(id=250944, cat="potion", en="Minor Mender's Potion", roles="healer"),
    dict(id=250945, cat="potion", en="Lesser Mender's Potion", roles="healer"),
    dict(id=250946, cat="potion", en="Mender's Potion", roles="healer"),
    dict(id=250948, cat="potion", en="Superior Mender's Potion", roles="healer"),
    dict(id=2456, cat="potion", en="Minor Rejuvenation Potion", roles="caster healer"),
    dict(id=3384, cat="potion", en="Minor Magic Resistance Potion", roles="all"),
    # Protection potions
    dict(id=6048, cat="prot", en="Shadow Protection Potion", roles="all"),
    dict(id=6049, cat="prot", en="Fire Protection Potion", roles="all"),
    dict(id=6050, cat="prot", en="Frost Protection Potion", roles="all"),
    dict(id=6051, cat="prot", en="Holy Protection Potion", roles="all"),
    dict(id=6052, cat="prot", en="Nature Protection Potion", roles="all"),
    # Elixirs
    dict(id=2454, cat="elixir", en="Elixir of Minor Strength", roles="str"),
    dict(id=3391, cat="elixir", en="Elixir of Ogre Strength", roles="str"),
    dict(id=250349, cat="elixir", en="Elixir of Strength", roles="str"),
    dict(id=2457, cat="elixir", en="Elixir of Minor Agility", roles="agi hunter"),
    dict(id=3390, cat="elixir", en="Elixir of Lesser Agility", roles="agi hunter"),
    dict(id=8949, cat="elixir", en="Elixir of Agility", roles="agi hunter"),
    dict(id=5997, cat="elixir", en="Elixir of Minor Defense", roles="tank"),
    dict(id=3389, cat="elixir", en="Elixir of Lesser Defense", roles="tank"),
    dict(id=8951, cat="elixir", en="Elixir of Defense", roles="tank"),
    dict(id=2458, cat="elixir", en="Elixir of Minor Fortitude", roles="tank"),
    dict(id=3825, cat="elixir", en="Elixir of Lesser Fortitude", roles="tank"),
    dict(id=250334, cat="elixir", en="Elixir of Fortitude", roles="tank"),
    dict(id=3382, cat="elixir", en="Minor Troll's Blood Elixir", roles="tank"),
    dict(id=3388, cat="elixir", en="Lesser Troll's Blood Elixir", roles="tank"),
    dict(id=3826, cat="elixir", en="Troll's Blood Elixir", roles="tank"),
    dict(id=250353, cat="elixir", en="Elixir of Lesser Intellect", roles="caster healer"),
    dict(id=250354, cat="elixir", en="Elixir of Intellect", roles="caster healer"),
    dict(id=3383, cat="elixir", en="Elixir of Wisdom", roles="caster healer"),
    dict(id=247754, cat="elixir", en="Minor Arcane Elixir", roles="caster"),
    dict(id=250342, cat="elixir", en="Lesser Arcane Elixir", roles="caster"),
    dict(id=9155, cat="elixir", en="Arcane Elixir", roles="caster"),
    dict(id=250344, cat="elixir", en="Elixir of Minor Spirit", roles="healer"),
    dict(id=250345, cat="elixir", en="Elixir of Lesser Spirit", roles="healer"),
    dict(id=250346, cat="elixir", en="Elixir of Spirit", roles="healer"),
    dict(id=250347, cat="elixir", en="Elixir of Greater Spirit", roles="healer"),
    dict(id=250330, cat="elixir", en="Minor Cleric's Elixir", roles="healer"),
    dict(id=250331, cat="elixir", en="Lesser Cleric's Elixir", roles="healer"),
    dict(id=250332, cat="elixir", en="Cleric's Elixir", roles="healer"),
    dict(id=250339, cat="elixir", en="Minor Mageblood Elixir", roles="healer caster"),
    dict(id=250340, cat="elixir", en="Lesser Mageblood Elixir", roles="healer caster"),
    dict(id=247755, cat="elixir", en="Elixir of Minor Force", roles="str agi tank"),
    # Weapon stones and oils
    dict(id=2862, cat="weapon", en="Rough Sharpening Stone", roles="str agi tank"),
    dict(id=2863, cat="weapon", en="Coarse Sharpening Stone", roles="str agi tank"),
    dict(id=2871, cat="weapon", en="Heavy Sharpening Stone", roles="str agi tank"),
    dict(id=7964, cat="weapon", en="Solid Sharpening Stone", roles="str agi tank"),
    dict(id=3239, cat="weapon", en="Rough Weightstone", roles="str tank"),
    dict(id=3240, cat="weapon", en="Coarse Weightstone", roles="str tank"),
    dict(id=3241, cat="weapon", en="Heavy Weightstone", roles="str tank"),
    dict(id=7965, cat="weapon", en="Solid Weightstone", roles="str tank"),
    dict(id=20744, cat="weapon", en="Minor Wizard Oil", roles="caster"),
    dict(id=20746, cat="weapon", en="Lesser Wizard Oil", roles="caster"),
    dict(id=20745, cat="weapon", en="Minor Mana Oil", roles="healer"),
    dict(id=20747, cat="weapon", en="Lesser Mana Oil", roles="healer"),
    # Food
    dict(id=2680, cat="food", en="Spiced Wolf Meat", roles="agi hunter"),  # Well Fed: 1 Agility
    dict(id=724, cat="food", en="Goretusk Liver Pie", roles="str"),  # Well Fed: 3 Strength
    dict(id=2683, cat="food", en="Crab Cake", roles="caster healer"),  # Well Fed: 3 Intellect
    dict(id=2682, cat="food", en="Cooked Crab Claw", roles="caster healer"),  # Well Fed: 1 Intellect
    dict(id=2687, cat="food", en="Dry Pork Ribs", roles="str"),  # Well Fed: 3 Strength
    dict(id=1082, cat="food", en="Redridge Goulash", roles="caster healer"),  # Well Fed: 3 Intellect
    dict(id=2685, cat="food", en="Succulent Pork Ribs", roles="str"),  # Well Fed: 5 Strength
    dict(id=1017, cat="food", en="Seasoned Wolf Kabob", roles="agi hunter"),  # Well Fed: 5 Agility
    dict(id=2888, cat="food", en="Beer Basted Boar Ribs", roles="str"),  # Well Fed: 1 Strength
    dict(id=3662, cat="food", en="Crocolisk Steak", roles="agi hunter"),  # Well Fed: 3 Agility
    dict(id=3220, cat="food", en="Blood Sausage", roles="str"),  # Well Fed: 3 Strength
    dict(id=3663, cat="food", en="Murloc Fin Soup", roles="tank"),  # Well Fed: 3 Stamina
    dict(id=3664, cat="food", en="Crocolisk Gumbo", roles="agi hunter"),  # Well Fed: 5 Agility
    dict(id=3665, cat="food", en="Curiously Tasty Omelet", roles="tank"),  # Well Fed: 5 Stamina
    dict(id=3666, cat="food", en="Gooey Spider Cake", roles="tank"),  # Well Fed: 5 Stamina
    dict(id=3726, cat="food", en="Big Bear Steak", roles="str"),  # Well Fed: 3 Strength
    dict(id=3727, cat="food", en="Hot Lion Chops", roles="agi hunter"),  # Well Fed: 5 Agility
    dict(id=3728, cat="food", en="Tasty Lion Steak", roles="agi hunter"),  # Well Fed: 10 Agility
    dict(id=3729, cat="food", en="Soothing Turtle Bisque", roles="tank"),  # Well Fed: 5 Stamina
    dict(id=4457, cat="food", en="Barbecued Buzzard Wing", roles="caster healer"),  # Well Fed: 10 Intellect
    dict(id=5472, cat="food", en="Kaldorei Spider Kabob", roles="tank"),  # Well Fed: 1 Stamina
    dict(id=5474, cat="food", en="Roasted Kodo Meat", roles="tank"),  # Well Fed: 1 Stamina
    dict(id=5477, cat="food", en="Strider Stew", roles="caster healer"),  # Well Fed: 1 Intellect
    dict(id=5479, cat="food", en="Crispy Lizard Tail", roles="tank"),  # Well Fed: 3 Stamina
    dict(id=5480, cat="food", en="Lean Venison", roles="str"),  # Well Fed: 5 Strength
    dict(id=5525, cat="food", en="Boiled Clams", roles="tank"),  # Well Fed: 1 Stamina
    dict(id=5527, cat="food", en="Goblin Deviled Clams", roles="tank"),  # Well Fed: 5 Stamina
    dict(id=5526, cat="food", en="Clam Chowder", roles="tank"),  # Well Fed: 3 Stamina
    dict(id=6038, cat="food", en="Giant Clam Scorcho", roles="tank"),  # Well Fed: 10 Stamina
    dict(id=6290, cat="food", en="Brilliant Smallfish", roles="str agi hunter"),  # Well Fed: 2 Attack Power
    dict(id=787, cat="food", en="Slitherskin Mackerel", roles="str agi hunter"),  # Well Fed: 6 Attack Power
    dict(id=4592, cat="food", en="Longjaw Mud Snapper", roles="str agi hunter"),  # Well Fed: 10 Attack Power
    dict(id=5095, cat="food", en="Rainbow Fin Albacore", roles="caster"),  # Well Fed: 1 Spell Damage
    dict(id=6888, cat="food", en="Herb Baked Egg", roles="tank"),  # Well Fed: 1 Stamina
    dict(id=6890, cat="food", en="Smoked Bear Meat", roles="str"),  # Well Fed: 1 Strength
    dict(id=12209, cat="food", en="Lean Wolf Steak", roles="agi hunter"),  # Well Fed: 5 Agility
    dict(id=12210, cat="food", en="Roast Raptor", roles="caster healer"),  # Well Fed: 5 Intellect
    dict(id=13851, cat="food", en="Hot Wolf Ribs", roles="agi hunter"),  # Well Fed: 10 Agility
    dict(id=12212, cat="food", en="Jungle Stew", roles="agi hunter"),  # Well Fed: 15 Agility
    dict(id=12213, cat="food", en="Carrion Surprise", roles="tank"),  # Well Fed: 3 Stamina
    dict(id=12214, cat="food", en="Mystery Stew", roles="tank"),  # Well Fed: 5 Stamina
    dict(id=12215, cat="food", en="Heavy Kodo Stew", roles="tank"),  # Well Fed: 10 Stamina
    dict(id=12216, cat="food", en="Spiced Chili Crab", roles="caster healer"),  # Well Fed: 10 Intellect
    dict(id=12218, cat="food", en="Monster Omelet", roles="tank"),  # Well Fed: 15 Stamina
    dict(id=12224, cat="food", en="Crispy Bat Wing", roles="caster healer"),  # Well Fed: 1 Intellect
    dict(id=6887, cat="food", en="Spotted Yellowtail", roles="caster"),  # Well Fed: 22 Spell Damage
    dict(id=13927, cat="food", en="Cooked Glossy Mightfish", roles="str agi hunter"),  # Well Fed: 30 Attack Power
    dict(id=16766, cat="food", en="Undermine Clam Chowder", roles="tank"),  # Well Fed: 15 Stamina
    dict(id=8364, cat="food", en="Mithril Head Trout", roles="str agi hunter"),  # Well Fed: 20 Attack Power
    dict(id=17197, cat="food", en="Gingerbread Cookie", roles="tank healer"),  # Well Fed: 2 Stamina and Spirit
    dict(id=17198, cat="food", en="Egg Nog", roles="tank healer"),  # Well Fed: 2 Stamina and Spirit
    dict(id=17222, cat="food", en="Spider Sausage", roles="tank"),  # Well Fed: 15 Stamina
    dict(id=18045, cat="food", en="Tender Wolf Steak", roles="agi hunter"),  # Well Fed: 15 Agility
    dict(id=20074, cat="food", en="Heavy Crocolisk Stew", roles="agi hunter"),  # Well Fed: 10 Agility
    dict(id=21072, cat="food", en="Smoked Sagefish", roles="caster"),  # Well Fed: 4 Spell Damage
    dict(id=21217, cat="food", en="Sagefish Delight", roles="caster"),  # Well Fed: 7 Spell Damage
    dict(id=249865, cat="food", en="Peace Tea", roles="healer"),  # Well Fed: 2 Healing Power
    dict(id=249866, cat="food", en="Royal Tea", roles="healer"),  # Well Fed: 7 Healing Power
    dict(id=249867, cat="food", en="Root Tea", roles="healer"),  # Well Fed: 11 Healing Power
    dict(id=249868, cat="food", en="Triage Tea", roles="healer"),  # Well Fed: 22 Healing Power
    dict(id=249871, cat="food", en="Venomous Smoothie", roles="healer"),  # Well Fed: 1 Spirit
    dict(id=249872, cat="food", en="Slimy Smoothie", roles="healer"),  # Well Fed: 3 Spirit
    dict(id=249873, cat="food", en="Mrrggl Smrrthle", roles="healer"),  # Well Fed: 5 Spirit
    dict(id=249874, cat="food", en="Calcified Smoothie", roles="healer"),  # Well Fed: 10 Spirit
    dict(id=249875, cat="food", en="Spicy Smoothie", roles="healer"),  # Well Fed: 15 Spirit
    dict(id=250067, cat="food", en="Bat Hachee", roles="caster healer"),  # Well Fed: 20 Intellect
    dict(id=250073, cat="food", en="Raging Raptor Ribs", roles="caster healer"),  # Well Fed: 10 Intellect
    dict(id=250074, cat="food", en="Bear Brisket", roles="str"),  # Well Fed: 10 Strength
    dict(id=250076, cat="food", en="Raptor Rouladen", roles="caster healer"),  # Well Fed: 15 Intellect
    dict(id=250077, cat="food", en="Twice-Spiced Raptor Slice", roles="caster healer"),  # Well Fed: 3 Intellect
    dict(id=250078, cat="food", en="Giant Scrambled Eggs", roles="tank"),  # Well Fed: 10 Stamina
    dict(id=250079, cat="food", en="Tasty Raptor Bites", roles="caster healer"),  # Well Fed: 1 Intellect
    dict(id=250080, cat="food", en="Breakfast Omelette", roles="tank"),  # Well Fed: 3 Stamina
    dict(id=250081, cat="food", en="Clam Linguine", roles="tank"),  # Well Fed: 20 Stamina
    dict(id=263509, cat="food", en="Skywall Souffle", roles="tank"),  # Well Fed: 1 Stamina
    dict(id=263512, cat="food", en="Pincer Bites", roles="caster healer"),  # Well Fed: 1 Intellect
    dict(id=274971, cat="food", en="Briny Seafood Stew", roles="caster"),  # Well Fed: 14 Spell Damage
    dict(id=274976, cat="food", en="Plain Ol' Paletusk", roles="str"),  # Well Fed: 10 Strength
    dict(id=286152, cat="food", en="Plated Armorfish", roles="tank"),  # Well Fed: 150 Armor
    dict(id=2681, cat="food", en="Roasted Boar Meat", roles="str"),  # Well Fed: 1 Strength
    dict(id=2684, cat="food", en="Coyote Steak", roles="agi hunter"),  # Well Fed: 3 Agility
]

# ---- Stacking slots (author, 2026-12-07): the catalog is shown one "slot" at a time. Items of
# the same slot do not add up (the player may still tick several, e.g. one per situation).
# Forever rules (doc/sado_Conso.md, section 4; conquestcapped raid consumables guide):
#   one flask; elixirs stack except two on the same stat; one Well Fed food, stat drinks and
#   Dragonbreath Chili on top; one alcohol; one potion every 2 min (healing, mana, protection and
#   combat potions share it), runes and healthstones on their own shared 2-min timer; weapon stones stack with rogue poisons.
# Items carrying two stats sit in the slot of their main stat; their note names the other.
# SLOTS: ordered (slot key, picker section). Locale: SLOT_<key>, SEC_<section>.
SLOTS = [
    ("flask", "flask"),
    ("str", "elixir"), ("agi", "elixir"), ("ap", "elixir"), ("blasted", "elixir"), ("spell", "elixir"),
    ("fire", "elixir"), ("shadow", "elixir"), ("frost", "elixir"), ("nature", "elixir"),
    ("holy", "elixir"), ("int", "elixir"), ("spirit", "elixir"), ("mp5", "elixir"),
    ("healing", "elixir"), ("health", "elixir"), ("armor", "elixir"), ("hp5", "elixir"),
    ("arthas", "elixir"), ("fireres", "elixir"),
    ("potion", "potion"), ("rune", "potion"),
    ("wellfed", "food"), ("chili", "food"), ("alcohol", "food"),
    ("weapon", "weapon"), ("poison", "weapon"),
    ("explosive", "explosive"), ("ammo", "ammo"), ("gadget", "gadget"), ("misc", "misc"),
]
DEFAULT_SLOT = {"flask": "flask", "potion": "potion", "prot": "potion", "rune": "rune",
                "food": "wellfed", "weapon": "weapon", "explosive": "explosive", "ammo": "ammo",
                "gadget": "gadget", "misc": "misc"}
SLOT_BY_ID = {
    # Strength
    250351: "str", 9206: "str", 13453: "str", 12451: "str",
    # Agility
    13452: "agi", 9187: "agi", 250328: "agi", 250350: "agi",
    # Blasted Lands buffs: one at a time, but they stack with elixirs (author, 2026-12-07)
    8410: "blasted", 8412: "blasted", 8423: "blasted", 8411: "blasted", 8424: "blasted",
    # Attack power
    246948: "ap", 12820: "ap", 12460: "ap",
    # Spell damage, schools
    13454: "spell", 6373: "fire", 9264: "shadow", 17708: "frost", 250343: "nature", 21546: "holy",
    # Intellect, Spirit, regen, healing
    250337: "int", 9179: "int", 13447: "int",
    250338: "spirit", 250348: "spirit",
    250341: "mp5", 20007: "mp5", 250336: "mp5",
    250333: "healing",
    # Survival
    250335: "health", 250329: "health", 13445: "armor", 20004: "hp5", 9088: "arthas",
    12455: "fireres",
    # Food on top of Well Fed, drinks
    12217: "chili",
    # Alcohol: one buff at a time, whatever the stat (wowhead.com/forever/news/how-consumables-
    # stack-in-wow-forever-384115, 2026-12-07); it stacks with Well Fed, elixirs and raid buffs
    21151: "alcohol", 18269: "alcohol", 18284: "alcohol",
    # Healthstones share the 2-minute cooldown of runes, mana gems and Thistle Tea (same article)
    9421: "rune",
    # Rogue poisons (stack with stones / oils)
    8928: "poison", 20844: "poison", 10922: "poison", 3776: "poison", 9186: "poison",
    # Warlock imbues (on top of a weapon oil, like rogue poisons: both simmed together)
    13603: "poison", 13701: "poison",
    # Lower ranks (2026-12-19)
    2454: "str", 3391: "str", 250349: "str",
    2457: "agi", 3390: "agi", 8949: "agi",
    5997: "armor", 3389: "armor", 8951: "armor",
    2458: "health", 3825: "health", 250334: "health",
    3382: "hp5", 3388: "hp5", 3826: "hp5",
    250353: "int", 250354: "int", 3383: "int",
    247754: "spell", 250342: "spell", 9155: "spell",
    250344: "spirit", 250345: "spirit", 250346: "spirit", 250347: "spirit",
    250330: "healing", 250331: "healing", 250332: "healing",
    250339: "mp5", 250340: "mp5",
    247755: "ap",
}
# Blasted Lands buffs (author, 2026-12-08): bind on pickup, made by a quest turn-in. The AH panel
# shows them and searches the quest items (all sold at the AH). The first quest and its
# repeatable follow-up ask for the same items; each turn-in gives 1 buff item.
# Sources: outof.games/realms/forever/quest/2581, /2585, /2601, /2602 (Forever realm DB);
# classicdb.ch quests 2582, 2584, 2586, 2603 (item IDs 8391-8396, 8411, 8424).
# Reagents: 8391 Snickerfang Jowl, 8392 Blasted Boar Lung, 8393 Scorpok Pincer,
# 8394 Basilisk Brain, 8396 Vulture Gizzard (all five seen in the author's Auctionator scans).
QUEST_RECIPES = {
    8410: dict(quest=2581, npc="Bloodmage Drazial", r=[(8391, 3), (8392, 2), (8393, 1)]),  # R.O.I.D.S.
    8412: dict(quest=2585, npc="Bloodmage Drazial", r=[(8393, 3), (8396, 2), (8392, 1)]),  # Ground Scorpok Assay
    8411: dict(quest=2583, npc="Bloodmage Drazial", r=[(8392, 3), (8393, 2), (8394, 1)]),  # Lung Juice Cocktail
    8423: dict(quest=2601, npc="Bloodmage Lynnore", r=[(8394, 10), (8396, 2)]),           # Cerebral Cortex Compound
    8424: dict(quest=2603, npc="Bloodmage Lynnore", r=[(8396, 10), (8391, 2)]),           # Gizzard Gum
}

# Recipe hotfixes not yet in the CraftersJournal data (author, 2026-12-13). Applied by gen_data
# on top of the client data: each change gives the reagent, the old and the new quantity
# (0 = removed). gen_data checks the client data still has the old quantity (or already the new
# one: then nothing to do), so a later data refresh can never be silently undone.
# Source: WoW: Forever Hotfixes - December 11, 2026 (news.blizzard.com/en-us/article/24315281),
# cross-checked with warcrafttavern.com/forever/news/alchemy-supply-crate-changes-wow-forever-
# hotfixes-for-december-11. Reagents: 8846 Gromsblood, 13423 Stonescale Oil, 13463 Dreamfoil,
# 13467 Icecap, 13465 Mountain Silversage, 8839 Blindweed, 8836 Arthas' Tears, 8838 Sungrass,
# 8845 Ghost Mushroom, 13464 Golden Sansam, 13466 Plaguebloom, 18256 Imbued Vial, 8925 Crystal Vial.
HOTFIX_SOURCE = "WoW: Forever Hotfixes - December 11, 2026"
RECIPE_HOTFIXES = {
    13510: [(8846, 30, 20), (13423, 10, 6)],            # Flask of the Titans
    13511: [(13463, 30, 20), (13467, 10, 6)],           # Flask of Distilled Wisdom
    13512: [(13463, 30, 20), (13465, 10, 6)],           # Flask of Supreme Power
    13513: [(13467, 30, 20), (13465, 10, 6)],           # Flask of Chromatic Resistance
    250341: [(8839, 3, 2), (8836, 2, 1)],               # Greater Mageblood Elixir
    250329: [(8838, 4, 2)],                             # Elixir of the Phalanx
    250350: [(8846, 3, 2)],                             # Elixir of Ferocity
    250328: [(8846, 2, 1)],                             # Elixir of Cunning
    250351: [(8846, 3, 2)],                             # Elixir of the Grizzly
    250348: [(13463, 3, 2)],                            # Elixir of the Whale
    250338: [(13463, 4, 3), (18256, 1, 0), (8925, 0, 1)],  # Elixir of Sages
    250337: [(13463, 4, 3), (18256, 1, 0), (8925, 0, 1)],  # Elixir of the Owl
    9264: [(8845, 3, 2)],                               # Elixir of Shadow Power
    13454: [(13463, 3, 2)],                             # Greater Arcane Elixir
    250343: [(13464, 4, 3), (8838, 2, 1)],              # Elixir of Nature Power
    250336: [(13463, 2, 1)],                            # Elixir of Wicked Regeneration
    250333: [(8836, 3, 2)],                             # Greater Cleric's Elixir
    250335: [(8838, 4, 3)],                             # Elixir of Greater Fortitude
    246948: [(8846, 2, 1)],                             # Distilled Firewater
    13444: [(13463, 3, 2), (13467, 2, 1)],              # Major Mana Potion
    13443: [(8838, 2, 1), (8839, 2, 1)],                # Superior Mana Potion
    13442: [(8846, 3, 2)],                              # Mighty Rage Potion
    250949: [(13463, 3, 2), (18256, 1, 0), (8925, 0, 1)],  # Major Mender's Potion
    250943: [(13466, 3, 2), (18256, 1, 0), (8925, 0, 1)],  # Major Frenzy Potion
    250937: [(18256, 1, 0), (8925, 0, 1)],              # Major Spellblasting Potion
}

# Second stat of two-stat items: also conflicts with that slot (shown "also: ...").
ALSO_SLOTS = {
    250350: ["str"],      # Ferocity: 18 Str + 18 Agi
    250328: ["int"],      # Cunning: 25 Agi + 25 Int
    13447: ["spirit"],    # Elixir of the Sages: 18 Int + 18 Spirit
    250329: ["armor"],    # Phalanx: 400 health + 500 armor
    250336: ["hp5"],      # Wicked Regeneration: 9 health + 10 mana / 5 s
}

# French texts for notes and sources (UI in EN + FR). gen_data refuses a note / src without one.
TEXT_FR = {
    CRIT_NOTE: "+2 % crit : compté une seule fois entre Mongoose, Grizzly, Owl, Sages et Whale (leur autre stat se cumule).",
    "+40% run speed 10 s, 6 min cooldown on Forever.": "+40 % de vitesse de course pendant 10 s, recharge de 6 min sur Forever.",
    "Bonus only in Mount Hyjal, Hyjal Summit and the Barrow Deeps.": "Bonus seulement au mont Hyjal, au sommet d'Hyjal et dans les Barrow Deeps.",
    "Rogue only. Classic rank ID, to confirm on Forever.": "Voleur uniquement. ID du rang de Classic, à confirmer sur Forever.",
    "Argent Dawn": "Aube d'argent",
    "Blasted Lands quest": "Quête des Terres foudroyées",
    "Dire Maul tribute": "Tribut de Hache-tripes",
    "Rogue (Poisons skill)": "Voleur (compétence Poisons)",
    "Winterfall furbolgs (drop)": "Furbolgs Tombe-hiver (butin)",
    "Winterspring": "Berceau-de-l'Hiver",
    "bind on pickup (source to confirm)": "lié quand ramassé (source à confirmer)",
    "drop (Scholomance, Stratholme)": "butin (Scholomance, Stratholme)",
    "drop (demons)": "butin (démons)",
    "drop": "butin",
    "quest This Is Going to Be Hard (Badlands, 45)": "quête « This Is Going to Be Hard » (Terres ingrates, 45)",
    "vendor / drop": "marchand / butin",
    "Not obtainable on Forever yet: its plans drop in Molten Core in Classic; never seen at the AH (scans of 2026-12-08).": "Pas encore obtenable sur Forever : ses plans tombent dans le Cœur du Magma sur Classic ; jamais vue à l'HV (scans du 08/12/2026).",
    "Warlock (Create Healthstone)": "Démoniste (Création de pierre de soins)",
    "Warlock (Create Spellstone)": "Démoniste (Création de pierre de sort)",
    "Warlock (Create Firestone)": "Démoniste (Création de pierre de feu)",
    "Warlock class imbue (simmed on the main hand). How it is applied on Forever is not confirmed.": "Imprégnation de classe du démoniste (simulée sur la main droite). La façon de l'appliquer sur Forever n'est pas confirmée.",
}
