extends TestCase
## Gameplay: the brazier (base building milestone 2, "threat at your walls"; BuildPieces'
## brazier). A stone plinth on your own land; fed pine wood it burns a campfire on its top, so
## the walkers keep off and it warms you. On Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Claim := preload("res://tests/unit/test_gameplay_build_claim.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	BuildPieces.wards = []
	Benches.publish([])
	WorldGen.reset()


func test_a_brazier_stands_on_your_land() -> void:
	WorldGen.reset()
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var at: Vector2 = c._open()
	var bench: Dictionary = d._bench(at)
	check(BuildPieces.is_free("brazier") and not BuildPieces.bashable("brazier"), "set freely; walkers walk round it")
	check_eq(BuildPieces.plan(BuildPieces.new_state(), "Fern", "brazier", at, 0.0, bench).reason, "no_claim", "no claim, no brazier")
	var st := BuildPieces.new_state()
	BuildPieces.add(st, BuildPieces.plan(st, "Fern", "claim", at + Vector2(2.0, 0.0), 0.0, bench))
	BuildPieces.publish(BuildPieces.list(st))
	var spot := Vector2.INF
	for i in 60:
		var q := at + Vector2(cos(i * 0.9), sin(i * 0.9)) * (5.0 + float(i % 6) * 3.0)
		if BuildPieces.plan(st, "Fern", "brazier", q, 0.0, bench).ok:
			spot = q
			break
	check(spot != Vector2.INF, "found ground for it")
	if spot == Vector2.INF:
		_clear()
		return
	var b := BuildPieces.add(st, BuildPieces.plan(st, "Fern", "brazier", spot, 0.0, bench))
	var fire := BuildPieces.brazier_fire(b)
	check(absf(fire.y - float(b.y) - BuildPieces.BRAZIER_H) < 0.01, "its fire sits on the basin")
	var near := Vector3(spot.x + 1.5, float(b.y), spot.y)
	check_eq(int(BuildPieces.brazier_near(st, "fern", near).get("id", -1)), int(b.id), "E by it finds it")
	check(BuildPieces.brazier_near(st, "ash", near).is_empty(), "nobody else's")
	check(BuildMode.brazier_text(b).begins_with("[E] Feed the brazier (2 pine wood)"), BuildMode.brazier_text(b))
	var wire := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")).filter(func(q): return str(q.kind) == "brazier")
	check_eq(wire.size(), 1, "on the wire")
	var n := BuildPieceProps.parts(wire[0]).size()
	check(n >= 5 and n <= BuildPieceProps.MAX_PARTS, "drawn in %d boxes" % n)
	# A raised fire's ring sits on the basin, not on the ground.
	var parts := CampfireProps.parts({"id": 3, "pos": fire}, "lit")
	var stones := parts.filter(func(p): return p.kind == "stone")
	check(stones.all(func(p): return (p.xform as Transform3D).origin.y > fire.y - 0.1), "its ring on the basin")
	check(BuildMode.WHEEL.has("brazier"), "on the wheel")
	_clear()


