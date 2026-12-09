extends TestCase
## The shove (Gloam.STAGGER_SHOVE): a heavy blow that staggers a walker drives it back about
## STAGGER_SHOVE metres, away from whoever struck it, over SHOVE_SECONDS. A light blow doesn't,
## a brute doesn't rock back at all, and a wall still stops it.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _run(g: Dictionary, players: Array, from: float, seconds: float) -> void:
	var t := from
	while t < from + seconds:
		t += DT
		Gloam.step(g, players, [], t, DT, false)


func _hunting(g: Dictionary, kind := "walker") -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, 1, kind)
	w.state = "hunt"
	w.prey = 1
	w.yaw = PI
	return w


func test_a_heavy_blow_drives_it_back() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var me := _here() + Vector3(0, 0, -1.5) # in front of it, to the -z side
	Gloam.strike(g, int(w.id), 1, me, 0.0, 6.0, true)
	check_eq(str(w.state), "stagger", "it staggers")
	var start: Vector3 = w.pos
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	var moved := Vector2(w.pos.x - start.x, w.pos.z - start.z)
	check(moved.length() > Gloam.STAGGER_SHOVE * 0.7 and moved.length() < Gloam.STAGGER_SHOVE * 1.3, "about %.1f m back: %.2f" % [Gloam.STAGGER_SHOVE, moved.length()])
	check(moved.y > 0.0 and absf(moved.x) < 0.05, "straight away from the hitter")
	var was: Vector3 = w.pos
	_run(g, [{"id": 1, "pos": me}], Gloam.SHOVE_SECONDS + 0.1, 0.2)
	check(Vector2(w.pos.x - was.x, w.pos.z - was.z).length() < 0.01, "then it stands rocked for the rest of the stagger")


func test_a_light_blow_and_a_brute_dont_move() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var me := _here() + Vector3(0, 0, -1.5)
	Gloam.strike(g, int(w.id), 1, me, 0.0, 4.0, false)
	check(not w.has("shove"), "a light blow: no shove")
	var b := _hunting(g, "brute")
	Gloam.strike(g, int(b.id), 1, me, 0.0, 12.0, true)
	check(not b.has("shove") and str(b.state) != "stagger", "a brute doesn't rock back")


func test_a_wall_stops_the_shove() -> void:
	WorldGen.reset()
	Benches.publish([])
	BuildPieces.publish([])
	var bench: Dictionary = MoveSolids.all()[0]
	var c: Vector2 = bench.c
	var across := Vector2(-(bench.ax as Vector2).y, (bench.ax as Vector2).x)
	var g := Gloam.new_state()
	var spot := c - across * (MoveSolids.BENCH_HALF.y + MoveSolids.WALKER_RADIUS + 0.05)
	var w := Gloam.rise(g, Vector3(spot.x, 0, spot.y), 0.0, 1)
	w.state = "hunt"
	var me := c - across * 3.0
	Gloam.strike(g, int(w.id), 1, Vector3(me.x, 0, me.y), 0.0, 6.0, true)
	_run(g, [{"id": 1, "pos": Vector3(me.x, Terrain.height(me.x, me.y), me.y)}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	check(not MoveSolids.overlaps(bench, w.pos), "never shoved into the bench")
