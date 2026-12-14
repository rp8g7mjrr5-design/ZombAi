extends TestCase
## They come round you (Gloam.FLANK_ANGLE): of the dead hunting one player, the nearest comes
## straight and the others swing out to the player's flanks instead of queueing behind it.
## A lone one, a bound test walker, hounds and crawlers come straight as before.

const DT := 0.05


## Open ground with nothing solid round it on Ashgrove: the others' (80, 0) has a stone outcrop
## 4 m north (solid since the resource nodes are), right on the walkers' line in.
func _here() -> Vector3:
	return Vector3(156, Terrain.height(156, 0), 0)


func _hunter(g: Dictionary, north: float, kind: String = "walker", bound: int = -1) -> Dictionary:
	var w := Gloam.rise(g, _here() + Vector3(0, 0, -north), 0.0, bound, kind)
	w.state = "hunt"
	w.prey = 1
	return w


func _bearing(w: Dictionary, me: Dictionary) -> float:
	return atan2(float(w.pos.x) - float(me.pos.x), float(me.pos.z) - float(w.pos.z))


func _run(g: Dictionary, me: Dictionary, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		t += DT
		Gloam.step(g, [me], [], t, DT, true)


func test_the_second_comes_round() -> void:
	var g := Gloam.new_state()
	var a := _hunter(g, 7.0)
	var b := _hunter(g, 9.5)
	var me := {"id": 1, "pos": _here()}
	_run(g, me, 3.0)
	var gap := absf(angle_difference(_bearing(a, me), _bearing(b, me)))
	check(gap > deg_to_rad(45.0), "the second swung out to a flank (%.0f deg apart)" % rad_to_deg(gap))
	check(absf(_bearing(a, me)) < deg_to_rad(15.0), "the nearest came straight")


func test_the_third_takes_the_other_side() -> void:
	var g := Gloam.new_state()
	_hunter(g, 7.0)
	var b := _hunter(g, 9.5)
	var c := _hunter(g, 12.0)
	var me := {"id": 1, "pos": _here()}
	_run(g, me, 2.5)
	check(signf(_bearing(b, me)) != signf(_bearing(c, me)), "one goes left, one goes right")


func test_the_angles() -> void:
	var g := Gloam.new_state()
	var a := _hunter(g, 7.0)
	var b := _hunter(g, 9.0)
	var c := _hunter(g, 11.0)
	var d := _hunter(g, 13.0)
	var f := Gloam._flanks(g, [{"id": 1, "pos": _here()}])
	check(not f.has(int(a.id)), "the nearest isn't turned")
	check_eq(float(f[int(b.id)]), Gloam.FLANK_ANGLE, "second turns one way")
	check_eq(float(f[int(c.id)]), -Gloam.FLANK_ANGLE, "third the other")
	check(float(f[int(d.id)]) > Gloam.FLANK_ANGLE, "fourth goes wider")


func test_one_already_on_you_keeps_the_sides() -> void:
	var g := Gloam.new_state()
	var a := _hunter(g, 1.2)
	a.state = "grab"
	var b := _hunter(g, 9.0)
	var c := _hunter(g, 11.0)
	var f := Gloam._flanks(g, [{"id": 1, "pos": _here()}])
	check_eq(float(f.get(int(b.id), 0.0)), Gloam.FLANK_ANGLE, "the one grabbing holds the front")
	check_eq(float(f.get(int(c.id), 0.0)), -Gloam.FLANK_ANGLE, "the third still takes the other side")


func test_a_lone_one_comes_straight() -> void:
	var g := Gloam.new_state()
	var a := _hunter(g, 9.0)
	var me := {"id": 1, "pos": _here()}
	_run(g, me, 2.0)
	check(absf(_bearing(a, me)) < deg_to_rad(10.0), "straight in")


func test_bound_hounds_and_crawlers_come_straight() -> void:
	var g := Gloam.new_state()
	var a := _hunter(g, 7.0, "walker", 1)
	var b := _hunter(g, 9.0, "walker", 1)
	var h := _hunter(g, 8.0, "hound")
	var c := _hunter(g, 10.0, "crawler")
	var f := Gloam._flanks(g, [{"id": 1, "pos": _here()}])
	for w in [a, b, h, c]:
		check(not f.has(int(w.id)), "%s not turned" % str(w.kind))


func test_close_in_it_comes_straight() -> void:
	var g := Gloam.new_state()
	_hunter(g, 1.0)
	var b := _hunter(g, Gloam.blow_start("walker") + 1.0)
	var me := {"id": 1, "pos": _here()}
	Gloam.step(g, [me], [], DT, DT, true)
	var tgt: Vector3 = b.target
	check(Vector2(tgt.x - me.pos.x, tgt.z - me.pos.z).length() < 0.01, "inside FLANK_CLOSE it goes for you")
