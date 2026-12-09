extends TestCase
## Gameplay: Building 4, doors and taking pieces down (BuildPieces, Server.door_request and
## unbuild_request). A door hangs in a doorway and only its builder opens it; shut it is solid,
## open you walk through. A piece comes down only once nothing leans on it, with everything
## back within a minute and half after, its row marked removed. On Ashgrove; puts lists back.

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


func _bench(at: Vector2) -> Dictionary:
	return {"pos": Vector3(at.x + 6.0, Terrain.height(at.x + 6.0, at.y), at.y)}


func _build(state: Dictionary, kind: String, aim: Vector2, bench: Dictionary) -> Dictionary:
	var r := BuildPieces.plan(state, "Fern", kind, aim, 0.0, bench)
	check(r.ok, "%s at %s: %s" % [kind, aim, r.reason])
	return BuildPieces.add(state, r) if r.ok else {}


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


## A foundation at `at` with a doorway on its -v edge and a wall on its +v edge.
func _hut(st: Dictionary, at: Vector2, bench: Dictionary) -> Dictionary:
	var ax := BuildPieces.axes(0.0)
	return {
		"f": _build(st, "foundation", at, bench),
		"wall": _build(st, "wall", at + ax[1] * 1.3, bench),
		"doorway": _build(st, "doorway", at - ax[1] * 1.3, bench),
	}


func test_a_door_hangs_in_a_doorway_and_swings() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	var h := _hut(st, at, bench)
	var ax := BuildPieces.axes(0.0)
	check_eq(BuildPieces.plan(st, "Fern", "door", at + ax[1] * 1.3, 0.0, bench).reason, "no_doorway", "not in a wall")
	var door := _build(st, "door", at - ax[1] * 1.3, bench)
	check_near(float(door.y), float(h.doorway.y), 0.001, "at the doorway's foot")
	check_eq(BuildPieces.plan(st, "Fern", "door", at - ax[1] * 1.6, 0.0, bench).reason, "taken", "one door a doorway")
	var listed: Dictionary = BuildPieces.list(st).filter(func(p): return p.kind == "door")[0]
	var shut := BuildPieces.boxes(listed)
	check_eq(shut.size(), 1, "shut: one slab")
	# Walking through the doorway's middle: stopped while shut, through once open.
	var mid := Vector2(listed.pos.x, listed.pos.z)
	var p := Vector3(mid.x, float(listed.pos.y), mid.y)
	check(MoveSolids.overlaps(shut[0], p, MoveSolids.BODY_RADIUS), "the shut door fills the opening")
	listed.open = true
	var swung := BuildPieces.boxes(listed)
	check(not MoveSolids.overlaps(swung[0], p, MoveSolids.BODY_RADIUS), "open, the way is clear")
	# Over the wire, open or shut.
	st.pieces[door.id].open = true
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st, "fern"))
	var d: Dictionary = back.filter(func(q): return q.kind == "door")[0]
	check(bool(d.open) and float(d.legs) == 0.0, "open on the wire, and no legs")
	check(bool(BuildPieces.mine_state(back).pieces.values().filter(func(q): return q.kind == "door")[0].get("open", false)), "the client's own copy knows it is open")
	check_eq(BuildPieces.door_near(st, "Fern", Vector3(mid.x, p.y, mid.y - 1.0)).get("id", -1), door.id, "in reach")
	check(BuildPieces.door_near(st, "Ash", Vector3(mid.x, p.y, mid.y)).is_empty(), "nobody else's")
	check(BuildPieces.door_near(st, "Fern", Vector3(mid.x + 6.0, p.y, mid.y)).is_empty(), "not from across the camp")
	_clear()


func test_only_what_nothing_leans_on_comes_down() -> void:
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	var h := _hut(st, at, bench)
	var door := _build(st, "door", at - BuildPieces.axes(0.0)[1] * 1.3, bench)
	var lid := _build(st, "floor", at, bench)
	var ax := BuildPieces.axes(0.0)
	var f2 := _build(st, "foundation", at + ax[1] * 3.0, bench)
	var lid2 := _build(st, "floor", at + ax[1] * 3.0, bench) # held by the shared wall
	check(not BuildPieces.can_remove(st, h.f.id), "the foundation holds the walls")
	check(not BuildPieces.can_remove(st, h.doorway.id), "the doorway holds the door")
	check(BuildPieces.can_remove(st, door.id), "the door comes down")
	check(BuildPieces.can_remove(st, h.wall.id), "the doorway still holds the first floor, and it the second")
	check(BuildPieces.can_remove(st, lid.id), "a floor comes down")
	check(BuildPieces.can_remove(st, f2.id), "the shared wall still stands on the first foundation")
	BuildPieces.remove(st, door.id)
	check(BuildPieces.can_remove(st, h.doorway.id), "the door gone, the wall alone holds the floors")
	BuildPieces.remove(st, h.wall.id)
	check(not BuildPieces.can_remove(st, h.doorway.id), "now the doorway holds both floors")
	check(not BuildPieces.can_remove(st, lid.id), "and the first floor holds the second")
	check(BuildPieces.can_remove(st, lid2.id), "the second comes down")
	check(BuildPieces.can_remove(st, f2.id), "with the wall gone, nothing stands on the second foundation")
	# Taking pieces down in a good order leaves nothing, and forgets the grid.
	for id in [lid2.id, lid.id, h.doorway.id, f2.id, h.f.id]:
		check(BuildPieces.can_remove(st, id), "piece %d comes down in turn" % id)
		BuildPieces.remove(st, id)
	check(st.pieces.is_empty() and BuildPieces.base_of(st, "fern").is_empty(), "all gone, grid forgotten")
	_clear()


