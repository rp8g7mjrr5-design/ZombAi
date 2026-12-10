extends TestCase
## Floored (Gloam.BRUTE_BURIED, FOLLOW_UP): two haymakers within FOLLOW_UP on a brute whose fists
## are still buried after a late dodge put it over, down for the finish. One haymaker, a brute
## in its plain recovery, or a second blow after it pulls free, don't.

const ServerScript := preload("res://server/server.gd")


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


## A brute that just slammed the ground at `at` and had the slam dodged late (overreach).
func _buried(g: Dictionary, at: float) -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, 1, "brute")
	w.prey = 1
	w.state = "recover"
	w.until = at + float(Gloam.KINDS.brute.recover)
	check(Gloam.overreach(g, int(w.id), at), "a late dodge buries its fists")
	return w


func _heavy(g: Dictionary, w: Dictionary, at: float, weapon: String = Weapons.FISTS) -> Dictionary:
	return Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.5), at, Weapons.damage(weapon, "heavy"), true)


func test_two_haymakers_floor_a_buried_brute() -> void:
	var g := Gloam.new_state()
	var w := _buried(g, 1.0)
	var r1 := _heavy(g, w, 1.2)
	check(not bool(r1.get("floored", false)), "the first only shakes it")
	check_eq(str(w.state), "recover", "its fists stay in the dirt")
	var t := 1.2 + Weapons.swing_seconds(Weapons.FISTS, "heavy")
	var r2 := _heavy(g, w, t)
	check(bool(r2.get("floored", false)), "the second floors it")
	check(bool(r2.get("felled", false)), "it goes over")
	check_eq(str(w.state), "trip", "on the ground")
	check(Gloam.is_down(w, t + Gloam.TRIP_FALL), "down for the finish")
	check_eq(int(g.get("floored", 0)), 1, "counted")


func test_a_club_floors_it_and_the_finish_lands_deep() -> void:
	var g := Gloam.new_state()
	var w := _buried(g, 1.0)
	_heavy(g, w, 1.0 + 0.75, "wooden_club")
	var t := 1.75 + Weapons.swing_seconds("wooden_club", "heavy")
	check(bool(_heavy(g, w, t, "wooden_club").get("floored", false)), "the club's second haymaker floors it")
	var hp := float(w.hp)
	_heavy(g, w, t + Gloam.TRIP_FALL, "wooden_club")
	check(hp - float(w.hp) > Weapons.damage("wooden_club", "heavy") * 1.2, "the finish lands deeper: %.1f" % (hp - float(w.hp)))


func test_not_in_its_plain_recovery() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, 1, "brute")
	w.state = "recover"
	w.until = 1.0 + float(Gloam.KINDS.brute.recover)
	_heavy(g, w, 1.1)
	check(not bool(_heavy(g, w, 1.9).get("floored", false)), "a slam that hit nothing it could dodge: it keeps its feet")
	check_eq(str(w.state), "recover", "still recovering")


func test_too_slow_or_too_late() -> void:
	var g := Gloam.new_state()
	var w := _buried(g, 1.0)
	_heavy(g, w, 1.2)
	check(not bool(_heavy(g, w, 1.2 + Gloam.FOLLOW_UP + 0.1).get("floored", false)), "too slow: it only shakes it again")
	var g2 := Gloam.new_state()
	var w2 := _buried(g2, 1.0)
	var free_at := float(w2.until)
	_heavy(g2, w2, free_at - 0.5)
	check(not bool(_heavy(g2, w2, free_at + 0.1).get("floored", false)), "once its fists are free it shrugs it off")


func test_light_blows_dont() -> void:
	var g := Gloam.new_state()
	var w := _buried(g, 1.0)
	Gloam.strike(g, int(w.id), 1, _here(), 1.2, Weapons.damage(Weapons.FISTS, "light"), false)
	check(not bool(Gloam.strike(g, int(w.id), 1, _here(), 1.5, Weapons.damage(Weapons.FISTS, "light"), false).get("floored", false)), "jabs don't take its legs")


func test_dev_command_rigs_a_buried_brute() -> void:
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
	var line: String = srv.gloam_command(1, "buried")
	check(line.begins_with("A brute rises") and line.contains("fists in the dirt"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.kind), "brute", "a brute")
	check_eq(str(w.state), "recover", "fists in the dirt")
	var fists := Weapons.damage(Weapons.FISTS, "heavy")
	Gloam.strike(srv.gloam, int(w.id), 1, here, 100.5, fists, true)
	var r := Gloam.strike(srv.gloam, int(w.id), 1, here, 100.5 + Weapons.swing_seconds(Weapons.FISTS, "heavy"), fists, true)
	check(bool(r.get("floored", false)), "two bare haymakers floor it")
	srv.free()


func _wire(id: int, kind: String, state: String) -> PackedFloat32Array:
	return PackedFloat32Array([id, 0, 0, 0, Gloam.STATES.find(state), 0.0, Gloam.KIND_ORDER.find(kind)])


func test_the_client_floors_it_on_the_frame_after_your_close_call() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(5, "brute", "recover"), 1.0)
	v.mark_buried(5, 1.0)
	check(not v.follows_through(5, 1.3), "one haymaker isn't enough")
	v.struck("heavy", [5], [], 1.3)
	check_eq(v.state(5), "recover", "the first only shakes it")
	check(v.follows_through(5, 2.3), "the second, in rhythm, will floor it (the heavier hit-stop)")
	var events := v.struck("heavy", [5], [], 2.3)
	check_eq(v.state(5), "trip", "over it goes, on the frame")
	check(events.any(func(e): return str(e.event) == "trip"), "with its grunt")
	v.feed(_wire(5, "brute", "recover"), 2.4)
	check_eq(v.state(5), "trip", "a late update from before the blow doesn't stand it back up")


func test_the_client_waits_without_a_close_call() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(6, "brute", "recover"), 1.0)
	v.struck("heavy", [6], [], 1.3)
	v.struck("heavy", [6], [], 2.3)
	check_eq(v.state(6), "recover", "a plain recovery: it keeps its feet")
	v.feed(_wire(7, "walker", "recover"), 1.0)
	v.mark_buried(7, 1.0)
	v.struck("heavy", [7], [], 1.3)
	check(v.state(7) != "trip", "only a brute is buried")
	var late := ZombaiView.new()
	late.feed(_wire(8, "brute", "recover"), 1.0)
	late.mark_buried(8, 1.0)
	var free_at := 1.0 + float(Gloam.KINDS.brute.recover) + Gloam.BRUTE_BURIED
	late.struck("heavy", [8], [], free_at - 0.3)
	late.struck("heavy", [8], [], free_at + 0.2)
	check(late.state(8) != "trip", "not once its fists are free")


func test_the_finish_on_a_floored_brute_lands_heavy_too() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(9, "brute", "recover"), 1.0)
	v.mark_buried(9, 1.0)
	v.struck("heavy", [9], [], 1.3)
	v.struck("heavy", [9], [], 2.3)
	var t := 2.3 + Gloam.TRIP_FALL
	check(v.grounded(9, t), "on the ground for the finish")
	check_eq(HitFeel.feel_for("heavy", v.grounded(9, t)), "over", "the finish catches like the follow-through")
	check_eq(HitFeel.feel_for("light", true), "light", "a jab never does")
	check_eq(HitFeel.feel_for("heavy", false), "heavy", "a plain haymaker is a plain haymaker")
