extends TestCase
## The crouch (Crouch, protocol v28): hold C and you creep low. The shambling dead (walkers,
## brutes, crawlers) notice a crouched player only within Crouch.sight_share of their usual
## sight, so a ruin's guard can be worked round and ambushed from behind; sprinters and hounds
## aren't fooled. Crouched you move at a creep (the server caps it); a knock-down stands you up.

const ServerScript := preload("res://server/server.gd")
const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _run(g: Dictionary, players: Array, seconds: float, night: bool) -> void:
	var t := 0.0
	while t < seconds:
		t += DT
		Gloam.step(g, players, [], t, DT, night)


## A walker of `kind` at _here() facing +z (yaw 0), lingering where it rose.
func _walker(g: Dictionary, kind: String = "walker") -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, -1, kind)
	w.yaw = 0.0
	w.until = 1000.0
	return w


## A spot on dry ground well outside the meadow (like test_gameplay_block's).
func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x + 12, z) and Gloam.good_ground(x - 12, z):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


func _session(name: String, pos: Vector3) -> Dictionary:
	var ch := CharacterData.normalize({"name": name})
	ch.x = pos.x
	ch.y = pos.y
	ch.z = pos.z
	return {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}


func _server(pos: Vector3) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	srv.sessions[1] = _session("p1", pos)
	return srv


