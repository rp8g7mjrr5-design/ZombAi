extends TestCase
## Clawed (Gloam.CLAW_EXTRA): a walker that overreaches (its grab dodged late) lunges on and
## claws the nearest of the dead on its line: that one stumbles, its own grab off.

const ServerScript := preload("res://server/server.gd")


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


## A walker at the origin facing +z, its grab just closed on air (recover), and returns it.
func _lunger(g: Dictionary) -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, -1, "walker")
	w.state = "recover"
	w.until = 2.0
	w.yaw = 0.0
	w.prey = 1
	return w


func _other(g: Dictionary, off: Vector3, st: String = "grab", kind: String = "walker") -> Dictionary:
	var o := Gloam.rise(g, _here() + off, 0.0, -1, kind)
	o.state = st
	o.prey = 1
	o.grab_at = 5.0
	return o


func test_the_lunge_claws_the_one_on_its_line() -> void:
	var g := Gloam.new_state()
	var w := _lunger(g)
	var o := _other(g, Vector3(0.3, 0, 2.2))
	check(Gloam.overreach(g, int(w.id), 1.0), "it overreached")
	check_eq(str(o.state), "stumble", "the one in its path takes the claws")
	check_eq(int(w.clawed), int(o.id), "noted")
	check_eq(int(g.claws), 1, "counted")


func test_only_the_nearest() -> void:
	var g := Gloam.new_state()
	var w := _lunger(g)
	var near := _other(g, Vector3(0, 0, 1.6), "hunt")
	var far := _other(g, Vector3(0, 0, 2.4), "hunt")
	Gloam.overreach(g, int(w.id), 1.0)
	check_eq(str(near.state), "stumble", "the nearer")
	check_eq(str(far.state), "hunt", "not both")


func test_who_it_misses() -> void:
	var g := Gloam.new_state()
	var w := _lunger(g)
	var beside := _other(g, Vector3(2.0, 0, 0.2))
	var behind := _other(g, Vector3(0, 0, -1.5))
	var too_far := _other(g, Vector3(0, 0, Gloam.blow_reach("walker") + Gloam.CLAW_EXTRA + 0.5))
	var brute := _other(g, Vector3(0, 0, 1.8), "hunt", "brute")
	Gloam.overreach(g, int(w.id), 1.0)
	check_eq(str(beside.state), "grab", "off to its side")
	check_eq(str(behind.state), "grab", "behind it")
	check_eq(str(too_far.state), "grab", "out of reach")
	check_eq(str(brute.state), "hunt", "a brute shrugs it off")
	check_eq(int(g.get("claws", 0)), 0, "no claws")


func test_the_rig() -> void:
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
	var line: String = srv.gloam_command(1, "crossed")
	check(line.contains("just behind you"), line)
	var a: Dictionary = srv.gloam.walkers[0]
	var b: Dictionary = srv.gloam.walkers[1]
	var ab := Vector2(b.pos.x - a.pos.x, b.pos.z - a.pos.z)
	check(ab.length() <= Gloam.blow_reach("walker") + Gloam.CLAW_EXTRA, "the second is in its lunge's reach (%.2f m)" % ab.length())
	check(absf(Vector2(sin(float(a.yaw)), cos(float(a.yaw))).angle_to(ab)) < 0.1, "and on its line")
	a.state = "recover"
	check(Gloam.overreach(srv.gloam, int(a.id), srv.test_now), "a late dodge")
	check_eq(str(b.state), "stumble", "it claws the one behind you")
	srv.free()


func test_a_committed_grab_keeps_its_line() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, -1, "walker")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 1.0
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, 1.2)}
	Gloam.step(g, [me], [], 0.5, 0.05, true)
	check_near(float(w.yaw), 0.0, 0.01, "early in the windup it turns to you")
	me.pos = _here() + Vector3(2.0, 0, 1.2) # you dodge aside, late
	Gloam.step(g, [me], [], 0.8, 0.05, true)
	check_near(float(w.yaw), 0.0, 0.01, "committed: it keeps lunging where you were")
	check_eq(Dodge.CLOSE_CALL, Gloam.GRAB_COMMIT, "the commit is the close call's window")


func test_the_bot_owes_a_claw_only_on_the_line() -> void:
	var Claw := preload("res://tests/bot_test/behaviours/gameplay_claw.gd")
	var first := {"x": 0.0, "z": 0.0, "yaw": 0.0}
	check(Claw.on_claw_line(first, {"x": 0.0, "z": 2.2}), "the rig's second, 2.2 m on its line")
	check(not Claw.on_claw_line(first, {"x": 0.0, "z": Gloam.blow_reach("walker") + Gloam.CLAW_EXTRA + 0.3}), "shoved past its reach")
	check(not Claw.on_claw_line(first, {"x": 2.0, "z": 0.3}), "shoved off its line")
	check(not Claw.on_claw_line(first, {"x": 0.0, "z": -1.0}), "behind it")
