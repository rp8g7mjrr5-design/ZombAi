extends TestCase
## Gameplay: claimed land (base building milestone 2, "Stake your land"; BuildPieces' claim).
## A boundary stone set down near your workbench claims CLAIM_RADIUS round it: you build
## anywhere on it, nobody else builds, sets a chest or a workbench on it; one each, kept apart
## from others' land, Spawn Meadow, roads and ruins. On Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


## An open spot (Doors._open's test) well away from Spawn Meadow, so a stone may claim it.
func _open() -> Vector2:
	var sp := WorldGen.spawn_point()
	for r in range(0, 600):
		var a := float(r) * 0.7
		var p := Vector2(60.0 + cos(a) * r * 0.3, 60.0 + sin(a) * r * 0.3)
		if p.distance_to(Vector2(sp.x, sp.z)) < BuildPieces.CLAIM_SPAWN + 25.0:
			continue
		var ok := true
		for dv in [-1, 0, 1]:
			var q := p + Vector2(0, dv) * BuildPieces.CELL
			var rq := BuildPieces.plan(BuildPieces.new_state(), "t", "foundation", q, 0.0, {"pos": Vector3(p.x, 0, p.y)})
			if not rq.ok:
				ok = false
		var rc := BuildPieces.plan(BuildPieces.new_state(), "t", "claim", p + Vector2(2, 0), 0.0, {"pos": Vector3(p.x + 6, 0, p.y)})
		if ok and rc.ok:
			return p
	check(false, "found an open spot away from spawn")
	return Vector2.ZERO


func _plan(st: Dictionary, who: String, kind: String, at: Vector2, bench: Dictionary) -> Dictionary:
	return BuildPieces.plan(st, who, kind, at, 0.0, bench)


func test_a_boundary_stone_claims_the_land_round_it() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var at: Vector2 = _open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	check(BuildPieces.is_free("claim") and not BuildPieces.bashable("claim"), "set freely, never bashed")
	var stone_at := at + Vector2(2.0, 0.0)
	var r := _plan(st, "Fern", "claim", stone_at, bench)
	check(r.ok, "a stone beside the bench: %s" % r.reason)
	var stone := BuildPieces.add(st, r)
	check_eq(_plan(st, "Fern", "claim", at - Vector2(3, 0), bench).reason, "claims", "one each")
	check_eq(BuildPieces.claim_owner_at(st, stone_at + Vector2(29, 0)), "fern", "29 m out is Fern's")
	check_eq(BuildPieces.claim_owner_at(st, stone_at + Vector2(31, 0)), "", "31 m out is nobody's")
	# Your own land: you build past your bench's reach, as far as the claim goes.
	var b := Vector3(bench.pos)
	check(BuildPieces.in_reach(st, "fern", stone_at + Vector2(0, 27), bench), "27 m from the stone is in reach")
	check(not BuildPieces.in_reach(BuildPieces.new_state(), "fern", stone_at + Vector2(0, 27), bench), "without a claim it isn't")
	# Someone else: nothing of theirs goes up on Fern's land.
	var ash_bench := {"pos": Vector3(at.x - 8.0, Terrain.height(at.x - 8.0, at.y), at.y)}
	check_eq(_plan(st, "Ash", "foundation", at, ash_bench).reason, "claimed", "no foundation")
	check_eq(_plan(st, "Ash", "chest", at - Vector2(5, 0), ash_bench).reason, "claimed", "no chest")
	check_eq(_plan(st, "Ash", "claim", at - Vector2(5, 0), ash_bench).reason, "claimed", "no stone of their own")
	var fr := _plan(st, "Fern", "foundation", at, bench)
	check(fr.ok, "Fern still builds: %s" % fr.reason)
	# Taken down, the land is free again.
	BuildPieces.remove(st, int(stone.id))
	check_eq(BuildPieces.claim_owner_at(st, stone_at), "", "nobody's once the stone is gone")
	_clear()