func test_refunds_and_aiming() -> void:
	check_eq(BuildPieces.refund("foundation", 10.0), {"pine_wood": 4, "stone": 2}, "all back within a minute")
	check_eq(BuildPieces.refund("foundation", 61.0), {"pine_wood": 2, "stone": 1}, "half after")
	check_eq(BuildPieces.refund("doorway", INF), {"pine_wood": 1}, "half rounds down; a piece from before a restart is old")
	WorldGen.reset()
	var at := _open()
	var bench := _bench(at)
	var st := BuildPieces.new_state()
	var h := _hut(st, at, bench)
	var ax := BuildPieces.axes(0.0)
	var y := float(h.f.y)
	var inside := Vector3(at.x, y, at.y)
	check_eq(BuildPieces.target(st, "fern", inside, 0.0).get("id", -1), h.wall.id, "inside, facing the wall: the wall")
	check_eq(BuildPieces.target(st, "fern", inside, PI).get("id", -1), h.doorway.id, "facing the open doorway: its lintel")
	var out: Vector2 = at - ax[0] * 2.5
	check_eq(BuildPieces.target(st, "fern", Vector3(out.x, Terrain.height(out.x, out.y), out.y), PI * 0.5).get("id", -1), h.f.id,
		"outside, facing its bare side: the foundation, at your knees")
	check(BuildPieces.target(st, "ash", inside, 0.0).is_empty(), "never somebody else's")
	check(BuildPieces.target(st, "fern", Vector3(out.x, y, out.y), -PI * 0.5).is_empty(), "facing away: nothing")
	_clear()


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
	return srv.sessions[id].character


func test_the_server_opens_doors_and_takes_pieces_down() -> void:
	WorldGen.reset()
	var store := JsonStore.new()
	store.path = "user://test_build_doors_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv := _server(store)
	var ch := _login(srv, 1, "Fern")
	_login(srv, 2, "Ash")
	var at := _open()
	ch.x = at.x - BuildPieces.CELL * 2.0
	ch.z = at.y
	ch.y = Terrain.height(ch.x, ch.z)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	for k in ["foundation", "doorway", "door"]:
		check(srv.raise_command(1, k).begins_with("You raise a %s" % k), "raised a %s" % k)
	var door: Dictionary = srv.pieces.pieces.values().filter(func(p): return p.kind == "door")[0]
	var m := BuildPieces.middle(srv.pieces, door)
	# Ash can't open Fern's door; Fern can, and shut it again.
	var ash: Dictionary = srv.sessions[2].character
	ash.x = m.x
	ash.y = m.y
	ash.z = m.z - 1.0
	check_eq(srv.door_request(2).reason, "no_door", "not Ash's door")
	ch.x = m.x
	ch.z = m.z - 1.2
	ch.y = Terrain.height(ch.x, ch.z)
	check_eq(srv.door_request(1).reason, "open", "Fern opens it")
	check(bool(BuildPieces.placed.filter(func(p): return p.kind == "door")[0].open), "published open")
	check_eq(srv.door_request(1).reason, "shut", "and shuts it")
	# Take the doorway down first: refused, the door hangs in it. Facing it from outside.
	srv.sessions[1].yaw = 0.0
	ch.z = m.z - BuildPieces.CELL * 0.6
	ch.y = Terrain.height(ch.x, ch.z)
	var r: Dictionary = srv.unbuild_request(1)
	check(r.ok, "the door comes down: %s" % r.text)
	check_eq(r.text, "You take down the door: 2 ash wood, 2 plant fibre back.", "all back within a minute")
	check_eq(Inventory.count(ch.inventory, "ash_wood"), 2, "in the pack")
	srv.test_now = 1000.0
	ch.x = m.x + 1.0 # facing one of the doorway's posts, not the gap where the door was
	var r2: Dictionary = srv.unbuild_request(1)
	check_eq(r2.text, "You take down the doorway: 1 pine wood back.", "half after a minute")
	# A restart: what came down stays down.
	var srv2 := _server(store)
	check_eq(srv2.pieces.pieces.size(), 1, "only the foundation stands after a restart")
	srv.free()
	srv2.free()
	_clear()


## Found by the bot test on main: a hut up a rise, its door's foot over 2 m above the ground
## outside. E still reaches the door from there, but never one a storey up.
func test_a_door_up_a_rise_opens_from_below() -> void:
	var st := BuildPieces.new_state()
	var top := 10.0
	BuildPieces.restore(st, "fern", "foundation", Vector3(0, top, 0), 0.0, 2.5)
	var ax := BuildPieces.axes(0.0)
	var edge: Vector2 = -(ax[1] as Vector2) * 1.5
	BuildPieces.restore(st, "fern", "doorway", Vector3(edge.x, top, edge.y), 0.0)
	var door := BuildPieces.restore(st, "fern", "door", Vector3(edge.x, top, edge.y), 0.0)
	check(not door.is_empty(), "the door hangs")
	var out: Vector2 = edge - (ax[1] as Vector2) * 1.0
	var feet := Vector3(out.x, top - BuildPieces.LEGS_MAX - BuildPieces.LIFT, out.y)
	check_eq(int(BuildPieces.door_near(st, "Fern", feet).get("id", -1)), int(door.id), "reached from the foot of the legs")
	feet.y = top - BuildPieces.WALL_H
	check(BuildPieces.door_near(st, "Fern", feet).is_empty(), "not a storey below")
