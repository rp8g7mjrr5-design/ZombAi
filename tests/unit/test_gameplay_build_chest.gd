extends TestCase
## Gameplay: Building 4b, the chest (BuildPieces "chest", Server.chest_request, migration 0015).
## Set down freely near your bench, on the ground or your floor; 20 stacks; only its builder
## opens it, in reach; tools and weapons stay in the pack; its items are saved with its row
## and back after a restart (JsonStore always, PgStore too with DATABASE_URL); it comes down
## only when empty. Plus the client's ChestWindow rows. On Ashgrove; puts the lists back.

const ServerScript := preload("res://server/server.gd")


func _open() -> Vector2:
	for r in range(0, 400):
		var a := float(r) * 0.7
		var p := Vector2(-34.0 + cos(a) * r * 0.5, 30.0 + sin(a) * r * 0.5)
		var ok := true
		for dv in [-1, 0, 1]:
			var q := p + Vector2(0, dv) * BuildPieces.CELL
			var rq := BuildPieces.plan(BuildPieces.new_state(), "t", "foundation", q, 0.0, {"pos": Vector3(p.x, 0, p.y)})
			if not rq.ok or float(rq.piece.legs) > 0.45:
				ok = false
		if ok:
			return p
	check(false, "found an open spot")
	return Vector2.ZERO


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func test_a_chest_goes_down_freely() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := {"pos": Vector3(at.x + 6.0, 0.0, at.y)}
	var st := BuildPieces.new_state()
	var r := BuildPieces.plan(st, "Fern", "chest", at, 0.7, bench, [], Terrain.height(at.x, at.y))
	check(r.ok, "on open ground: %s" % r.reason)
	var c := BuildPieces.add(st, r)
	check((c.at as Vector2).distance_to(at) < 0.001, "right where you aim, off the grid")
	check_near(float(c.y), Terrain.height(at.x, at.y), 0.001, "on the ground")
	check(BuildPieces.base_of(st, "fern").is_empty(), "a chest sets no grid")
	var listed: Dictionary = BuildPieces.list(st)[0]
	check_near(float(listed.turn), 0.7, 0.0001, "turned your way")
	check_eq(BuildPieces.plan(st, "Fern", "chest", at + Vector2(0.4, 0), 0.0, bench).reason, "taken", "not on another chest")
	check_eq(BuildPieces.plan(st, "Fern", "chest", at + Vector2(40, 0), 0.0, bench).reason, "far", "near your bench")
	var boxes := BuildPieces.boxes(listed)
	check(boxes.size() == 1 and bool(boxes[0].top), "solid, and you can stand on it")
	for i in BuildPieces.MAX_CHESTS - 1:
		BuildPieces.add(st, BuildPieces.plan(st, "Fern", "chest", at + Vector2(0, 1.2 * (i + 1)), 0.0, bench))
	check_eq(BuildPieces.plan(st, "Fern", "chest", at + Vector2(3, -3), 0.0, bench).reason, "chests", "only so many each")
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st, "fern"))
	check(back.size() == BuildPieces.MAX_CHESTS and str(back[0].kind) == "chest", "over the wire")
	var mine := BuildPieces.mine_state(back)
	check_eq(BuildPieces.chest_near(mine, "me", Vector3(at.x, c.y, at.y - 1.0)).get("id", -1) != -1, true, "the client finds it")
	_clear()


func test_slots_room_and_what_goes_in() -> void:
	check_eq(BuildPieces.chest_slots({}), 0, "empty")
	var stack := PackGrid.stack_size("stone")
	check_eq(BuildPieces.chest_slots({"stone": stack + 1}), 2, "a stack and one more is two slots")
	check_eq(BuildPieces.chest_room({}, "stone"), BuildPieces.CHEST_SLOTS * stack, "twenty stacks of stone")
	check_eq(BuildPieces.chest_room({"stone": 1}, "stone"), BuildPieces.CHEST_SLOTS * stack - 1, "topping up a stack")
	check(BuildPieces.chest_takes("pine_wood") and not BuildPieces.chest_takes("stone_axe") and not BuildPieces.chest_takes("hammer"),
		"materials yes, tools no")
	var saved := BuildPieces.items_to_save({"stone": 3, "ash_wood": 12})
	check_eq(BuildPieces.items_from_save(saved), {"stone": 3, "ash_wood": 12}, "saved and back")
	check_eq(BuildPieces.items_from_save("junk"), {}, "junk reads as empty")
	check_eq(BuildPieces.items_from_save("{\"bogus\": 4, \"stone\": -2}"), {}, "unknown items and nonsense dropped")


func _stores() -> Array:
	var js := JsonStore.new()
	js.path = "user://test_build_chest_%d/players.json" % Time.get_ticks_usec()
	js.open()
	var out: Array = [js]
	if has_db():
		var pg := PgStore.new()
		pg.url = OS.get_environment("DATABASE_URL")
		pg.migrations_dir = Migrator.default_dir()
		if pg.open():
			out.append(pg)
		else:
			check(false, "postgres opens: %s" % pg.last_error)
	return out


func _server(st: PlayerStore, cfg: String = "") -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = st
	srv.use_world(WorldGen.parse(cfg))
	srv.load_structures()
	return srv


