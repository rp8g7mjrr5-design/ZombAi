extends TestCase
## Gameplay: Building 2, the world structures table (migration 0014; PlayerStore
## load_structures, add_structure, remove_structure). Workbenches belong to the world: they
## stand at server start whoever is online, a moved one is marked removed (never deleted), an
## old save's bench moves in at its owner's login, and a wipe's new world starts with none.
## JsonStore always; PgStore too when DATABASE_URL is set. Puts the world back to Ashgrove.

const ServerScript := preload("res://server/server.gd")


func _json(tag: String) -> JsonStore:
	var st := JsonStore.new()
	st.path = "user://test_structures_%s_%d/players.json" % [tag, Time.get_ticks_usec()]
	st.open()
	return st


func _stores() -> Array:
	var out: Array = [_json("store")]
	if has_db():
		var pg := PgStore.new()
		pg.url = OS.get_environment("DATABASE_URL")
		pg.migrations_dir = Migrator.default_dir()
		if pg.open():
			out.append(pg)
		else:
			check(false, "postgres opens: %s" % pg.last_error)
	return out


func _server(st: PlayerStore) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = st
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	return srv


func _login(srv: Node, id: int, name: String) -> Dictionary:
	srv._on_peer_connected(id)
	srv._on_login(id, GameConfig.PROTOCOL_VERSION, name, "hunter22pass")
	check(srv.sessions.has(id) and srv.sessions[id].logged_in, "%s logged in" % name)
	return srv.sessions[id].character


## Somewhere open on Ashgrove a bench can go, facing it.
func _stand_open(srv: Node, id: int) -> void:
	var ch: Dictionary = srv.sessions[id].character
	for r in range(0, 40):
		var at := Vector3(-30.0 + r * 3.0, 0.0, 28.0 - r)
		at.y = Terrain.height(at.x, at.z)
		var front := Benches.spot_in_front(at, 0.0)
		if Benches.check_spot(srv.benches, str(ch.name), front) == "":
			ch.x = at.x
			ch.y = at.y
			ch.z = at.z
			srv.sessions[id].yaw = 0.0
			return
	check(false, "found an open spot")


func test_the_store_keeps_structures_per_world() -> void:
	for st in _stores():
		var tag := "%s %d" % ["pg" if st is PgStore else "json", Time.get_ticks_usec()]
		var world := "test:%d" % Time.get_ticks_usec()
		var a: int = st.add_structure(0, world, {"owner": "fern", "kind": "workbench", "pos": Vector3(1.5, 2.0, -3.25), "turn": 0.7})
		var b: int = st.add_structure(0, world, {"owner": "ash", "kind": "workbench", "pos": Vector3(9.0, 1.0, 4.0), "turn": -1.2, "tier": 1, "hp": 400})
		check(a >= 0 and b > a, "%s: two rows recorded (%d, %d): %s" % [tag, a, b, st.last_error])
		var rows: Array = st.load_structures(0, world)
		check_eq(rows.size(), 2, "%s: both load" % tag)
		if rows.size() == 2:
			check_eq(rows[0].owner, "fern", "%s: oldest first" % tag)
			check((rows[0].pos as Vector3).is_equal_approx(Vector3(1.5, 2.0, -3.25)), "%s: where it stood" % tag)
			check_near(float(rows[0].turn), 0.7, 0.0001, "%s: turned as it was" % tag)
			check_eq([rows[1].tier, rows[1].hp], [1, 400], "%s: tier and hit points kept" % tag)
		check(st.load_structures(0, world + "x").is_empty(), "%s: another world spec sees none" % tag)
		check(st.load_structures(7, world).is_empty(), "%s: another world id sees none" % tag)
		check(st.remove_structure(a), "%s: taken away" % tag)
		check(st.remove_structure(a), "%s: twice is fine" % tag)
		rows = st.load_structures(0, world)
		check_eq(rows.size(), 1, "%s: a removed one stops loading" % tag)
		st.close()


