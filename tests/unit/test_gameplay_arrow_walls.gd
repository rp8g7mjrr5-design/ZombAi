extends TestCase
## Arrows stop at walls (ArrowPath, follow-up from the short bow #421): the first solid at the
## arrow's height (MoveSolids) stops it, nothing behind it is struck, and the arrow lies at the
## wall's foot on the archer's side. A workbench is low enough to shoot over. On Ashgrove; puts
## the piece and bench lists back.

const ServerScript := preload("res://server/server.gd")


## An open spot on Ashgrove where a foundation can go (as test_gameplay_build_pieces finds one).
func _open() -> Vector2:
	for r in range(0, 400):
		var a := float(r) * 0.7
		var p := Vector2(-34.0 + cos(a) * r * 0.5, 30.0 + sin(a) * r * 0.5)
		var ok := true
		for dv in [-2, -1, 0, 1, 2]:
			var q := p + Vector2(0, dv) * BuildPieces.CELL
			var rq := BuildPieces.plan(BuildPieces.new_state(), "t", "foundation", q, 0.0, {"pos": Vector3(p.x, 0, p.y)})
			if not rq.ok or float(rq.piece.legs) > 0.45:
				ok = false
		if ok:
			return p
	check(false, "found an open spot")
	return Vector2.ZERO


## A foundation at `at` with a wall on its +z edge, published for MoveSolids.
func _wall(at: Vector2) -> void:
	var st := BuildPieces.new_state()
	var bench := {"pos": Vector3(at.x + 6.0, Terrain.height(at.x + 6.0, at.y), at.y)}
	var f := BuildPieces.plan(st, "Fern", "foundation", at, 0.0, bench)
	check(f.ok, "foundation: %s" % f.get("reason", ""))
	BuildPieces.add(st, f)
	var w := BuildPieces.plan(st, "Fern", "wall", at + BuildPieces.axes(0.0)[1] * 1.3, 0.0, bench)
	check(w.ok, "wall: %s" % w.get("reason", ""))
	BuildPieces.add(st, w)
	BuildPieces.publish(BuildPieces.list(st))


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.height(p.x, p.y), p.y)


func _server(pos: Vector3) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = pos.x
	ch.y = pos.y
	ch.z = pos.z
	ch.inventory["short_bow"] = 1
	ch.inventory[Weapons.ARROW] = 10
	ch.hands = "short_bow,,,|0"
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _shoot(srv: Node) -> void:
	srv.attack_request(1, "heavy", 0.0)
	srv.test_now += Weapons.hit_at("short_bow", "heavy") + 0.01
	srv._tick_swings(srv.test_now)
	srv.test_now += Weapons.swing_seconds("short_bow", "heavy")
	srv._tick_swings(srv.test_now)


func test_a_ray_enters_a_box_where_it_meets_it() -> void:
	var box := {"c": Vector2(0, 5), "ax": Vector2(1, 0), "half": Vector2(1.5, 0.1), "y0": 0.0, "y1": 2.5}
	check_near(ArrowPath._enter(box, Vector2.ZERO, Vector2(0, 1), 20.0), 4.9, 0.001, "straight at its face")
	check_eq(ArrowPath._enter(box, Vector2.ZERO, Vector2(0, -1), 20.0), INF, "facing away: never")
	check_eq(ArrowPath._enter(box, Vector2(3, 0), Vector2(0, 1), 20.0), INF, "past its end: a miss")
	check_eq(ArrowPath._enter(box, Vector2.ZERO, Vector2(0, 1), 3.0), INF, "out of the flight's length")
	check_near(ArrowPath._enter(box, Vector2(0, 5), Vector2(0, 1), 20.0), 0.0, 0.001, "from inside: at once")


func test_the_arrow_height_matches_the_drawn_flight() -> void:
	check_near(ArrowPath.CHEST, ArrowFlight.CHEST, 0.0001, "leaves the bow where it is drawn leaving")
	check_near(ArrowPath.DROP, ArrowFlight.DROP, 0.0001, "and falls as far")
	check_near(ArrowPath.height_at(0.0, 20.0), ArrowPath.CHEST, 0.0001, "chest high at the bow")
	check_near(ArrowPath.height_at(20.0, 20.0), ArrowPath.CHEST - ArrowPath.DROP, 0.0001, "lower at the end")


func test_a_wall_stops_the_arrow_and_shelters_the_walker_behind_it() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	var from := _ground(at + Vector2(0, -6.0))
	var reach := Weapons.reach("short_bow", "heavy")
	check_near(ArrowPath.stop(from, 0.0, reach), reach, 0.001, "nothing built: the whole flight")
	_wall(at)
	var stop := ArrowPath.stop(from, 0.0, reach)
	check(stop > 6.0 and stop < 8.0, "the wall on the far edge (7.5 m) stops it: %.2f m" % stop)
	check(not ArrowPath.reaches(from, _ground(at + Vector2(0, 4.0)), stop), "a walker behind the wall is out of its reach")
	check(ArrowPath.reaches(from, _ground(at + Vector2(0, -1.0)), stop), "one in front of it isn't")
	_clear()