func test_claims_keep_apart() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var at: Vector2 = _open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	# Not over Spawn Meadow.
	var sp := WorldGen.spawn_point()
	var near_spawn := Vector2(sp.x + 10.0, sp.z)
	check_eq(_plan(st, "Fern", "claim", near_spawn, {"pos": Vector3(near_spawn.x + 3, 0, near_spawn.y)}).reason, "spawn", "not on Spawn Meadow")
	# Not over someone else's building, nor within CLAIM_GAP of their stone.
	var f := BuildPieces.add(st, _plan(st, "Ash", "foundation", at + Vector2(20, 0), {"pos": Vector3(at.x + 22, 0, at.y)}))
	check(not f.is_empty(), "Ash's foundation")
	check_eq(_plan(st, "Fern", "claim", at, bench).reason, "claim_near", "Ash builds 20 m off")
	BuildPieces.remove(st, int(f.id))
	check(_plan(st, "Fern", "claim", at, bench).ok, "once it's gone the stone goes down")
	# The client sees the same from the whole list.
	var list := [{"kind": "claim", "pos": Vector3(at.x + 50, 0, at.y), "mine": false}]
	check_eq(BuildPieces.others_refusal(list, "claim", at), "claim_near", "a stone 50 m off")
	check_eq(BuildPieces.others_refusal(list, "wall", at), "", "a wall here is fine")
	check_eq(BuildPieces.others_refusal(list, "wall", at + Vector2(40, 0)), "claimed", "a wall on their land is not")
	list[0].mine = true
	check_eq(BuildPieces.others_refusal(list, "wall", at + Vector2(40, 0)), "", "on your own land it is")
	_clear()


func test_the_stone_on_the_wire_and_drawn() -> void:
	var st := BuildPieces.new_state()
	BuildPieces.add(st, {"piece": {"owner": "fern", "kind": "claim", "cell": Vector2i.ZERO, "side": 0, "y": 2.0,
		"legs": 0.0, "at": Vector2(5, 6), "rot": 0.4, "items": {}}, "base": {}})
	var back := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern"))
	check_eq(str(back[0].kind), "claim", "a claim on the wire")
	check(bool(back[0].mine), "Fern's own")
	var parts := BuildPieceProps.parts(back[0])
	check(parts.size() >= 4 and parts.size() <= BuildPieceProps.MAX_PARTS, "a stone and its post (%d boxes)" % parts.size())
	check_eq(BuildPieces.boxes(back[0]).size(), 1, "solid as one box")
	check(BuildPieces.LABELS.claim == "boundary stone", "called a boundary stone")


func test_nobody_sets_a_workbench_on_your_land() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_build_claim_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	var fern: Dictionary = d._login(srv, 1, "Fern")
	var ash: Dictionary = d._login(srv, 2, "Ash")
	var at: Vector2 = _open()
	fern.x = at.x
	fern.z = at.y
	fern.y = Terrain.height(at.x, at.y)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	srv.give_item(1, BuildPieces.HAMMER, 1)
	for item in BuildPieces.COST.claim:
		srv.give_item(1, item, int(BuildPieces.COST.claim[item]))
	var r: Dictionary = srv.build_request(1, "claim", at.x + 2.0, at.y, 0.0)
	check(r.ok, "Fern's stone: %s" % r.text)
	ash.x = at.x - 10.0
	ash.z = at.y
	ash.y = Terrain.height(ash.x, ash.z)
	srv.give_item(2, Benches.ITEM, 1)
	var rb: Dictionary = srv.bench_request(2)
	check_eq(str(rb.reason), "claimed", "Ash can't set a bench on it")
	# A restart: the claim is still there.
	var srv2: Node = ServerScript.new()
	srv2.test_now = 100.0
	srv2.store = store
	srv2.use_world(WorldGen.parse(""))
	srv2.load_structures()
	check_eq(BuildPieces.claim_owner_at(srv2.pieces, Vector2(at.x, at.y)), "fern", "still Fern's after a restart")
	srv.free()
	srv2.free()
	_clear()


