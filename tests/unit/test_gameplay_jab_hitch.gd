extends TestCase
## The jab's hitch (Gloam.JAB_HITCH, owner 2026-12-11: "the combat isn't really fun"): a light
## blow knocks a walker coming at you back a step, briefly, so a jab lands like a blow and not a
## swing at air. Never a lock (JAB_EVERY), never through a grab (poise), never on the other kinds,
## never knocks the one behind over, and never sets up a follow-through.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _run(g: Dictionary, players: Array, from: float, seconds: float) -> void:
	var t := from
	while t < from + seconds:
		t += DT
		Gloam.step(g, players, [], t, DT, false)


func _hunting(g: Dictionary, kind := "walker", at := Vector3.ZERO) -> Dictionary:
	var w := Gloam.rise(g, _here() + at, 0.0, 1, kind)
	w.state = "hunt"
	w.prey = 1
	w.yaw = PI
	return w


func test_a_jab_knocks_it_back_a_step_then_it_comes_on() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var me := _here() + Vector3(0, 0, -3.0)
	var start: Vector3 = w.pos
	Gloam.strike(g, int(w.id), 1, me, 0.0, 4.0, false)
	check_eq(str(w.state), "stagger", "it hitches")
	check_eq(int(g.get("hitches", 0)), 1)
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.01)
	var moved := Vector2(w.pos.x - start.x, w.pos.z - start.z)
	check(moved.y > Gloam.JAB_SHOVE * 0.6 and moved.y < Gloam.JAB_SHOVE * 1.3, "about %.1f m back, away from you: %.2f" % [Gloam.JAB_SHOVE, moved.y])
	check(absf(moved.x) < 0.05, "straight away from you")
	_run(g, [{"id": 1, "pos": me}], Gloam.SHOVE_SECONDS + 0.01, Gloam.JAB_HITCH)
	check_eq(str(w.state), "hunt", "and comes on at you again")


func test_mashing_jabs_never_locks_it() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var me := _here() + Vector3(0, 0, -1.6)
	w.hp = 1000.0
	Gloam.strike(g, int(w.id), 1, me, 0.0, 1.0, false)
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.JAB_HITCH + 0.05)
	check_eq(str(w.state), "hunt", "on again after the hitch")
	Gloam.strike(g, int(w.id), 1, me, Gloam.JAB_HITCH + 0.1, 1.0, false)
	check_eq(str(w.state), "hunt", "a second jab inside JAB_EVERY: no hitch")
	check_eq(int(g.get("hitches", 0)), 1)
	Gloam.strike(g, int(w.id), 1, me, Gloam.JAB_EVERY + 0.01, 1.0, false)
	check_eq(str(w.state), "stagger", "once JAB_EVERY has passed, the next jab hitches it")
	check(Gloam.JAB_HITCH < Gloam.JAB_EVERY * 0.4, "it spends most of the time coming at you")


func test_a_jab_never_stops_a_grab() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var me := _here() + Vector3(0, 0, -1.4)
	w.state = "grab"
	w.grab_at = 0.5
	var r := Gloam.strike(g, int(w.id), 1, me, 0.1, 4.0, false)
	check_eq(str(w.state), "grab", "its arms are up: the grab still comes")
	check(not bool(r.broke_grab), "nothing broken")


func test_only_a_plain_walker_hitches() -> void:
	var g := Gloam.new_state()
	var me := _here() + Vector3(0, 0, -1.6)
	var b := _hunting(g, "brute", Vector3(4, 0, 0))
	Gloam.strike(g, int(b.id), 1, me, 0.0, 4.0, false)
	check(str(b.state) != "stagger", "a brute is steady")
	var s := _hunting(g, "sprinter", Vector3(8, 0, 0))
	Gloam.strike(g, int(s.id), 1, me, 0.0, 4.0, false)
	check(str(s.state) != "stagger", "a sprinter on the run isn't (it is checked off its swipe instead)")


func test_its_step_back_knocks_no_one_over() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var behind := _hunting(g, "walker", Vector3(0, 0, 0.9))
	behind.state = "wander"
	behind.prey = -1
	var me := _here() + Vector3(0, 0, -1.6)
	Gloam.strike(g, int(w.id), 1, me, 0.0, 4.0, false)
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.05)
	check(not str(behind.state) in ["stumble", "trip"], "the one behind keeps its feet")
	check_eq(int(g.get("knocks", 0)), 0)


func test_a_hitch_sets_up_no_follow_through() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g)
	var me := _here() + Vector3(0, 0, -3.0)
	Gloam.strike(g, int(w.id), 1, me, 0.0, 4.0, false)
	_run(g, [{"id": 1, "pos": me}], 0.0, 0.5)
	Gloam.strike(g, int(w.id), 1, me, 0.5, 6.0, true)
	check_eq(str(w.state), "stagger", "the haymaker after a jab only reels it, as before")


func test_the_client_shows_the_hitch_on_the_frame() -> void:
	var v := ZombaiView.new()
	var out := PackedFloat32Array([5.0, 0.0, 1.5, 0.0, float(Gloam.STATES.find("hunt")), 0.0, 0.0])
	v.feed(out, 0.0)
	v.struck("light", [5], [], 1.0)
	check_eq(v.state(5), "stagger", "jabbed: it hitches at once")
	check_eq(v.hitches, 1)
	v.feed(out, 1.5)
	v.struck("light", [5], [], 1.6)
	check_eq(v.state(5), "hunt", "inside JAB_EVERY: only the jerk")
