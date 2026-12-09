extends TestCase
## Gameplay: a base is only attacked while its owner is online (vision, "Surviving";
## BuildPieces.asleep). The server turns the rule on and keeps who is online; walkers stand at
## an absent owner's wall as they do at stone. Puts the statics back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.guard_offline = false
	BuildPieces.awake = {}
	BuildPieces.publish([])
	WorldGen.reset()


func test_nobody_home_no_blows() -> void:
	var wall := {"kind": "wall", "owner": "fern", "tier": 0}
	check(BuildPieces.bash_damage("walker", wall) > 0.0, "the rule off (tests, the client): it takes the blow")
	BuildPieces.guard_offline = true
	BuildPieces.awake = {}
	check_eq(BuildPieces.bash_damage("walker", wall), 0.0, "Fern offline: nothing")
	check_eq(BuildPieces.bash_damage("brute", wall), 0.0, "not even a brute")
	BuildPieces.awake = {"fern": true}
	check(BuildPieces.bash_damage("walker", wall) > 0.0, "Fern online: it takes the blow")
	_clear()


func test_walkers_stand_at_an_empty_camp() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var at: Vector2 = d._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var h: Dictionary = d._hut(st, at, bench)
	BuildPieces.publish(BuildPieces.list(st))
	BuildPieces.guard_offline = true
	BuildPieces.awake = {"ash": true} # someone else is out there; Fern is not
	var ax: Array = BuildPieces.axes(0.0)
	var wall_at: Vector2 = at + (ax[1] as Vector2) * 1.5
	var outside := wall_at + (ax[1] as Vector2) * 1.5
	var inside := wall_at - (ax[1] as Vector2) * 0.5
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, Vector3(outside.x, 0, outside.y), 0.0, 0.0)
	w.pos = Vector3(outside.x, Terrain.height(outside.x, outside.y), outside.y)
	var players := [{"id": 1, "pos": Vector3(inside.x, float(h.f.y), inside.y)}] # Ash, sheltering in Fern's hut
	var bashes := 0
	var t := 0.0
	while t < 10.0:
		bashes += Gloam.step(g, players, [], t, 0.05, false).bashes.size()
		t += 0.05
	check_eq(bashes, 0, "a walker never beats on Fern's wall while Fern is away")
	_clear()


func test_the_server_knows_who_is_home() -> void:
	WorldGen.reset()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_build_offline_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	d._login(srv, 1, "Fern")
	srv._wake_owners()
	check(BuildPieces.awake.has("fern"), "Fern online")
	srv.sessions[1].logged_in = false
	srv._wake_owners()
	check(not BuildPieces.awake.has("fern"), "Fern gone")
	srv.free()
	_clear()
