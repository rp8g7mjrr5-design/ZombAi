extends TestCase
## Gameplay: the bedroll (roadmap Phase 3, "a bedroll respawn"; BuildPieces' bedroll). One each,
## laid where you build; knocked down, you come to on it. On Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


func test_one_bedroll_where_you_build() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var at: Vector2 = d._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	check(BuildPieces.is_free("bedroll") and not BuildPieces.bashable("bedroll"), "set freely, never bashed")
	check_eq(BuildPieces.plan(st, "Fern", "bedroll", at + Vector2(40, 0), 0.0, bench).reason, "far", "not out of reach")
	var r := BuildPieces.plan(st, "Fern", "bedroll", at, 0.0, bench)
	check(r.ok, "by the bench: %s" % r.reason)
	if not r.ok:
		_clear()
		return
	var b := BuildPieces.add(st, r)
	check_eq(BuildPieces.plan(st, "Fern", "bedroll", at + Vector2(0, 3), 0.0, bench).reason, "bedrolls", "one each")
	var spot := BuildPieces.bedroll_spot(st, "Fern")
	check(Vector2(spot.x, spot.z).distance_to(at) < 0.01 and absf(spot.y - float(b.y) - BuildPieces.BEDROLL_H) < 0.01, "you come to on it")
	check_eq(BuildPieces.bedroll_spot(st, "Ash"), Vector3.INF, "nobody else has one")
	# You can stand on it, and take it down (it lies low, but your knees find it).
	BuildPieces.publish(BuildPieces.list(st))
	var bed_list: Dictionary = BuildPieces.list(st)[0]
	check_eq(BuildPieces.boxes(bed_list).size(), 1, "one low box")
	var from := Vector3(at.x, float(b.y), at.y - 1.6)
	check_eq(int(BuildPieces.target(st, "fern", from, 0.0).get("id", -1)), int(b.id), "E in build mode finds it")
	var n := BuildPieceProps.parts(bed_list).size()
	check(n >= 3 and n <= BuildPieceProps.MAX_PARTS, "drawn in %d boxes" % n)
	check(BuildMode.WHEEL.has("bedroll"), "on the wheel")
	_clear()


func test_knocked_down_you_come_to_on_your_bedroll() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_bedroll_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = d._open()
	ch.x = at.x
	ch.z = at.y - 1.6
	ch.y = Terrain.height(ch.x, ch.z)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	srv.give_item(1, BuildPieces.HAMMER, 1)
	for item in BuildPieces.COST.bedroll:
		srv.give_item(1, item, int(BuildPieces.COST.bedroll[item]))
	var r: Dictionary = srv.build_request(1, "bedroll", at.x, at.y, 0.0)
	check(r.ok, "a bedroll: %s" % r.text)
	# Far off, knocked down: back on the bedroll.
	ch.x = at.x + 60.0
	ch.z = at.y + 40.0
	ch.y = Terrain.height(ch.x, ch.z)
	srv.test_outbox.clear()
	srv.knock_down(1)
	var spot := BuildPieces.bedroll_spot(srv.pieces, "Fern")
	check(CharacterData.position(ch).distance_to(spot) < 0.01, "came to on it (%s, %s)" % [CharacterData.position(ch), spot])
	var lines: Array = srv.test_outbox.filter(func(m): return m[0] == 1 and m[1] == "s2c_system").map(func(m): return str(m[2][0]))
	check(lines.has("You come to on your bedroll."), "and told so: %s" % str(lines))
	# Taken away, the old way again.
	srv.pieces.pieces.clear()
	srv.pieces.bases.clear()
	srv._pieces_changed()
	srv.knock_down(1)
	check(CharacterData.position(ch).distance_to(spot) > 1.0, "no bedroll, somewhere else")
	srv.free()
	_clear()
