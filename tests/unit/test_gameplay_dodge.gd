extends TestCase
## Basics 2: the dodge (protocol v16). c2s_dodge(yaw) is a short dash through
## Vitals.spend("dodge") that cancels your swing in its windup and any gather; no invincibility,
## it just takes you out of a walker's reach while its arms are up, so the grab closes on air.

const ServerScript := preload("res://server/server.gd")
const DT := GameConfig.TICK_DT


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A spot on dry ground well outside the meadow (like test_gameplay_ashore_grace's).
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


func _run(srv: Node, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		srv.test_now += DT
		srv._tick()


func _sent(srv: Node, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if str(m[1]) == method:
			out.append(m[2])
	return out


func test_the_dash_covers_its_distance_in_any_ticks() -> void:
	check(Dodge.DISTANCE > Gloam.GRAB_REACH - Gloam.GRAB_START + 0.5, "far enough to leave a raised grab's reach")
	check(Dodge.DASH_SECONDS <= 0.35, "a burst, not a walk")
	for step in [0.05, 0.033, 0.11]:
		var d := Dodge.start(0.0, 10.0)
		var p := Vector3(5, 0, 5)
		var t := 10.0
		while t < 11.0:
			t += step
			p = Dodge.advance(d, p, t)
		check_near(p.z - 5.0, Dodge.DISTANCE, 0.01, "along +z (yaw 0), ticks of %.3f s" % step)
		check_near(p.x, 5.0, 0.01)
		check_eq(Dodge.advance(d, p, t + 1.0), p, "over: it moves nothing more")


func test_heading_follows_the_keys_else_steps_back() -> void:
	check_near(Dodge.heading(Vector2(1, 0), 0.0), PI / 2.0, 0.001, "held right: dash right")
	check_near(absf(Dodge.heading(Vector2.ZERO, 0.0)), PI, 0.001, "nothing held: straight back")
	check_near(Dodge.heading(Vector2.ZERO, PI / 2.0), -PI / 2.0, 0.001)
	check_near(Dodge.heading(Vector2(NAN, 0), 0.3), wrapf(0.3 + PI, -PI, PI), 0.001, "junk keys: back")


func test_check_reasons() -> void:
	var v := Vitals.full()
	check_eq(Dodge.check({}, v, 0.0, 10.0), "")
	check_eq(Dodge.check({}, v, NAN, 10.0), "unknown")
	var d := Dodge.start(0.0, 10.0)
	check_eq(Dodge.check(d, v, 0.0, 10.1), "busy", "mid-dash")
	check_eq(Dodge.check(d, v, 0.0, 10.0 + Dodge.DASH_SECONDS + 0.05), "busy", "recovering")
	check_eq(Dodge.check(d, v, 0.0, 10.0 + Dodge.DASH_SECONDS + Dodge.RECOVER_SECONDS + 0.01), "")
	v.stamina = 0.0
	v.winded_until = 11.0
	check_eq(Dodge.check({}, v, 0.0, 10.5), "winded")
	v.stamina = 3.0
	check_eq(Dodge.check({}, v, 0.0, 12.0), "", "any stamina left buys a last-gasp dodge")


func test_a_dodge_moves_you_spends_stamina_and_tells_everyone() -> void:
	var here := _field()
	var srv := _server(here)
	var r: Dictionary = srv.dodge_request(1, PI / 2.0) # dash along +x
	check(bool(r.ok), "dodged: %s" % r)
	check_near(float(srv.vitals_of(1).stamina), Vitals.MAX_STAMINA - Vitals.COSTS.dodge, 0.01, "paid in stamina")
	var told := _sent(srv, "s2c_dodge")
	check_eq(told.size(), 1)
	check_eq(int(told[0][0]), 1)
	check_near(float(told[0][2]), Dodge.DASH_SECONDS, 0.001)
	check_eq(str(told[0][3]), "")
	_run(srv, 0.6)
	var p := CharacterData.position(srv.sessions[1].character)
	check_near(p.x - here.x, Dodge.DISTANCE, 0.05, "dashed its distance")
	check_near(p.z, here.z, 0.05)
	check_near(p.y, Terrain.height(p.x, p.z), 0.01, "on the ground")
	# Straight away again: refused as busy, and only the dodger hears why.
	srv.test_outbox.clear()
	srv.sessions[1].dodge = Dodge.start(0.0, srv.test_now)
	var again: Dictionary = srv.dodge_request(1, 0.0)
	check_eq(str(again.reason), "busy")
	told = _sent(srv, "s2c_dodge")
	check_eq(told.size(), 1)
	check_near(float(told[0][2]), 0.0, 0.001, "a refusal dashes nowhere")
	check_eq(str(told[0][3]), "busy")
	srv.free()


func test_a_dodge_cuts_your_swing_in_its_windup() -> void:
	var here := _field()
	var srv := _server(here)
	check(bool(srv.attack_request(1, "heavy", 0.0).ok), "swinging")
	srv.test_now += 0.05
	check(bool(srv.dodge_request(1, PI).ok), "dodge out of the windup")
	check(srv.sessions[1].swing.is_empty(), "the swing is gone, its blow never lands")
	_run(srv, 1.5)
	check_eq(_sent(srv, "s2c_swing_hits").size(), 0, "nothing landed")
	srv.free()


func test_dodging_a_raised_grab_makes_it_close_on_air() -> void:
	for dodge in [false, true]:
		var here := _field()
		var srv := _server(here)
		var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now)
		w.pos = here + Vector3(0, 0, 1.2) # in reach, in front of us (yaw 0 faces +z)
		var hp_before := float(srv.vitals_of(1).hp)
		var dodged := false
		var t0: float = srv.test_now
		while srv.test_now < t0 + 3.0:
			srv.test_now += DT
			srv._tick()
			if dodge and not dodged and Gloam.windup_left(w, srv.test_now) > 0.0:
				dodged = bool(srv.dodge_request(1, Dodge.heading(Vector2.ZERO, 0.0)).ok)
				check(dodged, "dodge went")
			if int(w.grabs) > 0 or str(w.state) == "recover":
				break
		var hp := float(srv.vitals_of(1).hp)
		if dodge:
			check(dodged, "saw the arms come up and dodged")
			check_eq(hp, hp_before, "the grab closed on air")
			check_eq(int(w.grabs), 0)
		else:
			check(hp < hp_before, "standing still, the grab lands")
		srv.free()


func test_a_dodge_stops_a_gather() -> void:
	var here := _field()
	var srv := _server(here)
	srv.sessions[1].channel = GatherChannel.start(7, here, srv.test_now, 3.0)
	check(bool(srv.dodge_request(1, 0.0).ok), "dodged")
	check(not GatherChannel.is_active(srv.sessions[1].channel), "hands off the node")
	srv.free()
