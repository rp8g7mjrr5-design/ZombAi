extends TestCase
## Tumbled (Gloam.parried on a sprinter): a parried sprinter's swipe throws it off its feet,
## down on the ground for TRIP_SECONDS, so a haymaker finishes it (GROUND_HEAVY). Walkers still
## only reel.


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _swiping(g: Dictionary, kind: String) -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, 1, kind)
	w.state = "grab"
	w.prey = 1
	w.grab_at = 0.45
	return w


func test_a_parried_sprinter_tumbles() -> void:
	var g := Gloam.new_state()
	var w := _swiping(g, "sprinter")
	check(Gloam.parried(g, int(w.id), 0.4, _here() + Vector3(0, 0, -1.4)), "parried")
	check_eq(str(w.state), "trip", "off its feet")
	check(is_equal_approx(float(w.until), 0.4 + Gloam.TRIP_SECONDS), "for a whole trip")
	check(not w.has("shove"), "it falls where it is")
	check_eq(int(g.get("tumbles", 0)), 1, "counted")


func test_a_tumbled_sprinter_is_finished_by_a_bare_haymaker() -> void:
	var g := Gloam.new_state()
	var w := _swiping(g, "sprinter")
	Gloam.parried(g, int(w.id), 0.4)
	var fists := Weapons.damage(Weapons.FISTS, "heavy")
	var at := 0.4 + Gloam.TRIP_FALL
	check(Gloam.is_down(w, at), "down on the ground once it has gone over")
	check(fists * Gloam.GROUND_HEAVY >= Gloam.max_hp("sprinter"), "a bare finish is enough for a sprinter")
	var r := Gloam.strike(g, int(w.id), 1, _here(), at, fists, true)
	check(bool(r.down), "one haymaker on the ground puts it down")


func test_a_walker_still_only_reels() -> void:
	var g := Gloam.new_state()
	var w := _swiping(g, "walker")
	Gloam.parried(g, int(w.id), 0.4)
	check_eq(str(w.state), "stagger", "a walker reels, as before")
