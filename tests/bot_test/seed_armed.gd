extends SceneTree
## Seeds the night phase's armed bot before the night server starts (run_bot_test.py, qa "armed
## nights"): an account and character named --name with password --password, carrying one
## --weapon (default wooden_club, the first weapon a player makes at the bench) and nothing
## else, with no hand bar saved, so HandBar.default_for puts the weapon in hand exactly the way
## it does for any returning player. Opens storage the same way the server does (Postgres from
## $DATABASE_URL, else the JSON store in $AIMMO_DATA_DIR). Prints one "seed: armed ..." line;
## exits 1 on any problem. With --worn-left=N the weapon is saved worn (Wear, characters.wear), N
## landed blows from breaking, the way a long-used club comes back after a restart (Combat 6,
## "wear in the night skirmish"). With --spare=<item> --spare-left=N the pack also holds that
## item, saved cracked N landed uses from breaking, and exactly the parts Wear.repair_cost asks
## to mend it (gameplay "repair in the night phase": the bot repairs it at Spawn Meadow's bench
## in the lull). The weapon stays the one in hand (HandBar.default_for puts a club before a
## wooden spear); the seed checks that too. With --carry=<item>:<n>,... the pack also holds those
## things (the night phase's fallen bot: wood and stone a knock-down can drop in its sack, basics 2
## "the walk back at night"); with --weapon=fists and --carry the bot is bare-handed. With
## --world=<seed>:<gen>:<size> the character is new on that island, on its own beach landing
## the way the server washes a new player up (CharacterData.new_for), not at Ashgrove's spawn
## (the island fall phase's bot, basics 2 "the sack on the island in the bot test").
##
## Usage: godot --headless --path game -s tests/bot_test/seed_armed.gd -- --name=x --password=y [--weapon=wooden_club] [--worn-left=2] [--spare=wooden_spear --spare-left=20] [--carry=ash_wood:8,stone:6] [--world=1126:4:3000]


func _init() -> void:
	var args := CliArgs.parse(OS.get_cmdline_user_args())
	var name := str(args.get("name", ""))
	var weapon := str(args.get("weapon", "wooden_club"))
	var carry := carry_from(str(args.get("carry", "")))
	if carry.has("?"):
		printerr("seed: --carry must be <item>:<n>,... of things that can drop in a sack (got %s)" % args.get("carry", ""))
		quit(1)
		return
	if name == "" or (weapon == Weapons.FISTS and carry.is_empty()) or (weapon != Weapons.FISTS and not Weapons.exists(weapon)):
		printerr("seed: need --name and a real --weapon (got %s)" % weapon)
		quit(1)
		return
	var worn_left := int(str(args.get("worn-left", "0")))
	if weapon == Weapons.FISTS:
		if worn_left != 0:
			printerr("seed: bare hands don't wear (got --worn-left=%d)" % worn_left)
			quit(1)
			return
	elif worn_left < 0 or worn_left >= Wear.life(weapon):
		printerr("seed: --worn-left must be 1 to %d (got %d)" % [Wear.life(weapon) - 1, worn_left])
		quit(1)
		return
	var spare := str(args.get("spare", ""))
	var spare_left := int(str(args.get("spare-left", "0")))
	var problem := spare_problem(weapon, spare, spare_left)
	if problem != "":
		printerr("seed: ", problem)
		quit(1)
		return
	var world := str(args.get("world", ""))
	if world != "":
		var cfg := WorldGen.parse(world)
		if int(cfg.gen_version) < WorldGen.ISLAND:
			printerr("seed: --world must be an island, <seed>:<gen>:<size> (got %s)" % world)
			quit(1)
			return
		WorldGen.apply(cfg) # before the character is made: a new one washes up on this island
	var store := PlayerStore.create_from_env(OS.get_environment("AIMMO_DATA_DIR"))
	if store is PgStore:
		(store as PgStore).migrations_dir = Migrator.default_dir()
	if not store.open():
		printerr("seed: could not open storage: ", store.last_error)
		quit(1)
		return
	var lc := name.to_lower()
	var account := store.find_account(lc)
	if account.is_empty():
		account = store.create_account(name, lc, CryptoUtil.hash_password(str(args.get("password", ""))))
	if account.is_empty():
		printerr("seed: could not create account %s: %s" % [name, store.last_error])
		store.close()
		quit(1)
		return
	var ch := store.load_or_create_character(account)
	if ch.is_empty():
		printerr("seed: could not create character %s: %s" % [name, store.last_error])
		store.close()
		quit(1)
		return
	ch.inventory = Sacks.merge(pack_for(weapon, spare), carry)
	ch.hands = ""
	ch.wear = Wear.to_save(wear_for(weapon, worn_left, spare, spare_left))
	if not store.save_character(ch):
		printerr("seed: could not save %s: %s" % [name, store.last_error])
		store.close()
		quit(1)
		return
	var back := store.find_character_by_name(name)
	store.close()
	var inv: Dictionary = back.get("inventory", {})
	var held := HandBar.weapon_for(HandBar.from_save(str(back.get("hands", "")), inv), inv)
	if held != weapon:
		printerr("seed: %s would swing %s, wanted %s (pack %s)" % [name, held, weapon, inv])
		quit(1)
		return
	var w_back := Wear.from_save(str(back.get("wear", "")))
	var left := Wear.life(weapon) - Wear.used(w_back, weapon)
	if worn_left > 0 and left != worn_left:
		printerr("seed: %s's %s came back %d blows from breaking, wanted %d" % [name, weapon, left, worn_left])
		quit(1)
		return
	var spare_note := ""
	if spare != "":
		var s_left := Wear.life(spare) - Wear.used(w_back, spare)
		if s_left != spare_left or not Wear.repair_missing(inv, spare).is_empty():
			printerr("seed: %s's %s came back %d uses from breaking (wanted %d), pack %s" % [name, spare, s_left, spare_left, inv])
			quit(1)
			return
		spare_note = ", a cracked %s (%d uses left) and %s to mend it" % [spare, spare_left, Crafting.needs_text(Wear.repair_cost(spare))]
	for item in carry:
		if Inventory.count(inv, item) != int(carry[item]):
			printerr("seed: %s's pack came back without %d %s: %s" % [name, carry[item], item, inv])
			quit(1)
			return
	var carry_note := (", carrying %s" % carry) if not carry.is_empty() else ""
	if world != "":
		carry_note += ", ashore at (%.0f, %.0f) on %s" % [float(back.get("x", 0.0)), float(back.get("z", 0.0)), world]
	print("seed: armed %s with a %s in hand%s%s%s" % [name, weapon, " (cracked, %d blows left)" % worn_left if worn_left > 0 else "", spare_note, carry_note])
	quit(0)


