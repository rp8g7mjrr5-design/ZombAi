extends TestCase
## Checked (Gloam.SPRINTER_CHECK): a blow of any weight, a jab too, on a sprinter winding up its
## swipe knocks it off its line: the swipe is off, it reels back, and no swipe lands before it
## comes again. A sprinter just running in isn't checked; a walker's grab still needs a heavy.

const ServerScript := preload("res://server/server.gd")
const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _sprinter(g: Dictionary) -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, 1, "sprinter")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 0.45
	return w


func test_a_jab_checks_a_swipe() -> void:
	var g := Gloam.new_state()
	var w := _sprinter(g)
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -1.2)}
	var start := Vector2(w.pos.x - me.pos.x, w.pos.z - me.pos.z).length()
	var r := Gloam.strike(g, int(w.id), 1, me.pos, 0.2, Weapons.damage(Weapons.FISTS, "light"), false)
	check(bool(r.broke_grab), "the swipe is off")
	check(bool(r.checked), "it says so")
	check_eq(str(w.state), "stagger", "it reels")
	check_eq(int(g.get("checks", 0)), 1, "counted")
	var t := 0.2
	var swipes := 0
	while t < 0.2 + Gloam.SPRINTER_CHECK:
		t += DT
		swipes += (Gloam.step(g, [me], [], t, DT, true).grabs as Array).size()
	check_eq(swipes, 0, "no swipe landed while it reeled")
	check(Vector2(w.pos.x - me.pos.x, w.pos.z - me.pos.z).length() > start + 0.2, "it was knocked back")


func test_a_running_sprinter_isnt_checked() -> void:
	var g := Gloam.new_state()
	var w := _sprinter(g)
	w.state = "hunt"
	var r := Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.2), 0.2, 4.0, false)
	check(not bool(r.checked), "only its swipe")
	check_eq(str(w.state), "hunt", "it keeps coming")


func test_a_walker_grab_still_wants_a_heavy() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, 1, "walker")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 1.0
	var r := Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.2), 0.2, 4.0, false)
	check(not bool(r.checked) and not bool(r.broke_grab), "a jab doesn't stop a walker's grab")
	check_eq(str(w.state), "grab", "its arms stay up")


func test_a_heavy_still_staggers_it() -> void:
	var g := Gloam.new_state()
	var w := _sprinter(g)
	w.hp = 100.0
	var r := Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.2), 0.2, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(bool(r.broke_grab), "the swipe is off")
	check(not bool(r.checked), "a haymaker is a stagger, not a check")
	check_eq(str(w.state), "stagger", "it reels")


func _wire(id: int, kind: String, state: String) -> PackedFloat32Array:
	return PackedFloat32Array([id, 0, 0, 0, Gloam.STATES.find(state), 0.0, Gloam.KIND_ORDER.find(kind)])


func test_the_client_shows_the_check_on_the_frame() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(3, "sprinter", "grab"), 1.0)
	var events := v.struck("light", [3], [], 1.05)
	check_eq(v.state(3), "stagger", "it reels at once")
	check(events.any(func(e): return str(e.event) == "checked"), "with its cry")
	check_eq(v.checks, 1, "counted")
	v.feed(_wire(3, "sprinter", "grab"), 1.15)
	check_eq(v.state(3), "stagger", "a late update from before the jab doesn't put its swipe back")
	v.feed(_wire(4, "sprinter", "hunt"), 1.0)
	v.struck("light", [4], [], 1.05)
	check_eq(v.state(4), "hunt", "a running one only flinches")


func test_dev_command_rigs_a_swiping_sprinter() -> void:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	var here := _here()
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var line: String = srv.gloam_command(1, "check")
	check(line.begins_with("A sprinter rises") and line.contains("swipe winding up"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.kind), "sprinter", "a sprinter")
	check_eq(str(w.state), "grab", "its swipe winding up")
	var r := Gloam.strike(srv.gloam, int(w.id), 1, here, 100.3, Weapons.damage(Weapons.FISTS, "light"), false)
	check(bool(r.checked), "a jab checks it")
	srv.free()


func test_jab_then_haymaker_puts_it_down_bare_handed() -> void:
	var g := Gloam.new_state()
	var w := _sprinter(g)
	var me := _here() + Vector3(0, 0, -1.2)
	Gloam.strike(g, int(w.id), 1, me, 0.2, Weapons.damage(Weapons.FISTS, "light"), false)
	# The haymaker follows the jab's recovery and its own windup.
	var t := 0.2 + Weapons.swing_seconds(Weapons.FISTS, "light") + Weapons.hit_at(Weapons.FISTS, "heavy")
	check(t - 0.2 < Gloam.SPRINTER_CHECK_RIPOSTE, "the window holds a jab and a haymaker (%.2f s)" % (t - 0.2))
	var r := Gloam.strike(g, int(w.id), 1, me, t, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(bool(r.riposte), "it lands as a riposte")
	check(bool(r.down), "down it goes: jab, haymaker")


func test_too_slow_and_its_a_plain_haymaker() -> void:
	var g := Gloam.new_state()
	var w := _sprinter(g)
	var me := _here() + Vector3(0, 0, -1.2)
	Gloam.strike(g, int(w.id), 1, me, 0.2, Weapons.damage(Weapons.FISTS, "light"), false)
	var r := Gloam.strike(g, int(w.id), 1, me, 0.2 + Gloam.SPRINTER_CHECK_RIPOSTE + 0.1, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(not bool(r.riposte), "the moment's gone")
	check(not bool(r.down), "bare hands need the punish")


func test_the_client_punish_lands_heavy() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(5, "sprinter", "grab"), 1.0)
	check(not v.punishes(5, 1.0), "nothing to punish yet")
	v.struck("light", [5], [], 1.05)
	check(v.punishes(5, 1.8), "the next blow punishes it")
	check_eq(HitFeel.feel_for("heavy", v.punishes(5, 1.8)), "over", "with the heavier catch")
	check(not v.punishes(5, 1.05 + Gloam.SPRINTER_CHECK_RIPOSTE + 0.1), "not once the moment's gone")
	v.struck("heavy", [5], [], 1.8)
	check(not v.punishes(5, 1.85), "only the first blow")


func _wire_left(id: int, state: String, left: float) -> PackedFloat32Array:
	return PackedFloat32Array([id, 0, 0, 0, Gloam.STATES.find(state), left, Gloam.KIND_ORDER.find("sprinter")])


func test_the_client_raises_a_fresh_swipe_right_after_a_check() -> void:
	var v := ZombaiView.new()
	v.feed(_wire_left(3, "grab", 0.05), 1.0)
	v.struck("light", [3], [], 1.05)
	check_eq(v.state(3), "stagger", "checked on the frame")
	v.feed(_wire_left(3, "grab", 0.02), 1.15)
	check_eq(v.state(3), "stagger", "the old swipe's late update stays off")
	var events := v.feed(_wire_left(3, "grab", Gloam.windup_seconds("sprinter") - 0.1), 1.3)
	check_eq(v.state(3), "grab", "a fresh swipe's arms come up at once")
	check(events.any(func(e): return str(e.event) == "windup"), "with its telegraph")
