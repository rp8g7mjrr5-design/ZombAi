extends TestCase
## Combat 1: the block (protocol v18). Hold right click and your guard comes up
## (c2s_block(true)); a walker's grab from in front then lands mostly on it (Vitals.hit's
## blocking: BLOCK_SHARE off for stamina), one from behind still gets through. You walk while
## you guard; a swing or a dodge drops it; lowering always goes.

const ServerScript := preload("res://server/server.gd")
const DT := GameConfig.TICK_DT


## A spot on dry ground well outside the meadow (like test_gameplay_dodge's).
func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x + 12, z) and Gloam.good_ground(x - 12, z):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


func _server(pos: Vector3) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = pos.x
	ch.y = pos.y
	ch.z = pos.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _sent(srv: Node, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if str(m[1]) == method:
			out.append(m[2])
	return out


## Lets a walker standing `offset` from us (we face +z, yaw 0) grab once; returns
## [health lost, stamina lost, the walker].
func _grabbed(srv: Node, here: Vector3, offset: Vector3) -> Array:
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now)
	w.pos = here + offset
	var hp0 := float(srv.vitals_of(1).hp)
	var st0 := float(srv.vitals_of(1).stamina)
	var t0: float = srv.test_now
	while srv.test_now < t0 + 3.0 and int(w.grabs) == 0:
		srv.test_now += DT
		srv._tick()
	return [hp0 - float(srv.vitals_of(1).hp), st0 - float(srv.vitals_of(1).stamina), w]


func test_covers_the_front_not_the_back() -> void:
	var me := Vector3(10, 0, 10)
	check(Guard.covers(0.0, me, me + Vector3(0, 0, 1.2)), "straight ahead (yaw 0 faces +z)")
	check(Guard.covers(0.0, me, me + Vector3(1.0, 0, 0.2)), "off the right shoulder")
	check(Guard.covers(PI / 2.0, me, me + Vector3(1.2, 0, 0)), "ahead when facing +x")
	check(not Guard.covers(0.0, me, me + Vector3(0, 0, -1.2)), "from behind gets through")
	check(not Guard.covers(0.0, me, me + Vector3(1.0, 0, -0.6)), "from behind the shoulder gets through")
	check(Guard.covers(0.0, me, me), "on top of you counts as in front")
	check(not Guard.covers(0.0, me, Vector3(INF, 0, INF)), "from nowhere is not in front")
	check(not Guard.covers(NAN, me, me + Vector3(0, 0, 1)), "a broken facing guards nothing")


func test_check_and_the_walk() -> void:
	var v := Vitals.full()
	check_eq(Guard.check(v, false, false), "")
	check_eq(Guard.check(v, true, false), "busy", "mid-swing")
	check_eq(Guard.check(v, false, true), "busy", "mid-dash")
	check_eq(Guard.check({}, false, false), "dead")
	v.hp = 0.0
	check_eq(Guard.check(v, false, false), "dead")
	var m := Guard.limit_move(Vector2(0, 1))
	check_near(m.length(), Guard.SPEED, 0.0001, "a walk")
	check_eq(Guard.limit_move(m), m, "twice changes nothing")
	check_eq(Guard.limit_move(Vector2(0, 0.1)), Vector2(0, 0.1), "never longer")
	check_eq(Guard.limit_move(Vector2(NAN, 1)), Vector2.ZERO)
	check(Guard.SPEED <= Movement.BACK_SPEED + 0.001, "no faster than a backpedal")


func test_raise_and_lower_tell_everyone() -> void:
	var srv := _server(_field())
	var r: Dictionary = srv.block_request(1, true)
	check(bool(r.ok), "raised: %s" % r)
	check(Guard.is_up(srv.sessions[1].guard), "up")
	var told := _sent(srv, "s2c_block")
	check_eq(told.size(), 1)
	check_eq(told[0], [1, true, 0.0, ""])
	srv.test_outbox.clear()
	check(bool(srv.block_request(1, true).ok), "raising again is fine")
	check_eq(_sent(srv, "s2c_block").size(), 0, "and says nothing")
	srv.block_request(1, false)
	check(not Guard.is_up(srv.sessions[1].get("guard", {})), "down")
	check_eq(_sent(srv, "s2c_block"), [[1, false, 0.0, ""]])
	srv.test_outbox.clear()
	srv.block_request(1, false)
	check_eq(_sent(srv, "s2c_block").size(), 0, "lowering a lowered guard says nothing")
	srv.free()


