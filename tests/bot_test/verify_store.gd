extends SceneTree

const GatherLedger := preload("res://tests/bot_test/gather_ledger.gd")
const ToolGate := preload("res://tests/bot_test/tool_gate.gd")
## Opens storage the same way the server does and checks each bot's saved position
## matches what the bot last saw. Run by run_bot_test.py after the server has stopped.
## Each expected entry is [x, y, z] (old form) or {"pos": [x, y, z], "pack": {item: n}}: then
## the saved inventory must also hold exactly the pack the bot last got in s2c_inventory.
## With "old_xp_kept": {skill: xp} the saved character must still hold exactly that XP from the
## retired leveling system (nothing earns or reads it, but old player data is never lost).


func _init() -> void:
	var args := CliArgs.parse(OS.get_cmdline_user_args())
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("expected", ""))))
	var store := PlayerStore.create_from_env(OS.get_environment("AIMMO_DATA_DIR"))
	if store is PgStore:
		(store as PgStore).migrations_dir = Migrator.default_dir()
	if not store.open():
		printerr("verify: could not open storage: ", store.last_error)
		quit(1)
		return
	clear_nodes()
	var bad := 0
	for bot_name in expected:
		var entry: Variant = expected[bot_name]
		var e: Array = entry.pos if entry is Dictionary else entry
		var ch := store.find_character_by_name(bot_name)
		if ch.is_empty():
			printerr("verify: %s has no saved character" % bot_name)
			bad += 1
			continue
		var got := Vector3(ch.x, ch.y, ch.z)
		var want := Vector3(e[0], e[1], e[2])
		# Loading settles a character on what stands under it (CharacterData.normalize), and
		# nothing built is loaded here: one last seen on a built floor or foundation comes back
		# on the ground under the same spot. The server loads what stands first, so in the game
		# it stands where it was.
		var ground := Terrain.height(want.x, want.z)
		var on_built := want.y > ground + 0.01 and absf(got.y - ground) <= 0.01 \
			and want.y - ground <= BuildPieces.LEGS_MAX + BuildPieces.LIFT + BuildPieces.WALL_H + 0.1
		if on_built and Vector2(got.x, got.z).distance_to(Vector2(want.x, want.z)) <= 0.05:
			print("verify: %s was last on something built (%.2f m up); saved over the same spot" % [bot_name, want.y - ground])
		elif got.distance_to(want) > 0.05:
			printerr("verify: %s saved at %s but was last at %s" % [bot_name, got, want])
			bad += 1
			continue
		if entry is Dictionary and entry.has("pack"):
			var saved := Inventory.to_wire(Inventory.normalize(ch.get("inventory", {})))
			var seen := Inventory.to_wire(Inventory.normalize(entry.pack))
			# A gather of ours still running at the hang-up may have paid out on the server
			# after the last s2c_inventory got through (see GatherLedger.reconnect_problem).
			var running := int(entry.get("running_node", -1))
			var amount := int(entry.get("running_amount", 0))
			var why := GatherLedger.reconnect_problem(seen, saved, running, amount)
			if why == "in_flight":
				print("verify: %s's last gather paid out as it logged off (%s)" % [bot_name, GatherLedger.pack_diff(seen, saved)])
			elif why != "":
				printerr("verify: %s saved pack %s but the server last told the bot %s" % [bot_name, saved, seen])
				bad += 1
				continue
		if entry is Dictionary and entry.has("old_xp_kept"):
			var why := ToolGate.old_xp_problem(entry.old_xp_kept, ch.get("skills", {}))
			if why != "":
				printerr("verify: %s %s" % [bot_name, why])
				bad += 1
	store.close()
	print("verify: %d/%d characters persisted correctly (position, pack and old XP)" % [expected.size() - bad, expected.size()])
	quit(0 if bad == 0 else 1)


## Puts every resource node out of the way. Loading settles a character clear of what stands
## (CharacterData.normalize), and this process never saw the gathering: a tree the server knew was
## felled would stand here again and push whoever was saved on its stump (CI 2026-12-23, main red:
## 5 cm off). Nobody is saved inside a node that stood, so no position needs one to check it.
static func clear_nodes() -> void:
	MoveSolids.set_nodes_down(range(ResourceNodes.count()))
