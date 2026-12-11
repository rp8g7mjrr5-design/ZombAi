extends TestCase
## The shove (Gloam.STAGGER_SHOVE): a heavy blow that staggers a walker drives it back about
## STAGGER_SHOVE metres, away from whoever struck it, over SHOVE_SECONDS. A light blow only
## nudges it a step (Gloam.JAB_SHOVE, test_gameplay_jab_hitch.gd), a brute doesn't rock back at
## all, and a wall still stops it.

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


func test_a_light_blow_only_nudges_and_a_brute_doesnt_move() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var me := _here() + Vector3(0, 0, -1.5)
	Gloam.strike(g, int(w.id), 1, me, 0.0, 4.0, false)
	check_near(float(w.get("shove_m", 0.0)), Gloam.JAB_SHOVE, 0.001, "a light blow: only the jab's step back")
	check(Gloam.JAB_SHOVE < Gloam.STAGGER_SHOVE * 0.5, "well short of a haymaker's shove")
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


func test_shoved_into_another_it_knocks_it_off_balance() -> void:
	var g := Gloam.new_state()
	var front := _hunting(g)
	var back := Gloam.rise(g, _here() + Vector3(0, 0, Gloam.PAIR_GAP), 0.0, 1)
	back.state = "hunt"
	back.prey = 1
	var me := _here() + Vector3(0, 0, -1.5)
	Gloam.strike(g, int(front.id), 1, me, 0.0, 6.0, true)
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	check_eq(str(back.state), "stumble", "the one behind is knocked off balance")
	check_eq(int(g.get("knocks", 0)), 1, "once")


func test_a_light_blow_knocks_nobody() -> void:
	var g := Gloam.new_state()
	var front := _hunting(g)
	var back := Gloam.rise(g, _here() + Vector3(0, 0, Gloam.PAIR_GAP), 0.0, 1)
	back.state = "hunt"
	var me := _here() + Vector3(0, 0, -1.5)
	Gloam.strike(g, int(front.id), 1, me, 0.0, 4.0, false)
	_run(g, [{"id": 1, "pos": me}], 0.0, 0.4)
	check(str(back.state) != "stumble", "no shove, no knock (%s)" % back.state)


const ServerScript := preload("res://server/server.gd")


func test_gloam_pair_and_rest() -> void:
	var here := _here()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var reply: String = srv.gloam_command(1, "pair")
	check(reply.contains("another just behind it"), reply)
	var a := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	var b := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_partner))
	check(not a.is_empty() and not b.is_empty(), "two rose")
	check_near(Vector2(b.pos.x - a.pos.x, b.pos.z - a.pos.z).length(), Gloam.PAIR_GAP, 0.05, "one straight behind the other")
	srv.gloam.walkers.erase(a) # the first went down
	srv.gloam_command(1, "rest")
	check(Gloam.get_by_id(srv.gloam, int(b.id)).is_empty(), "rest takes the second too")
	srv.free()
