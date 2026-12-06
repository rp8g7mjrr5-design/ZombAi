extends SceneTree
## Seeds the night phase's armed bot before the night server starts (run_bot_test.py, qa "armed
## nights"): an account and character named --name with password --password, carrying one
## --weapon (default wooden_club, the first weapon a player makes at the bench) and nothing
## else, with no hand bar saved, so HandBar.default_for puts the weapon in hand exactly the way
## it does for any returning player. Opens storage the same way the server does (Postgres from
## $DATABASE_URL, else the JSON store in $AIMMO_DATA_DIR). Prints one "seed: armed ..." line;
## exits 1 on any problem. With --worn-left=N the weapon is saved worn (Wear, characters.wear), N
## landed blows from breaking, the way a long-used club comes back after a restart (Combat 6,
## "wear in the night skirmish").
##
## Usage: godot --headless --path game -s tests/bot_test/seed_armed.gd -- --name=x --password=y [--weapon=wooden_club] [--worn-left=2]


func _init() -> void:
	var args := CliArgs.parse(OS.get_cmdline_user_args())
	var name := str(args.get("name", ""))
	var weapon := str(args.get("weapon", "wooden_club"))
	if name == "" or weapon == Weapons.FISTS or not Weapons.exists(weapon):
		printerr("seed: need --name and a real --weapon (got %s)" % weapon)
		quit(1)
		return
	var worn_left := int(str(args.get("worn-left", "0")))
	if worn_left < 0 or worn_left >= Wear.life(weapon):
		printerr("seed: --worn-left must be 1 to %d (got %d)" % [Wear.life(weapon) - 1, worn_left])
		quit(1)
		return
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
	ch.inventory = {weapon: 1}
	ch.hands = ""
	ch.wear = Wear.to_save({weapon: Wear.life(weapon) - worn_left}) if worn_left > 0 else ""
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
	var left := Wear.life(weapon) - Wear.used(Wear.from_save(str(back.get("wear", ""))), weapon)
	if worn_left > 0 and left != worn_left:
		printerr("seed: %s's %s came back %d blows from breaking, wanted %d" % [name, weapon, left, worn_left])
		quit(1)
		return
	print("seed: armed %s with a %s in hand%s" % [name, weapon, " (cracked, %d blows left)" % worn_left if worn_left > 0 else ""])
	quit(0)