func test_feeding_lights_it_and_the_walkers_keep_off() -> void:
	WorldGen.reset()
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_brazier_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = c._open()
	ch.x = at.x
	ch.z = at.y
	ch.y = Terrain.height(at.x, at.y)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	srv.give_item(1, BuildPieces.HAMMER, 1)
	for item in BuildPieces.COST.claim:
		srv.give_item(1, item, int(BuildPieces.COST.claim[item]))
	check(srv.build_request(1, "claim", at.x + 2.0, at.y, 0.0).ok, "a claim")
	check_eq(srv.feed_request(1).reason, "no_brazier", "nothing to feed yet")
	var placed := {}
	for i in 40:
		var q := at + Vector2(cos(i * 0.9), sin(i * 0.9)) * (3.0 + float(i % 4))
		for item in BuildPieces.COST.brazier:
			srv.give_item(1, item, int(BuildPieces.COST.brazier[item]))
		if srv.build_request(1, "brazier", q.x, q.y, 0.0).ok:
			placed = srv.pieces.pieces.values().filter(func(p): return p.kind == "brazier")[0]
			break
	check(not placed.is_empty(), "a brazier")
	if placed.is_empty():
		srv.free()
		_clear()
		return
	ch.x = (placed.at as Vector2).x + 1.5
	ch.z = (placed.at as Vector2).y
	ch.y = Terrain.height(ch.x, ch.z)
	check_eq(srv.raise_command(1, "ward"), "Warded here: no", "cold, it wards nothing")
	Inventory.remove(ch.inventory, "pine_wood", Inventory.count(ch.inventory, "pine_wood"))
	check_eq(srv.feed_request(1).reason, "feed_cost", "no pine wood")
	srv.give_item(1, "pine_wood", 8)
	var before := Inventory.count(ch.inventory, "pine_wood")
	var r: Dictionary = srv.feed_request(1)
	check(r.ok, r.text)
	check_eq(Inventory.count(ch.inventory, "pine_wood"), before - 2, "two logs in")
	var fire: Dictionary = srv.brazier_fire_of(int(placed.id))
	check(not fire.is_empty(), "it burns")
	check(Campfires.positions(srv.campfires).has(BuildPieces.brazier_fire(placed)), "the walkers' fires hold it")
	check(absf(float(fire.out_at) - srv.now_seconds() - BuildPieces.BRAZIER_BURN) < 0.01, "for a feed's time")
	# The hearth ward: lit on your own land, nothing rises inside your claim.
	check_eq(srv.raise_command(1, "ward"), "Warded here: yes", "lit, it wards the claim")
	check(BuildPieces.warded(at.x + 2.0 + BuildPieces.CLAIM_RADIUS - 1.0, at.y), "out to the claim's edge")
	check(not BuildPieces.warded(at.x + 2.0 + BuildPieces.CLAIM_RADIUS + 1.0, at.y), "not past it")
	check(srv.feed_request(1).ok and srv.feed_request(1).ok, "fed twice more")
	check(absf(float(fire.out_at) - srv.now_seconds() - BuildPieces.BRAZIER_MAX) < 0.01, "up to its most")
	check_eq(srv.feed_request(1).reason, "burning", "no more than that")
	# Taken down, its fire goes with it.
	srv.pieces.pieces.erase(int(placed.id))
	srv._pieces_changed()
	check(srv.brazier_fire_of(int(placed.id)).is_empty(), "doused with it")
	check(BuildPieces.ward_centres(srv.pieces, srv.lit_braziers()).is_empty(), "and its ward")
	srv.free()
	_clear()


func test_nothing_rises_inside_a_ward() -> void:
	WorldGen.reset()
	var c: TestCase = Claim.new()
	var at: Vector2 = c._open()
	var sp := WorldGen.spawn_point()
	var spot := Vector2.INF
	for i in 60:
		var q := at + Vector2(cos(i * 0.7), sin(i * 0.7)) * (4.0 + float(i % 5) * 4.0)
		if Gloam.may_rise_at(q.x, q.y, [], sp):
			spot = q
			break
	check(spot != Vector2.INF, "found ground one may rise on")
	BuildPieces.wards = [spot + Vector2(BuildPieces.CLAIM_RADIUS * 0.5, 0.0)]
	check(not Gloam.may_rise_at(spot.x, spot.y, [], sp), "warded: nothing rises there")
	BuildPieces.wards = []
	check(Gloam.may_rise_at(spot.x, spot.y, [], sp), "the fire out, they rise again")
	_clear()


## A brazier stands on a foundation your feet are on (a fire on the deck by your door), all of
## its plinth on the boards; half off the edge, it doesn't.
func test_a_brazier_on_your_foundation() -> void:
	WorldGen.reset()
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var at: Vector2 = c._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	BuildPieces.add(st, BuildPieces.plan(st, "Fern", "claim", at + Vector2(2.0, 0.0), 0.0, bench))
	var f := BuildPieces.plan(st, "Fern", "foundation", at + Vector2(-6.0, 0.0), 0.0, bench)
	check(f.ok, "a foundation: %s" % f.reason)
	if not f.ok:
		_clear()
		return
	var found := BuildPieces.add(st, f)
	BuildPieces.publish(BuildPieces.list(st))
	var mid := BuildPieces.middle(st, found)
	var top := MoveSolids.floor_at(Vector3(mid.x, mid.y + 2.0, mid.z), mid.y + 2.0)
	var aim := Vector2(mid.x, mid.z)
	check(top > Terrain.height(aim.x, aim.y) + BuildPieces.BRAZIER_DECK_ABOVE, "the deck stands over the ground (%.2f)" % top)
	var r := BuildPieces.plan(st, "Fern", "brazier", aim, 0.0, bench, [], top)
	check(r.ok, "on the deck: %s" % r.get("reason", ""))
	if r.ok:
		check(absf(float(r.piece.y) - top) < 0.01, "standing on the boards (%.2f at %.2f)" % [float(r.piece.y), top])
	var edge := aim + Vector2(BuildPieces.CELL * 0.5 - 0.3, 0.0)
	check_eq(BuildPieces.plan(st, "Fern", "brazier", edge, 0.0, bench, [], top).reason, "steep", "not half off the edge")
	_clear()