func _login(srv: Node, id: int, name: String) -> Dictionary:
	srv._on_peer_connected(id)
	srv._on_login(id, GameConfig.PROTOCOL_VERSION, name, "hunter22pass")
	return srv.sessions[id].character


func test_the_server_keeps_your_things_in_it() -> void:
	for store in _stores():
		var tag := "pg" if store is PgStore else "json"
		WorldGen.reset()
		var srv := _server(store)
		var who := "Fern%d" % (Time.get_ticks_usec() % 100000)
		var ch := _login(srv, 1, who)
		_login(srv, 2, "Ash%d" % (Time.get_ticks_usec() % 100000))
		var at := _open()
		ch.x = at.x - BuildPieces.CELL * 2.0
		ch.z = at.y
		ch.y = Terrain.height(ch.x, ch.z)
		srv.sessions[1].yaw = 0.0
		var b := Vector3(at.x + 6.0, 0.0, at.y)
		b.y = Terrain.height(b.x, b.z)
		Benches.restore_at(srv.benches, who, b, 0.0)
		check(srv.raise_command(1, "foundation").begins_with("You raise"), "%s: a foundation" % tag)
		check(srv.raise_command(1, "chest").begins_with("You raise a chest"), "%s: a chest beside it" % tag)
		var c: Dictionary = srv.pieces.pieces.values().filter(func(p): return p.kind == "chest")[0]
		var m := BuildPieces.middle(srv.pieces, c)
		check_eq(srv.chest_request(1, "open", "", 0).reason, "no_chest", "%s: out of reach" % tag)
		ch.x = m.x - 1.2
		ch.z = m.z
		ch.y = Terrain.height(ch.x, ch.z)
		var ash: Dictionary = srv.sessions[2].character
		ash.x = ch.x
		ash.y = ch.y
		ash.z = ch.z
		check_eq(srv.chest_request(2, "open", "", 0).reason, "no_chest", "%s: never somebody else's" % tag)
		srv.test_outbox.clear()
		check(srv.chest_request(1, "open", "", 0).ok, "%s: Fern opens it" % tag)
		srv.give_item(1, "stone", 7)
		srv.give_item(1, "stone_axe", 1)
		check_eq(srv.chest_request(1, "put", "stone_axe", 1).reason, "keep", "%s: tools stay in the pack" % tag)
		check(srv.chest_request(1, "put", "stone", 5).ok, "%s: five stone go in" % tag)
		check_eq([Inventory.count(ch.inventory, "stone"), int(c.items.get("stone", 0))], [2, 5], "%s: moved" % tag)
		check(srv.chest_request(1, "take", "stone", 2).ok, "%s: two come back out" % tag)
		check_eq(int(c.items.stone), 3, "%s: three left in" % tag)
		var last: Array = srv.test_outbox.filter(func(o): return int(o[0]) == 1 and str(o[1]) == "s2c_chest")
		check(not last.is_empty() and last.back()[2][1] == {"stone": 3}, "%s: told what it holds" % tag)
		srv.sessions[1].yaw = PI * 0.5 # facing the chest, 1.2 m off
		check_eq(srv.unbuild_request(1).reason, "not_empty", "%s: it won't come down full" % tag)
		# A restart: the stone is still in it.
		var srv2 := _server(store)
		var c2: Array = srv2.pieces.pieces.values().filter(func(p): return p.kind == "chest" and str(p.owner) == who.to_lower())
		check(c2.size() == 1 and c2[0].items == {"stone": 3}, "%s: still in the chest after a restart: %s" % [tag, c2])
		check(srv.chest_request(1, "close", "", 0).ok, "%s: shut" % tag)
		check_eq(int(srv.sessions[1].get("chest", -1)), -1, "%s: nothing open" % tag)
		srv.free()
		srv2.free()
		store.close()
	_clear()


func test_the_window_rows() -> void:
	var rs := ChestWindow.rows({"stone": 3, "stone_axe": 1, "ash_wood": 12}, true)
	check_eq(rs.size(), 3, "a row a stack held")
	var axe: Dictionary = rs.filter(func(r): return r.item == "stone_axe")[0]
	check(not bool(axe.ok), "the axe can't go in")
	check(ChestWindow.rows({"stone_axe": 1}, false)[0].ok, "the chest side always gives back")
	check_eq(ChestWindow.head_text({"stone": 1}), "Chest  1 of 20", "slots used")
	var w := ChestWindow.new()
	w.setup(Theme.new())
	w.on_pack({"stone": 3})
	w.on_chest(4, {"ash_wood": 12})
	check(w.visible and w.chest_id == 4, "opens on s2c_chest")
	check_eq(w.shown(), [["Stone  ×3"], ["Ash Wood  ×12"]], "both sides drawn")
	var moved: Array = []
	w.move_requested.connect(func(op, item, n): moved.append([op, item, n]))
	(w._pack_list.get_child(0) as Button).pressed.emit()
	check_eq(moved, [["put", "stone", 3]], "a click moves the whole stack")
	w.on_chest(-1, {})
	check(not w.visible, "shuts when the server says")
	w.free()
