extends TestCase
## Finish the fallen: a haymaker on a walker that's down (face down in a trip, or a crawler)
## hits Gloam.GROUND_HEAVY times as hard; a light blow, or one on a walker on its feet, doesn't.


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func test_a_haymaker_on_the_fallen_hits_harder() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0)
	w.state = "hunt"
	Gloam.stumble(g, w, 0.0, true)
	var lying := Gloam.TRIP_FALL + 0.3
	check(Gloam.is_down(w, lying), "face down")
	var club := Weapons.damage("wooden_club", "heavy")
	var r := Gloam.strike(g, int(w.id), 1, _here(), lying, 10.0, true)
	check(bool(r.grounded), "the blow knows it was down")
	check_near(float(w.hp), Gloam.max_hp("walker") - 10.0 * Gloam.GROUND_HEAVY, 0.001, "twice as hard")
	check(club * Gloam.GROUND_HEAVY >= Gloam.max_hp("walker"), "one club haymaker finishes a fallen walker")


func test_only_heavies_and_only_on_the_ground() -> void:
	var g := Gloam.new_state()
	var up := Gloam.rise(g, _here(), 0.0)
	up.state = "hunt"
	Gloam.strike(g, int(up.id), 1, _here(), 1.0, 10.0, true)
	check_near(float(up.hp), Gloam.max_hp("walker") - 10.0, 0.001, "on its feet: plain damage")
	var w := Gloam.rise(g, _here(), 0.0)
	w.state = "hunt"
	Gloam.stumble(g, w, 0.0, true)
	Gloam.strike(g, int(w.id), 1, _here(), Gloam.TRIP_FALL + 0.3, 4.0, false)
	check_near(float(w.hp), Gloam.max_hp("walker") - 4.0, 0.001, "a light jab on the fallen: plain damage")
	var going := Gloam.rise(g, _here(), 0.0)
	going.state = "hunt"
	Gloam.stumble(g, going, 0.0, true)
	Gloam.strike(g, int(going.id), 1, _here(), 0.05, 10.0, true)
	check_near(float(going.hp), Gloam.max_hp("walker") - 10.0, 0.001, "not while it's still going over")


func test_crawlers_are_always_down() -> void:
	var g := Gloam.new_state()
	var c := Gloam.rise(g, _here(), 0.0, -1, "crawler")
	c.state = "hunt"
	c.hp = 20.0
	var r := Gloam.strike(g, int(c.id), 1, _here(), 1.0, 9.0, true)
	check(bool(r.grounded), "a crawler is on the ground")
	check_near(float(c.hp), 2.0, 0.001, "a bare haymaker hits it for 18")


func test_the_client_hears_it() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0)
	w.state = "hunt"
	Gloam.stumble(g, w, 0.0, true)
	var v := ZombaiView.new()
	v.feed(Gloam.to_wire_near(g, _here(), GameConfig.VIEW_RANGE, 0.0), 10.0)
	check(not v.grounded(int(w.id), 10.0), "going over: not yet")
	check(v.grounded(int(w.id), 10.0 + Gloam.TRIP_FALL + 0.3), "lying there: down")
	check(not v.grounded(int(w.id), 10.0 + Gloam.TRIP_SECONDS), "back up: not")
	check(not v.grounded(999, 10.0), "unknown: not")
