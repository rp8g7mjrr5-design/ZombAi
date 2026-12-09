extends TestCase
## Gameplay: shelter (base building milestone 2; Shelter). Out in the open, health trickles
## back to half; under a roof, to ROOF_CAP; under a roof by a lit fire, all the way and twice as
## fast. Puts the lists back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _lid(at: Vector3, kind: String = "floor") -> Dictionary:
	return {"id": 1, "kind": kind, "pos": at, "turn": 0.0, "legs": 0.0, "mine": true, "open": false, "hp": 1.0}


func test_a_roof_over_you() -> void:
	BuildPieces.publish([_lid(Vector3(10, 3.0, 10))])
	check(Shelter.roofed(Vector3(10, 0.0, 10)), "under the floor")
	check(Shelter.roofed(Vector3(11.2, 0.2, 9.0)), "anywhere under it")
	check(not Shelter.roofed(Vector3(13.0, 0.0, 10)), "not past its edge")
	check(not Shelter.roofed(Vector3(10, 3.0, 10)), "not standing on it")
	check(not Shelter.roofed(Vector3(10, -6.0, 10)), "not far below it")
	BuildPieces.publish([_lid(Vector3(10, 3.0, 10), "roof")])
	check(Shelter.roofed(Vector3(10, 0.0, 10)), "a roof as well")
	check_eq(Shelter.level(Vector3(10, 0.0, 10), false), Shelter.ROOF, "a roof, no fire")
	check_eq(Shelter.level(Vector3(10, 0.0, 10), true), Shelter.HEARTH, "a roof and a fire")
	check_eq(Shelter.level(Vector3(30, 0.0, 10), true), Shelter.NONE, "a fire in the open is not shelter")
	check(Shelter.warm_in([{"pos": Vector3(12, 0, 10)}], Vector3(10, 0, 10)), "a fire 2 m off warms you")
	check(not Shelter.warm_in([{"pos": Vector3(20, 0, 10)}], Vector3(10, 0, 10)), "one 10 m off doesn't")
	BuildPieces.publish([])


func test_you_mend_further_and_faster_at_a_hearth() -> void:
	var heal := func(lvl: int, seconds: float) -> float:
		var v := Vitals.full()
		v.hp = 20.0
		var t := 1000.0
		var dt := 0.05
		var n := int(seconds / dt)
		for i in n:
			t += dt
			Vitals.tick(v, t, dt, 1.0, true, Shelter.cap(lvl), Shelter.rate(lvl))
		return float(v.hp)
	check(absf(float(heal.call(Shelter.NONE, 400.0)) - 50.0) < 0.01, "the open: to half and no further")
	check(absf(float(heal.call(Shelter.ROOF, 400.0)) - 80.0) < 0.01, "a roof: to ROOF_CAP")
	check(absf(float(heal.call(Shelter.HEARTH, 400.0)) - 100.0) < 0.01, "a hearth: all the way")
	var open_10: float = heal.call(Shelter.NONE, 10.0)
	var hearth_10: float = heal.call(Shelter.HEARTH, 10.0)
	check(absf((hearth_10 - 20.0) - 2.0 * (open_10 - 20.0)) < 0.05, "twice as fast (%.2f, %.2f)" % [open_10, hearth_10])
	check_eq(VitalsBar.hearth_tint(Shelter.ROOF, true, 0.6), Color.WHITE, "only a hearth glows")
	check(VitalsBar.hearth_tint(Shelter.HEARTH, true, 0.6) != Color.WHITE, "a hearth glows while you mend")
	check_eq(VitalsBar.hearth_tint(Shelter.HEARTH, false, 0.6), Color.WHITE, "not once you're whole")


func test_the_server_mends_you_in_your_hut() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_shelter_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = d._open()
	ch.x = at.x
	ch.z = at.y
	ch.y = Terrain.height(at.x, at.y)
	check_eq(srv.shelter_of(1), Shelter.NONE, "in the open")
	check_eq(srv.raise_command(1, "shelter"), "Shelter here: 0", "the bot's reading")
	srv.pieces.pieces[1] = {"id": 1, "owner": "fern", "kind": "floor", "cell": Vector2i.ZERO, "side": 0,
		"y": float(ch.y) + BuildPieces.WALL_H, "legs": 0.0}
	srv.pieces.bases["fern"] = {"origin": at, "turn": 0.0}
	srv._pieces_changed()
	check_eq(srv.shelter_of(1), Shelter.ROOF, "under your floor")
	var v: Dictionary = srv.vitals_of(1)
	v.hp = 60.0
	for i in 20 * 5:
		srv.test_now = 200.0 + i * GameConfig.TICK_DT
		srv._tick_vitals(srv.test_now)
	check(float(v.hp) > 60.0, "mending past half under a roof (%.1f)" % float(v.hp))
	srv.free()
	BuildPieces.publish([])
	WorldGen.reset()
