extends TestCase
## The overreach (Gloam.overreach): a grab dodged late (a close call) closes on air and the walker
## lurches off balance for as long as its recovery would have lasted, so a haymaker now knocks it
## over. Brutes and hounds keep their feet (a brute is buried instead, test_gameplay_buried); only a walker that just missed (recover) overreaches.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _missed(g: Dictionary, kind := "walker") -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, 1, kind)
	w.prey = 1
	w.state = "recover"
	w.until = 1.0 + Gloam.blow_recover(kind)
	return w


func test_a_late_dodge_leaves_it_lurching() -> void:
	var g := Gloam.new_state()
	var w := _missed(g)
	check(Gloam.overreach(g, int(w.id), 1.0), "it overreaches")
	check_eq(str(w.state), "stumble", "off balance")
	check(is_equal_approx(float(w.until), 1.0 + Gloam.blow_recover("walker")), "for as long as its recovery")
	check_eq(int(g.get("overreaches", 0)), 1, "counted")


func test_a_haymaker_then_knocks_it_over() -> void:
	var g := Gloam.new_state()
	var w := _missed(g)
	Gloam.overreach(g, int(w.id), 1.0)
	Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.5), 1.2, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check_eq(str(w.state), "trip", "a bare haymaker puts it on the ground")


func test_it_gets_back_to_the_hunt() -> void:
	var g := Gloam.new_state()
	var w := _missed(g)
	Gloam.overreach(g, int(w.id), 1.0)
	var t := 1.0
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -3.0)}
	while t < 1.0 + Gloam.blow_recover("walker") + 0.2:
		t += DT
		Gloam.step(g, [me], [], t, DT, false)
	check(str(w.state) in ["hunt", "grab"], "back after us: %s" % str(w.state))


func test_brutes_and_hounds_keep_their_feet() -> void:
	var g := Gloam.new_state()
	var b := _missed(g, "brute")
	Gloam.overreach(g, int(b.id), 1.0)
	check_eq(str(b.state), "recover", "a brute keeps its feet (buried instead: test_gameplay_buried)")
	var h := _missed(g, "hound")
	check(not Gloam.overreach(g, int(h.id), 1.0), "a hound doesn't")


func test_only_a_walker_that_just_missed() -> void:
	var g := Gloam.new_state()
	var w := _missed(g)
	w.state = "hunt"
	check(not Gloam.overreach(g, int(w.id), 1.0), "not one that is only hunting")
	check(not Gloam.overreach(g, 999, 1.0), "not an unknown id")