func _sent(srv: Node, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if str(m[1]) == method:
			out.append([m[0]] + m[2])
	return out


func test_the_creep_and_the_sight() -> void:
	var m := Crouch.limit_move(Vector2(0, 1))
	check_near(m.length(), Crouch.SPEED, 0.0001, "a creep")
	check_eq(Crouch.limit_move(m), m, "twice changes nothing")
	check_eq(Crouch.limit_move(Vector2(0.1, 0)), Vector2(0.1, 0), "never longer")
	check_eq(Crouch.limit_move(Vector2(NAN, 1)), Vector2.ZERO)
	check(Crouch.SPEED < Movement.BACK_SPEED, "slower than a backpedal")
	check(Crouch.SPEED < Guard.SPEED, "slower than walking behind your guard")
	check_near(Crouch.sight_share("walker", false), Crouch.SIGHT_SHARE_DAY, 0.0001)
	check_near(Crouch.sight_share("brute", true), Crouch.SIGHT_SHARE_NIGHT, 0.0001)
	check_eq(Crouch.sight_share("sprinter", false), 1.0, "a sprinter hears you")
	check_eq(Crouch.sight_share("hound", true), 1.0, "a hound smells you")
	check(Gloam.SIGHT_DAY * Crouch.SIGHT_SHARE_DAY > Gloam.SIGHT_BEHIND, "still seen close in front")
	check_eq(Crouch.check(Vitals.full()), "")
	check_eq(Crouch.check({}), "dead")


func test_by_day_a_crouch_halves_what_it_sees_ahead() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	var six := _here() + Vector3(0, 0, 6.0)
	check(Gloam.sees(w, six, false), "standing 6 m ahead by day: seen")
	check(not Gloam.sees(w, six, false, true), "crouched 6 m ahead by day: unseen")
	check(Gloam.sees(w, _here() + Vector3(0, 0, 3.0), false, true), "crouched 3 m ahead: seen")
	check(not Gloam.sees(w, _here() + Vector3(0, 0, -(Gloam.SIGHT_BEHIND + 0.2)), false, true), "behind it, as ever: unseen")
	check(Gloam.sees(w, _here() + Vector3(0, 0, -(Gloam.SIGHT_BEHIND - 0.2)), false, true), "breathing down its neck, crouched or not: seen")


func test_at_night_less_far_all_round() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	var twelve := _here() + Vector3(0, 0, -12.0)
	check(Gloam.sees(w, twelve, true), "standing 12 m behind at night: sensed")
	check(not Gloam.sees(w, twelve, true, true), "crouched 12 m behind at night: not")
	check(Gloam.sees(w, _here() + Vector3(0, 0, -6.0), true, true), "crouched 6 m behind at night: sensed")


func test_sprinters_and_hounds_are_not_fooled() -> void:
	for kind in ["sprinter", "hound"]:
		var g := Gloam.new_state()
		var w := _walker(g, kind)
		check(Gloam.sees(w, _here() + Vector3(0, 0, 8.0), false, true), "%s: crouched 8 m ahead, seen" % kind)
	var g2 := Gloam.new_state()
	var b := _walker(g2, "brute")
	check(not Gloam.sees(b, _here() + Vector3(0, 0, 6.0), false, true), "a brute is fooled like a walker")


func test_a_crouched_creep_in_front_goes_unnoticed_in_the_step() -> void:
	var g := Gloam.new_state()
	var w := _walker(g)
	var me := _here() + Vector3(0, 0, 6.0)
	_run(g, [{"id": 1, "pos": me, "crouch": true}], 1.0, false)
	check(Gloam.unaware(w), "crouched 6 m ahead by day: still unaware (%s)" % w.state)
	_run(g, [{"id": 1, "pos": me}], 0.3, false)
	check_eq(str(w.state), "hunt", "stand up there and it sees you")


func test_crouch_tells_everyone_and_standing_always_goes() -> void:
	var here := _field()
	var srv := _server(here)
	srv.sessions[2] = _session("p2", here + Vector3(3, 0, 0))
	var r: Dictionary = srv.crouch_request(1, true)
	check(bool(r.ok), "crouched: %s" % r)
	check(bool(srv.sessions[1].crouch), "down")
	check_eq(_sent(srv, "s2c_crouch"), [[1, 1, true], [2, 1, true]], "you and whoever is in view")
	srv.test_outbox.clear()
	check(bool(srv.crouch_request(1, true).ok), "crouching again is fine")
	check_eq(_sent(srv, "s2c_crouch").size(), 0, "and says nothing")
	var players: Array = srv.gloam_players()
	for p in players:
		check_eq(bool(p.get("crouch", false)), int(p.id) == 1, "the walkers know who is low: %s" % p)
	srv.crouch_request(1, false)
	check(not bool(srv.sessions[1].crouch), "up")
	check_eq(_sent(srv, "s2c_crouch"), [[1, 1, false], [2, 1, false]])
	srv.test_outbox.clear()
	srv.crouch_request(1, false)
	check_eq(_sent(srv, "s2c_crouch").size(), 0, "standing when stood says nothing")
	srv.free()


func test_crouched_is_a_creep_on_the_server() -> void:
	var srv := _server(_field())
	srv._on_input(1, 1, Vector2(0, 1), 0.0)
	check_near(srv.sessions[1].move.length(), 1.0, 0.001, "full speed ahead")
	srv.crouch_request(1, true)
	check_near(srv.sessions[1].move.length(), Crouch.SPEED, 0.001, "crouching slows the move you already had")
	srv._on_input(1, 2, Vector2(0, 1), 0.0)
	check_near(srv.sessions[1].move.length(), Crouch.SPEED, 0.001, "a held crouch creeps")
	srv.crouch_request(1, false)
	srv._on_input(1, 3, Vector2(0, 1), 0.0)
	check_near(srv.sessions[1].move.length(), 1.0, 0.001, "stood up, you run again")
	srv.free()


func test_a_knock_down_stands_you_up() -> void:
	var srv := _server(_field())
	srv.crouch_request(1, true)
	srv.test_outbox.clear()
	srv.knock_down(1)
	check(not bool(srv.sessions[1].get("crouch", false)), "you come to on your feet")
	check(_sent(srv, "s2c_crouch").has([1, 1, false]), "and are told so")
	srv.free()


func test_a_newcomer_learns_who_is_crouched() -> void:
	var here := _field()
	var srv := _server(here)
	srv.crouch_request(1, true)
	srv.sessions[2] = _session("p2", here + Vector3(3, 0, 0))
	srv.test_outbox.clear()
	srv._send_world_state(2)
	check(_sent(srv, "s2c_crouch").has([2, 1, true]), "p2 sees p1 already low")
	srv.free()
