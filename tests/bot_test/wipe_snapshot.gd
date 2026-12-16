extends SceneTree
## Writes what the store holds after the bot test's wipe phase (run_bot_test.run_wipe), for
## wipe_check.py to judge: the world the store runs now, the rows of the old and the new island
## (world_structures), and for each character named in --names its world, its pack and its
## wipe archive. Nothing is changed.
##
## Opens storage the same way the server does (Postgres from $DATABASE_URL, else the JSON store
## in $AIMMO_DATA_DIR). --old and --new are "<world id>:<seed>:<gen>:<size>" as the wipe
## server's "[structures] world N (spec)" lines name them.
##
## Usage: godot --headless --path game -s tests/bot_test/wipe_snapshot.gd -- --out=<file>
##        --names=a,b --old=1:1126:4:1500 --new=2:123:4:1500
## Prints one "wipe snapshot: ..." line; exits 1 on any problem.


func _init() -> void:
	var args := CliArgs.parse(OS.get_cmdline_user_args())
	var out := str(args.get("out", ""))
	var old := parse_world(str(args.get("old", "")))
	var new := parse_world(str(args.get("new", "")))
	if out == "" or old.is_empty() or new.is_empty():
		printerr("wipe snapshot: need --out, --old and --new")
		quit(1)
		return
	var store := PlayerStore.create_from_env(OS.get_environment("AIMMO_DATA_DIR"))
	if store is PgStore:
		(store as PgStore).migrations_dir = Migrator.default_dir()
	if not store.open():
		printerr("wipe snapshot: could not open storage: ", store.last_error)
		quit(1)
		return
	var snap := take(store, str(args.get("names", "")).split(",", false), old, new)
	store.close()
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		printerr("wipe snapshot: could not write ", out)
		quit(1)
		return
	f.store_string(JSON.stringify(snap))
	f.close()
	print("wipe snapshot: world %d now, %d row(s) on the old island, %d on the new, %d character(s)" % [
		int(snap.current_world.get("id", 0)), snap.old_rows.size(), snap.new_rows.size(), snap.characters.size()])
	quit(0)


## {id, spec} from "<id>:<seed>:<gen>:<size>", {} if it doesn't read.
static func parse_world(s: String) -> Dictionary:
	var parts := s.strip_edges().split(":")
	if parts.size() != 4:
		return {}
	for p in parts:
		if not p.is_valid_int():
			return {}
	return {"id": int(parts[0]), "spec": "%s:%s:%s" % [parts[1], parts[2], parts[3]]}


## {current_world: {id, seed, gen_version, size_m, wipes_at}, old_rows: [kind], new_rows: [kind],
## characters: {name: {world_id, pack, archive: [{world_id, pack}]}}}, JSON-safe, packs as
## items with a count.
static func take(store: PlayerStore, names: PackedStringArray, old: Dictionary, new: Dictionary) -> Dictionary:
	var chars := {}
	for n in names:
		var ch := store.find_character_by_name(n)
		if ch.is_empty():
			continue
		var archive: Array = []
		for a in store.wipe_archive(int(ch.id)):
			archive.append({"world_id": int(a.world_id), "pack": held(a.inventory)})
		chars[n] = {"world_id": int(ch.get("world_id", 0)), "pack": held(Inventory.normalize(ch.get("inventory", {}))),
			"archive": archive}
	return {"current_world": store.current_world(), "old": old, "new": new,
		"old_rows": kinds(store.load_structures(int(old.id), str(old.spec))),
		"new_rows": kinds(store.load_structures(int(new.id), str(new.spec))), "characters": chars}


static func kinds(rows: Array) -> Array:
	var out: Array = []
	for r in rows:
		out.append(str(r.kind))
	return out


static func held(inv: Dictionary) -> Dictionary:
	var out := {}
	for k in inv:
		if int(inv[k]) > 0:
			out[str(k)] = int(inv[k])
	return out
