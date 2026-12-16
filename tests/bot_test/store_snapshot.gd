extends SceneTree
## Writes what the store holds for the bot test's restart check (run_bot_test.run_restart):
## every world structure of this server's world (benches, built pieces, chests with what is in
## them) and the saved position and pack of each character named in --names. Run once after
## the main server stops and again after the restarted server stops; the two files must agree.
##
## Opens storage the same way the server does (Postgres from $DATABASE_URL, else the JSON store
## in $AIMMO_DATA_DIR) and reads the world the way Server.structures_world does: the world spec
## from AIMMO_WORLD, world id 0 (the bot test's main server runs without wipes).
##
## Usage: godot --headless --path game -s tests/bot_test/store_snapshot.gd -- --out=<file> --names=a,b
## Prints one "snapshot: ..." line; exits 1 on any problem.


func _init() -> void:
	var args := CliArgs.parse(OS.get_cmdline_user_args())
	var out := str(args.get("out", ""))
	if out == "":
		printerr("snapshot: need --out")
		quit(1)
		return
	WorldGen.apply(WorldGen.parse(OS.get_environment("AIMMO_WORLD")))
	var store := PlayerStore.create_from_env(OS.get_environment("AIMMO_DATA_DIR"))
	if store is PgStore:
		(store as PgStore).migrations_dir = Migrator.default_dir()
	if not store.open():
		printerr("snapshot: could not open storage: ", store.last_error)
		quit(1)
		return
	var snap := take(store, str(args.get("names", "")).split(",", false))
	store.close()
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		printerr("snapshot: could not write ", out)
		quit(1)
		return
	f.store_string(JSON.stringify(snap))
	f.close()
	print("snapshot: %d structure(s), %d character(s)" % [snap.structures.size(), snap.characters.size()])
	quit(0)


## The world spec this process's WorldGen holds, as Server.structures_world writes it.
static func world_spec() -> String:
	var cfg := WorldGen.config()
	return "%d:%d:%d" % [int(cfg.seed), int(cfg.gen_version), roundi(float(cfg.size_m))]


## {world, bench_kind, structures: [{id, owner, kind, tier, pos, turn, hp, contents}],
## characters: {name: {pos, pack}}}
## with JSON-safe values (positions as [x, y, z], packs in Inventory.to_wire form).
static func take(store: PlayerStore, names: PackedStringArray) -> Dictionary:
	var spec := world_spec()
	var rows: Array = []
	for st in store.load_structures(0, spec):
		var p: Vector3 = st.pos
		rows.append({"id": int(st.id), "owner": str(st.owner), "kind": str(st.kind), "tier": int(st.tier),
			"pos": [p.x, p.y, p.z], "turn": float(st.turn), "hp": int(st.hp), "contents": str(st.get("contents", ""))})
	rows.sort_custom(func(a, b): return int(a.id) < int(b.id))
	var chars := {}
	for n in names:
		var ch := store.find_character_by_name(n)
		if ch.is_empty():
			continue
		chars[n] = {"pos": [float(ch.x), float(ch.y), float(ch.z)],
			"pack": Inventory.to_wire(Inventory.normalize(ch.get("inventory", {})))}
	return {"world": spec, "bench_kind": Benches.ITEM, "structures": rows, "characters": chars}
