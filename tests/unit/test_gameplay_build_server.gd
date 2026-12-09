extends TestCase
## Gameplay: Building 3 on the server: the hammer recipe, build_request's checks (a hammer,
## the cost, your reach, the rules), the cost taken from the pack, the piece saved as a world
## structure and back at a restart, s2c_pieces to everyone with each one's own pieces marked,
## and the hidden /raise bot command. On Ashgrove with a JsonStore; puts the lists back.

const ServerScript := preload("res://server/server.gd")


func _store() -> JsonStore:
	var st := JsonStore.new()
	st.path = "user://test_build_server_%d/players.json" % Time.get_ticks_usec()
	st.open()
	return st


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


## An open flat spot on Ashgrove a foundation fits, with its neighbours.
func _open() -> Vector2:
	for r in range(0, 400):
		var a := float(r) * 0.7
		var p := Vector2(-34.0 + cos(a) * r * 0.5, 30.0 + sin(a) * r * 0.5)
		var ok := true
		for dv in [0, 1]:
			var q := p + Vector2(0, dv) * BuildPieces.CELL
			var rq := BuildPieces.plan(BuildPieces.new_state(), "t", "foundation", q, 0.0, {"pos": Vector3(p.x, 0, p.y)})
			if not rq.ok or float(rq.piece.legs) > 0.45:
				ok = false
		if ok:
			return p
	check(false, "found an open spot")
	return Vector2.ZERO


## Stands `id` two cells to the -x side of `at` facing +z (yaw 0; /raise builds to your right,
## +x), with their own bench 6 m to the other side of it.
func _ready_to_build(srv: Node, id: int, at: Vector2) -> void:
	var ch: Dictionary = srv.sessions[id].character
	ch.x = at.x - BuildPieces.CELL * 2.0
	ch.z = at.y
	ch.y = Terrain.height(ch.x, ch.z)
	srv.sessions[id].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, str(ch.name), b, 0.0)


func _sent(srv: Node, id: int, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if int(m[0]) == id and str(m[1]) == method:
			out.append(m[2])
	return out


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func test_the_hammer_is_a_hand_recipe() -> void:
	check(Inventory.is_item("hammer") and Inventory.ONE_ONLY.has("hammer"), "a real item you carry one of")
	check(Crafting.RECIPES.has("hammer") and not bool(Crafting.RECIPES.hammer.bench), "made in your hands")
	check(Crafting.RECIPE_ORDER.has("hammer"), "listed")
	check_eq(Crafting.WORDS.get("hammer", ""), "hammer", "typed as hammer")
	check(PackGrid.SHAPES.has("hammer") and Burden.KG.has("hammer"), "it has a shape and a weight")
	check(ItemIcons.has_icon("hammer"), "drawn")


func test_build_request_checks_then_builds_and_saves() -> void:
	WorldGen.reset()
	var st := _store()
	var srv := _server(st)
	var ch := _login(srv, 1, "Fern")
	var at := _open()
	_ready_to_build(srv, 1, at)
	check_eq(srv.build_request(1, "foundation", at.x, at.y, 0.0).reason, "no_hammer", "a hammer first")
	srv.give_item(1, "hammer", 1)
	check_eq(srv.build_request(1, "foundation", at.x, at.y, 0.0).reason, "cost", "then the timber")
	srv.give_item(1, "pine_wood", 10)
	srv.give_item(1, "stone", 2)
	check_eq(srv.build_request(1, "foundation", at.x + 12.0, at.y, 0.0).reason, "reach", "not out of reach")
	check_eq(srv.build_request(1, "tower", at.x, at.y, 0.0).reason, "kind", "only real pieces")
	check_eq(srv.build_request(1, "wall", at.x, at.y, 0.0).reason, "no_support", "the rules apply")
	srv.test_outbox.clear()
	var r: Dictionary = srv.build_request(1, "foundation", at.x, at.y, 0.0)
	check(r.ok, "a foundation goes up: %s" % r.text)
	check_eq([Inventory.count(ch.inventory, "pine_wood"), Inventory.count(ch.inventory, "stone")], [6, 0], "4 pine and 2 stone taken")
	check_eq(Inventory.count(ch.inventory, "hammer"), 1, "the hammer stays")
	check_eq(BuildPieces.placed.size(), 1, "published for the solids")
	var sent := _sent(srv, 1, "s2c_pieces")
	check_eq(sent.size(), 1, "the builder is told")
	if sent.size() == 1:
		var back := BuildPieces.from_wire(sent[0][0])
		check(back.size() == 1 and bool(back[0].mine), "marked as theirs")
	# A wall on its edge, then a restart: both come back in place.
	var w: Dictionary = srv.build_request(1, "wall", at.x, at.y + 1.4, 0.0)
	check(w.ok, "a wall on it: %s" % w.text)
	var before := BuildPieces.list(srv.pieces)
	var srv2 := _server(st)
	var after := BuildPieces.list(srv2.pieces)
	check_eq(after.size(), 2, "both stand after a restart")
	for i in mini(before.size(), after.size()):
		check_eq(after[i].kind, before[i].kind, "same kind")
		check((after[i].pos as Vector3).distance_to(before[i].pos) < 0.01, "same place")
	check_near(float(after[0].legs), float(before[0].legs), 0.01, "the foundation's legs worked out again")
	srv.free()
	srv2.free()
	_clear()


func test_everyone_sees_whose_is_whose() -> void:
	WorldGen.reset()
	var srv := _server(_store())
	_login(srv, 1, "Fern")
	_login(srv, 2, "Ash")
	var at := _open()
	_ready_to_build(srv, 1, at)
	srv.test_outbox.clear()
	check_eq(srv.raise_command(1, ""), "You raise a foundation (1 pieces standing).", "/raise builds through the real path")
	check_eq(srv.raise_command(1, "wall"), "You raise a wall (2 pieces standing).", "a wall on its edge")
	check_eq(srv.raise_command(1, "doorway"), "You raise a doorway (3 pieces standing).", "a doorway on the other")
	check_eq(srv.raise_command(1, "floor"), "You raise a floor (4 pieces standing).", "a floor held by them")
	check_eq(Inventory.count(srv.sessions[1].character.inventory, "hammer"), 0, "the loaned hammer is taken back")
	var to_ash := _sent(srv, 2, "s2c_pieces")
	check_eq(to_ash.size(), 4, "the other player is told of each")
	if to_ash.size() == 4:
		var back := BuildPieces.from_wire(to_ash[3][0])
		check(back.size() == 4 and not back.any(func(b): return bool(b.mine)), "none of them theirs")
	# A newcomer gets the list at login.
	srv.test_outbox.clear()
	_login(srv, 3, "Rue")
	check_eq(_sent(srv, 3, "s2c_pieces").size(), 1, "sent at login")
	srv.free()
	_clear()