## The claim grows as you build it up (roadmap Phase 3): a metre for every CLAIM_GROW_EVERY
## pieces past the stone, up to CLAIM_GROW_MAX, the same on the server's state, on the wire, on
## the client's own state, in the ward, on the map and in the ring of pegs.
func test_the_claim_grows_as_you_build() -> void:
	check_eq(BuildPieces.claim_grow(1), 0.0, "the stone alone")
	check_eq(BuildPieces.claim_grow(1 + BuildPieces.CLAIM_GROW_EVERY - 1), 0.0, "not yet")
	check_eq(BuildPieces.claim_grow(1 + BuildPieces.CLAIM_GROW_EVERY), 1.0, "a metre")
	check_eq(BuildPieces.claim_grow(1000), BuildPieces.CLAIM_GROW_MAX, "never past the cap")
	check(BuildPieces.CLAIM_GROW_MAX * 2.0 + BuildPieces.CLAIM_RADIUS * 2.0 <= BuildPieces.CLAIM_GAP, "two full claims only meet")
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var at: Vector2 = _open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var r := _plan(st, "Fern", "claim", at + Vector2(2.0, 0.0), bench)
	check(r.ok, "the stone: %s" % r.reason)
	var stone := BuildPieces.add(st, r)
	var c: Vector2 = stone.at
	var edge := c + Vector2(BuildPieces.CLAIM_RADIUS + 1.5, 0.0)
	check_eq(BuildPieces.claim_radius(st, stone), BuildPieces.CLAIM_RADIUS, "a new stone claims CLAIM_RADIUS")
	check_eq(BuildPieces.claim_owner_at(st, edge), "", "just past it is nobody's")
	check(not BuildPieces.in_reach(st, "Fern", edge, {}), "nor Fern's to build on")
	# Twelve pieces of Fern's standing (laid straight into the state: their spots don't matter here).
	for i in 2 * BuildPieces.CLAIM_GROW_EVERY:
		var id := int(st.next_id)
		st.next_id = id + 1
		st.pieces[id] = {"id": id, "owner": "fern", "kind": "chest", "cell": Vector2i.ZERO, "side": 0, "y": 0.0,
			"legs": 0.0, "at": c + Vector2(0.0, 3.0 + float(i)), "rot": 0.0, "items": {}}
	check_eq(BuildPieces.claim_radius(st, stone), BuildPieces.CLAIM_RADIUS + 2.0, "two metres more")
	check_eq(BuildPieces.claim_owner_at(st, edge), "fern", "the edge is Fern's now")
	check(BuildPieces.in_reach(st, "Fern", edge, {}), "and Fern builds there")
	# On the list and the wire the stone's legs carry its growth; the client reads it back.
	var listed: Dictionary = BuildPieces.list(st).filter(func(p): return str(p.kind) == "claim")[0]
	check_eq(float(listed.legs), 2.0, "the list says how far it grew")
	var back: Array = BuildPieces.from_wire(BuildPieces.to_wire(st, "Bram"))
	var wired: Dictionary = back.filter(func(p): return str(p.kind) == "claim")[0]
	check_eq(BuildPieces.claim_radius_in(wired), BuildPieces.CLAIM_RADIUS + 2.0, "and the wire")
	check_eq(BuildPieces.claim_owner_in(back, edge), "other", "Bram's client sees it is someone's")
	var mine := BuildPieces.mine_state(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check(BuildPieces.in_reach(mine, "me", edge, {}), "Fern's own ghost agrees")
	# The ward reaches as far, and the map and the build-mode ring draw it there.
	st.pieces[int(st.next_id)] = {"id": int(st.next_id), "owner": "fern", "kind": "brazier", "cell": Vector2i.ZERO,
		"side": 0, "y": 0.0, "legs": 0.0, "at": c + Vector2(-3.0, 0.0), "rot": 0.0, "items": {}}
	var bid := int(st.next_id)
	st.next_id = bid + 1
	BuildPieces.wards = BuildPieces.ward_centres(st, [bid])
	check(BuildPieces.warded(edge.x, edge.y), "warded out to the grown edge")
	check(not BuildPieces.warded(edge.x + 3.0, edge.y), "not past it")
	BuildPieces.wards = []
	var shown: Dictionary = MapWindow.claims(back)[0]
	check_near(float(shown.r_uv) * WorldGen.size_m(), BuildPieces.CLAIM_RADIUS + 2.0, 0.01, "the map draws the grown ring")
	check(BuildPieceProps.claim_pegs(c, BuildPieces.CLAIM_RADIUS + 3.0).size() >= BuildPieceProps.claim_pegs(c).size(), "more pegs round a wider ring")
	_clear()