## Why --spare / --spare-left can't be seeded, or "" (no spare is fine). The spare must be a
## different thing that wears, cracked (Wear.CRACKED_AT) but not broken, so a repair can mend it
## (a broken one is gone), and must not take the weapon's place in hand.
static func spare_problem(weapon: String, spare: String, spare_left: int) -> String:
	if spare == "":
		return ""
	if spare == weapon or not Wear.wears(spare) or not Crafting.is_recipe(spare):
		return "--spare must be another tool or weapon that wears (got %s)" % spare
	if spare_left < 1 or not Wear.cracked(float(spare_left) / float(Wear.life(spare))):
		return "--spare-left must leave the %s cracked, 1 to %d uses (got %d)" % [spare, int(floor(Wear.life(spare) * Wear.CRACKED_AT)), spare_left]
	var bar := HandBar.default_for(pack_for(weapon, spare))
	if HandBar.weapon_for(bar, pack_for(weapon, spare)) != weapon:
		return "a %s would go in hand before the %s" % [spare, weapon]
	return ""


## --carry's things: {item: n}, {} for "", or {"?": 1} for anything that isn't <item>:<n>,...
## of real things that can drop in a sack (Sacks.droppable) in a positive number.
static func carry_from(text: String) -> Dictionary:
	var out := {}
	for part in text.split(",", false):
		var kv := part.strip_edges().split(":")
		if kv.size() != 2 or not kv[1].is_valid_int() or int(kv[1]) <= 0 or not Sacks.droppable(kv[0]):
			return {"?": 1}
		out[kv[0]] = int(kv[1])
	return out


## The seeded pack: the weapon, and the spare with its repair's parts when there is one.
static func pack_for(weapon: String, spare: String) -> Dictionary:
	var inv := {weapon: 1} if weapon != Weapons.FISTS else {}
	if spare != "":
		inv[spare] = 1
		var cost := Wear.repair_cost(spare)
		for part in cost:
			inv[str(part)] = int(cost[part])
	return inv


## The seeded wear: {item: uses so far} for the worn weapon and the spare.
static func wear_for(weapon: String, worn_left: int, spare: String, spare_left: int) -> Dictionary:
	var w := {}
	if worn_left > 0:
		w[weapon] = Wear.life(weapon) - worn_left
	if spare != "":
		w[spare] = Wear.life(spare) - spare_left
	return w