func test_the_server_spares_the_walker_behind_the_wall() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	var from := _ground(at + Vector2(0, -6.0))
	for walled in [false, true]:
		if walled:
			_wall(at)
		var srv := _server(from)
		var w := Gloam.rise(srv.gloam, _ground(at + Vector2(0, 4.0)), 100.0, 1)
		w.state = "hunt"
		_shoot(srv)
		var hit := float(w.hp) < Gloam.max_hp("walker")
		if walled:
			check(not hit, "behind the wall: the arrow stops short (hp %.0f)" % float(w.hp))
			var rest: Vector3 = srv.arrow_rest(from, 0.0, "heavy", [], ArrowPath.stop(from, 0.0, Weapons.reach("short_bow", "heavy")))
			var d := Vector2(rest.x - from.x, rest.z - from.z).length()
			check(d > 6.0 and d < 7.5, "it lies at the wall's foot, our side: %.2f m out" % d)
		else:
			check(hit, "in the open: struck")
		srv.free()
	_clear()


func test_a_workbench_is_low_enough_to_shoot_over() -> void:
	WorldGen.reset()
	_clear()
	var bench: Dictionary = MoveSolids.all()[0]
	var c: Vector2 = bench.c
	var across := Vector2(-(bench.ax as Vector2).y, (bench.ax as Vector2).x)
	var from := _ground(c - across * 3.0)
	var yaw := atan2(across.x, across.y)
	check_near(ArrowPath.stop(from, yaw, 20.0), 20.0, 0.001, "over the spawn bench (%.2f m high)" % MoveSolids.BENCH_TOP)
	_clear()


func test_a_hillside_stops_the_arrow() -> void:
	WorldGen.reset()
	_clear()
	# Find a slope on Ashgrove that rises more than the arrow's chest height within the flight.
	var found := false
	for i in 400:
		var a := float(i) * 0.37
		var p := Vector2(cos(a), sin(a)) * (20.0 + float(i) * 0.4)
		var from := _ground(p)
		for k in 8:
			var yaw := float(k) * TAU / 8.0
			var ahead := Vector2(p.x + sin(yaw) * 10.0, p.y + cos(yaw) * 10.0)
			if Terrain.height(ahead.x, ahead.y) > from.y + ArrowPath.CHEST + ArrowPath.AIM_RISE * 10.0 + 0.5:
				var stop := ArrowPath.stop(from, yaw, 22.0)
				check(stop <= 10.0, "the rise stops it within 10 m: %.1f" % stop)
				check(Terrain.height(p.x + sin(yaw) * stop, p.y + cos(yaw) * stop) >= from.y + ArrowPath.CHEST + ArrowPath.AIM_RISE * stop - 0.01, "where the land rises past the aim")
				found = true
				break
		if found:
			break
	check(found, "found a slope steep enough")


func test_flat_open_ground_lets_it_fly() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	check_near(ArrowPath.stop(_ground(at), 0.0, 6.0), 6.0, 0.001, "a short shot over open, gently sloped ground flies its full length")


func test_a_stopped_arrow_sticks_and_quivers() -> void:
	check_near(ArrowFlight.quiver(0.0), 0.0, 0.0001, "it bites in straight")
	var peak := 0.0
	for i in 20:
		peak = maxf(peak, absf(ArrowFlight.quiver(float(i) * 0.01)))
	check(peak > ArrowFlight.QUIVER_ANGLE * 0.5, "then swings (%.3f rad)" % peak)
	check(absf(ArrowFlight.quiver(1.0)) < ArrowFlight.QUIVER_ANGLE * 0.02, "and is still within a second")
	var f := ArrowFlight.new()
	f.launch(Vector3.ZERO, 0.0, 6.0, true)
	check(bool(f.stuck), "a flight a wall stopped sticks")
	f.t = 6.0 / ArrowFlight.SPEED + 0.5
	f._process(0.0)
	check(not f.is_queued_for_deletion(), "it stays in the wood a while")
	check(f.stuck_seen, "and thunked when it went in")
	f._process(ArrowFlight.STICK_SECONDS)
	check(f.is_queued_for_deletion(), "then it's gone (its drop lies below)")
	f.free()
	var g := ArrowFlight.new()
	g.launch(Vector3.ZERO, 0.0, 6.0, true)
	g.cut(3.0)
	check(not bool(g.stuck), "struck a body on the way: no sticking")
	g.t = 1.0
	g._process(0.0)
	check(g.is_queued_for_deletion(), "gone at once")
	g.free()


func test_the_thunk_is_short_and_quiet() -> void:
	var w := Sfx.thunk()
	var n := w.data.size() / 2
	check_near(float(n) / Sfx.RATE, Sfx.THUNK_LENGTH, 0.01, "about 0.3 s")
	var peak := 0
	for i in n:
		var v := w.data.decode_s16(i * 2)
		peak = maxi(peak, absi(v))
	check(peak > 2000 and peak <= int(0.36 * 32767.0), "heard, but under a blow (peak %d)" % peak)


func test_the_client_draws_the_arrow_stuck_in_the_wall() -> void:
	WorldGen.reset()
	_clear()
	var at := _open()
	_wall(at)
	var Client := load("res://client/client.gd")
	var c: Node = Client.new()
	var world := Node3D.new()
	c.add_child(world)
	var body := Node3D.new()
	world.add_child(body)
	body.position = _ground(at + Vector2(0, -6.0))
	c.avatars[7] = {"node": body, "yaw": 0.0, "swing_token": 1}
	c._loose(7, "short_bow", "heavy", 1)
	var f = c.arrows_in_flight.get(7)
	check(f is ArrowFlight and bool(f.stuck), "it will stick in the wall")
	check(float(f.distance) > 6.0 and float(f.distance) < 8.0, "where the wall stands: %.2f" % float(f.distance))
	check_eq(int(c.arrows_stuck), 1, "counted")
	c.free()
	_clear()
