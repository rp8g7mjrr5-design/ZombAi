extends TestCase
## The bot test's restart check (tests/bot_test/behaviours/qa_restart.gd and
## store_snapshot.gd): what a store snapshot holds, and how a bot in the restarted server
## judges the pieces, benches, place and pack it is sent against it.

const Behaviour := preload("res://tests/bot_test/behaviours/qa_restart.gd")
const Snapshot := preload("res://tests/bot_test/store_snapshot.gd")

const ME := "bot1_6"


## A camp as the restarted server would hold it: our foundation (stone) and chest, and
## someone else's foundation; plus its rows as store_snapshot.take writes them.
func _camp() -> Array:
	var st := BuildPieces.new_state()
	var rows: Array = []
	var specs := [[ME, "foundation", Vector3(10.0, 1.0, 4.0), 1], [ME, "chest", Vector3(11.2, 1.0, 4.6), 0],
		["bot1_2", "foundation", Vector3(-20.0, 0.5, 9.0), 0]]
	for s in specs:
		var p := BuildPieces.restore(st, s[0], s[1], s[2], 0.0)
		check(not p.is_empty(), "%s's %s restores" % [s[0], s[1]])
		if int(s[3]) == 1:
			p.tier = 1
		var at: Vector3 = (BuildPieces.from_wire(BuildPieces.to_wire(st))).filter(func(q): return q.id == p.id)[0].pos
		rows.append({"id": rows.size() + 1, "owner": s[0], "kind": s[1], "tier": s[3], "pos": [at.x, at.y, at.z],
			"turn": 0.0, "hp": 0, "contents": "{\"ash_wood\":2}" if s[1] == "chest" else ""})
	rows.append({"id": 9, "owner": ME, "kind": Benches.ITEM, "tier": 0, "pos": [3.0, 1.1, -2.0], "turn": 0.0, "hp": 0, "contents": ""})
	return [st, rows]


func test_every_saved_piece_is_found_in_the_list_sent() -> void:
	var camp := _camp()
	var list := BuildPieces.from_wire(BuildPieces.to_wire(camp[0], ME))
	check_eq(Behaviour.saved_pieces(camp[1]).size(), 3, "the bench row is not a built piece")
	check_eq(Behaviour.missing_pieces(camp[1], list, ME), [], "nothing missing")


func test_a_lost_piece_a_lost_stone_tier_and_a_wrong_owner_are_each_missing() -> void:
	var camp := _camp()
	var list := BuildPieces.from_wire(BuildPieces.to_wire(camp[0], ME))
	var lost := list.filter(func(p): return p.kind != "chest")
	var miss := Behaviour.missing_pieces(camp[1], lost, ME)
	check_eq(miss.size(), 1, "the chest is missing: %s" % [miss])
	check(str(miss[0]).contains("chest"), str(miss))
	var wood := list.duplicate(true)
	for p in wood:
		p.tier = 0
	check_eq(Behaviour.missing_pieces(camp[1], wood, ME).size(), 1, "our stone foundation came back wood")
	# Seen by someone else, none of it is marked ours: our two rows are missing for them.
	var theirs := BuildPieces.from_wire(BuildPieces.to_wire(camp[0], "bot1_2"))
	check_eq(Behaviour.missing_pieces(camp[1], theirs, ME).size(), 3, "every mine flag is wrong from ME's side")
	check_eq(Behaviour.missing_pieces(camp[1], theirs, "bot1_2"), [], "and right from bot1_2's")


func test_benches_are_matched_by_place() -> void:
	var camp := _camp()
	var b := Benches.new_state()
	Benches.restore_at(b, ME, Vector3(3.0, 1.1, -2.0), 0.0)
	check_eq(Behaviour.missing_benches(camp[1], Benches.from_wire(Benches.to_wire(b))), [], "the bench came back")
	check_eq(Behaviour.missing_benches(camp[1], []).size(), 1, "no benches sent: ours is missing")


func test_own_chest_is_found_by_owner() -> void:
	var camp := _camp()
	check_eq(str(Behaviour.own_chest(camp[1], "Bot1_6").kind), "chest", "names compare as the store keeps them, lower case")
	check(Behaviour.own_chest(camp[1], "bot1_2").is_empty(), "bot1_2 has no chest")
	var want := Inventory.to_wire(BuildPieces.items_from_save(str(Behaviour.own_chest(camp[1], ME).contents)))
	check_eq(Behaviour.pack_problem(want, {"ash_wood": 2}), "", "the chest holds what its row says")
	check(Behaviour.pack_problem(want, {}) != "", "an empty chest is a problem")


func test_place_and_pack() -> void:
	check_eq(Behaviour.pos_problem([1.0, 2.0, 3.0], Vector3(1.0, 2.01, 3.0)), "", "a hundredth of a metre")
	check(Behaviour.pos_problem([1.0, 2.0, 3.0], Vector3(1.5, 2.0, 3.0)) != "", "half a metre off")
	# The snapshot is JSON: counts come back as floats.
	check_eq(Behaviour.pack_problem({"stone": 3.0, "ash_wood": 1.0}, {"stone": 3, "ash_wood": 1}), "")
	check(Behaviour.pack_problem({"stone": 3.0}, {"stone": 2}) != "", "a stone short")


func test_snapshot_reads_structures_and_characters_from_the_store() -> void:
	var dir := "user://test_qa_restart_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	var store := JsonStore.new()
	store.path = dir.path_join("store.json")
	check(store.open(), "store opens")
	var acc := store.create_account(ME, ME, "x")
	var ch := store.load_or_create_character(acc)
	ch.x = 5.0
	ch.y = Terrain.height(5.0, -1.0) # a character is saved settled on the ground
	ch.z = -1.0
	ch.inventory = {"stone": 3}
	check(store.save_character(ch), "character saved")
	var spec := Snapshot.world_spec()
	var sid := store.add_structure(0, spec, {"owner": ME, "kind": "chest", "pos": Vector3(1, 2, 3), "turn": 0.5, "hp": 40})
	store.set_structure_contents(sid, "{\"ash_wood\":2}")
	store.add_structure(0, "other:world", {"owner": ME, "kind": "foundation", "pos": Vector3.ZERO})
	var snap := Snapshot.take(store, PackedStringArray([ME, "nobody"]))
	check_eq(snap.world, spec)
	check_eq(snap.bench_kind, Benches.ITEM, "restart_check.py counts benches by this kind")
	check_eq(snap.structures.size(), 1, "only this world's rows")
	check_eq(snap.structures[0].contents, "{\"ash_wood\":2}")
	check_eq(snap.structures[0].pos, [1.0, 2.0, 3.0])
	check_eq(snap.characters.keys(), [ME], "a name with no character is left out")
	check_eq(snap.characters[ME].pos, [5.0, float(Terrain.height(5.0, -1.0)), -1.0])
	check_eq(snap.characters[ME].pack, {"stone": 3})
	check(JSON.parse_string(JSON.stringify(snap)) is Dictionary, "writes as JSON")
	DirAccess.remove_absolute(store.path)
	DirAccess.remove_absolute(dir)