func test_guarding_is_a_walk_on_the_server() -> void:
	var srv := _server(_field())
	srv._on_input(1, 1, Vector2(0, 1), 0.0)
	check_near(srv.sessions[1].move.length(), 1.0, 0.001, "full speed ahead")
	srv.block_request(1, true)
	check_near(srv.sessions[1].move.length(), Guard.SPEED, 0.001, "raising slows the move you already had")
	srv._on_input(1, 2, Vector2(0, 1), 0.0)
	check_near(srv.sessions[1].move.length(), Guard.SPEED, 0.001, "a held guard walks")
	srv.block_request(1, false)
	srv._on_input(1, 3, Vector2(0, 1), 0.0)
	check_near(srv.sessions[1].move.length(), 1.0, 0.001, "lowered, you run again")
	srv.free()


func test_a_raise_waits_for_your_swing_and_a_swing_drops_it() -> void:
	var srv := _server(_field())
	check(bool(srv.attack_request(1, "light", 0.0).ok), "swinging")
	srv.test_outbox.clear()
	var r: Dictionary = srv.block_request(1, true)
	check_eq(str(r.reason), "busy")
	check_eq(_sent(srv, "s2c_block"), [[1, false, 0.0, "busy"]], "only the raiser hears why")
	srv.test_now += 2.0
	srv._tick()
	check(bool(srv.block_request(1, true).ok), "free again, the guard comes up")
	srv.test_outbox.clear()
	check(bool(srv.attack_request(1, "light", 0.0).ok), "a swing from a guard goes")
	check(not Guard.is_up(srv.sessions[1].get("guard", {})), "and drops it")
	check_eq(_sent(srv, "s2c_block"), [[1, false, 0.0, ""]])
	srv.free()


func test_a_dodge_drops_the_guard() -> void:
	var srv := _server(_field())
	srv.block_request(1, true)
	check(bool(srv.dodge_request(1, PI).ok), "dodge out of a guard")
	check(not Guard.is_up(srv.sessions[1].get("guard", {})), "down")
	check_eq(str(srv.block_request(1, true).reason), "busy", "no guard mid-dash")
	srv.free()


func test_a_raise_stops_a_gather() -> void:
	var srv := _server(_field())
	srv.sessions[1].channel = GatherChannel.start(0, CharacterData.position(srv.sessions[1].character), srv.test_now, 3.0)
	check(GatherChannel.is_active(srv.sessions[1].channel), "gathering")
	srv.block_request(1, true)
	check(not GatherChannel.is_active(srv.sessions[1].channel), "the arms come off the work")
	srv.free()


func test_a_grab_from_in_front_lands_on_the_guard() -> void:
	var here := _field()
	var open := _server(here)
	var bare := _grabbed(open, here, Vector3(0, 0, 1.2))
	check_near(float(bare[0]), Gloam.grab_damage("walker"), 0.01, "no guard: the whole grab")
	open.free()
	var srv := _server(here)
	srv.block_request(1, true)
	srv.test_outbox.clear()
	var got := _grabbed(srv, here, Vector3(0, 0, 1.2))
	check(int(got[2].grabs) == 1, "it grabbed")
	var dmg := Gloam.grab_damage("walker")
	check_near(float(got[0]), dmg * (1.0 - Vitals.BLOCK_SHARE), 0.01, "most of it on the guard")
	check(float(got[1]) > 0.0, "paid in stamina")
	var told := _sent(srv, "s2c_block")
	check_eq(told.size(), 1, "the thud goes out")
	check_eq(int(told[0][0]), 1)
	check(bool(told[0][1]), "still up")
	check_near(float(told[0][2]), dmg * Vitals.BLOCK_SHARE, 0.01, "with what it took off")
	check_eq(int(srv.sessions[1].blocked_grabs), 1)
	srv.free()


func test_a_grab_from_behind_gets_through() -> void:
	var here := _field()
	var srv := _server(here)
	srv.block_request(1, true)
	srv.test_outbox.clear()
	var got := _grabbed(srv, here, Vector3(0, 0, -1.2))
	check(int(got[2].grabs) == 1, "it grabbed")
	check_near(float(got[0]), Gloam.grab_damage("walker"), 0.01, "turned away, the guard does nothing")
	check_eq(_sent(srv, "s2c_block").size(), 0)
	srv.free()


func test_a_knock_down_drops_the_guard() -> void:
	var srv := _server(_field())
	srv.block_request(1, true)
	srv.hurt(1, 1000.0)
	check(not Guard.is_up(srv.sessions[1].get("guard", {})), "you come to with your arms down")
	srv.free()