func test_a_bench_stands_whoever_is_online() -> void:
	WorldGen.reset()
	var st := _json("srv")
	var srv := _server(st)
	var ch := _login(srv, 1, "Fern")
	_stand_open(srv, 1)
	srv.give_item(1, Benches.ITEM, 1)
	var r: Dictionary = srv.bench_request(1)
	check(r.ok, "set down: %s" % [r])
	check_eq(str(ch.bench), "", "it is the world's now, not the character's")
	var w: Array = srv.structures_world()
	check_eq(st.load_structures(int(w[0]), str(w[1])).size(), 1, "one row standing")
	var first: Dictionary = Benches.owned_by(srv.benches, "fern")
	# Moved: the old row is marked removed, the new one stands.
	ch.x += 12.0
	ch.z -= 9.0
	ch.y = Terrain.height(ch.x, ch.z)
	_stand_open(srv, 1)
	srv.give_item(1, Benches.ITEM, 1)
	r = srv.bench_request(1)
	check(r.ok and r.text == srv.BENCH_MOVED_TEXT, "moved: %s" % [r])
	var rows: Array = st.load_structures(int(w[0]), str(w[1]))
	check_eq(rows.size(), 1, "still one standing after a move")
	check(int(rows[0].id) != int(first.get("sid", -1)), "the new one")
	var at: Vector3 = Benches.owned_by(srv.benches, "fern").pos
	srv._save_all()
	srv.free()
	# A restart with nobody online: it stands.
	var again := _server(st)
	check(again.sessions.is_empty(), "nobody is online")
	check_eq(Benches.count(again.benches), 1, "the bench stands anyway")
	check((Benches.owned_by(again.benches, "fern").pos as Vector3).distance_to(at) < 0.01, "where it was")
	check(Crafting.near_bench(at), "and works as a bench for anyone")
	_login(again, 2, "Ash")
	check(again.test_outbox.any(func(m): return m[0] == 2 and m[1] == "s2c_benches"), "a newcomer is sent it")
	again.free()
	st.close()
	Benches.publish([])


func test_an_old_saves_bench_moves_in() -> void:
	WorldGen.reset()
	var st := _json("old")
	var srv := _server(st)
	var ch := _login(srv, 1, "Bramble")
	_stand_open(srv, 1)
	var spot := Benches.spot_in_front(CharacterData.position(ch), 0.0)
	srv._on_peer_disconnected(1)
	srv.free()
	# A character saved before Building 2: the bench is on the character.
	var saved := st.find_character_by_name("Bramble")
	saved.bench = Benches.to_save({"pos": spot, "rot": 0.5})
	check(st.save_character(saved), "an old-style save")
	var again := _server(st)
	check_eq(Benches.count(again.benches), 0, "not in the world's table yet")
	var back := _login(again, 1, "Bramble")
	check_eq(Benches.count(again.benches), 1, "back when its owner logs in, as before")
	check_eq(str(back.bench), "", "and moved into the world's table")
	again._save_all()
	again._on_peer_disconnected(1)
	again.free()
	var third := _server(st)
	check_eq(Benches.count(third.benches), 1, "from then on it stands whoever is online")
	third.free()
	st.close()
	Benches.publish([])


func test_a_new_world_starts_with_none() -> void:
	WorldGen.reset()
	var st := _json("wipe")
	var srv := _server(st)
	srv.world_record = {"id": 4}
	var w: Array = srv.structures_world()
	check_eq(int(w[0]), 4, "a wiping server keys them by its world id")
	st.add_structure(4, str(w[1]), {"owner": "fern", "kind": "workbench", "pos": Benches.spot_in_front(Vector3(-30, 0, 28), 0.0), "turn": 0.0})
	srv.load_structures()
	check_eq(Benches.count(srv.benches), 1, "world 4's bench stands on world 4")
	srv.world_record = {"id": 5}
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	check_eq(Benches.count(srv.benches), 0, "the next world starts with none")
	check_eq(st.load_structures(4, str(w[1])).size(), 1, "and the old world's row is kept")
	srv.free()
	st.close()
	Benches.publish([])
