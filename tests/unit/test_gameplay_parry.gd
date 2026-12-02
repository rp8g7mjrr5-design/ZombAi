extends TestCase
## Combat 2: the parry. A guard raised no more than Guard.PARRY_WINDOW before a grab from in
## front lands takes all of it, costs no stamina, staggers the walker for Gloam.PARRY_STAGGER
## and goes out as s2c_block(..., "parry") so everyone in view hears the crack. Raised
## earlier it is an ordinary block; winded or turned away there is no parry.

const ServerScript := preload("res://server/server.gd")
const DT := GameConfig.TICK_DT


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


## A walker `offset` from us (we face +z) winds up a grab; we raise the guard `before`
## seconds ahead of it closing (no raise if `before` < 0). Returns [health lost, stamina lost,
## the walker].
func _grab_with_guard(srv: Node, here: Vector3, offset: Vector3, before: float) -> Array:
	var w := Gloam.summon(srv.gloam, 1, here, 0.0, srv.test_now)
	w.pos = here + offset
	var hp0 := float(srv.vitals_of(1).hp)
	var st0 := float(srv.vitals_of(1).stamina)
	var t0: float = srv.test_now
	var raised := before < 0.0
	while srv.test_now < t0 + 3.0 and int(w.grabs) == 0:
		srv.test_now += DT
		if not raised and str(w.state) == "grab" and float(w.grab_at) - srv.test_now <= before:
			srv.block_request(1, true)
			raised = true
			srv.test_outbox.clear()
		srv._tick()
	return [hp0 - float(srv.vitals_of(1).hp), st0 - float(srv.vitals_of(1).stamina), w]


func test_the_window() -> void:
	var g := Guard.raise(10.0)
	check(Guard.parries(g, 10.0, false), "the instant it goes up")
	check(Guard.parries(g, 10.0 + Guard.PARRY_WINDOW, false), "the last of the window")
	check(not Guard.parries(g, 10.0 + Guard.PARRY_WINDOW + 0.05, false), "raised earlier: a block")
	check(not Guard.parries(g, 9.9, false), "a blow before the guard went up")
	check(not Guard.parries({}, 10.0, false), "no guard, no parry")
	check(not Guard.parries(g, 10.1, true), "winded: no parry")
	check(not Guard.parries(g, NAN, false), "a broken clock parries nothing")


func test_gloam_parried_staggers() -> void:
	var st := Gloam.new_state()
	var w := Gloam.summon(st, 1, Vector3.ZERO, 0.0, 5.0)
	check(Gloam.parried(st, int(w.id), 5.0), "known walker")
	check_eq(str(w.state), "stagger")
	check_near(float(w.until), 5.0 + Gloam.PARRY_STAGGER, 0.0001)
	check(Gloam.PARRY_STAGGER > Gloam.GRAB_RECOVER, "longer than its own recovery: a free swing")
	check(not Gloam.parried(st, 999, 5.0), "unknown walker")


func test_a_late_guard_parries_the_grab() -> void:
	var here := _field()
	var srv := _server(here)
	var got := _grab_with_guard(srv, here, Vector3(0, 0, 1.2), 0.15)
	var w: Dictionary = got[2]
	check_eq(int(w.grabs), 1, "it grabbed")
	check_near(float(got[0]), 0.0, 0.0001, "nothing gets through")
	check(float(got[1]) <= 0.0, "no stamina paid")
	check_eq(str(w.state), "stagger", "the walker reels")
	check(float(w.until) - float(srv.test_now) > Gloam.GRAB_RECOVER, "for longer than its recovery")
	check_eq(int(srv.sessions[1].get("parries", 0)), 1)
	var told := _sent(srv, "s2c_block")
	check_eq(told.size(), 1, "the crack goes out")
	check_eq(told[0], [1, true, Gloam.grab_damage("walker"), "parry"])
	check(Guard.is_up(srv.sessions[1].guard), "the guard stays up")
	srv.free()


func test_an_early_guard_only_blocks() -> void:
	var here := _field()
	var srv := _server(here)
	var got := _grab_with_guard(srv, here, Vector3(0, 0, 1.2), Guard.PARRY_WINDOW + 0.3)
	check_near(float(got[0]), Gloam.grab_damage("walker") * (1.0 - Vitals.BLOCK_SHARE), 0.01, "a block's share")
	check(float(got[1]) > 0.0, "paid in stamina")
	check(str(got[2].state) != "stagger", "the walker just recovers")
	check_eq(int(srv.sessions[1].get("parries", 0)), 0)
	check_eq(str(_sent(srv, "s2c_block")[0][3]), "", "a knock, not a crack")
	srv.free()


func test_no_parry_from_behind_or_winded() -> void:
	var here := _field()
	var srv := _server(here)
	var got := _grab_with_guard(srv, here, Vector3(0, 0, -1.2), 0.15)
	check_near(float(got[0]), Gloam.grab_damage("walker"), 0.01, "turned away: the whole grab")
	check_eq(int(srv.sessions[1].get("parries", 0)), 0)
	srv.free()
	srv = _server(here)
	srv.vitals_of(1).winded_until = srv.test_now + 10.0
	got = _grab_with_guard(srv, here, Vector3(0, 0, 1.2), 0.15)
	check(float(got[0]) > 0.0, "winded: the guard takes nothing, nor parries")
	check_eq(int(srv.sessions[1].get("parries", 0)), 0)
	check(str(got[2].state) != "stagger", "and the walker doesn't reel")
	srv.free()


func test_the_crack_sounds_its_own() -> void:
	var w := Sfx.parry_crack()
	check_eq(w.data.size(), int(Sfx.RATE * Sfx.PARRY_CRACK_LENGTH) * 2)
	var peak := 0
	for i in range(0, w.data.size(), 2):
		peak = maxi(peak, absi(w.data.decode_s16(i)))
	check(peak > 3000, "clearly audible")
	check(peak < 32767 * 0.5, "restrained: under half full scale")
	check(w.data != Sfx.guard_knock().data, "not a knock on the guard")
	check(w.data != Sfx.thwack().data, "not a landed blow")
