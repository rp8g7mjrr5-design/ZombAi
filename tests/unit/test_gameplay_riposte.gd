extends TestCase
## The riposte (Gloam.RIPOSTE): the first blow on a walker reeling from a parry, while
## PARRY_STAGGER lasts, hits RIPOSTE times as hard. Only the first, only in time.


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _parried(g: Dictionary) -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, 1, "walker")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 0.9
	Gloam.parried(g, int(w.id), 0.8)
	return w


func test_the_first_blow_after_a_parry_hits_harder() -> void:
	var g := Gloam.new_state()
	var w := _parried(g)
	var fists := Weapons.damage(Weapons.FISTS, "heavy")
	var r := Gloam.strike(g, int(w.id), 1, _here() + Vector3(0, 0, -1.5), 1.4, fists, true)
	check(bool(r.riposte), "a riposte")
	check(is_equal_approx(float(w.hp), Gloam.max_hp("walker") - fists * Gloam.RIPOSTE), "x%.1f: %.1f left" % [Gloam.RIPOSTE, float(w.hp)])
	check_eq(int(g.get("ripostes", 0)), 1, "counted")


func test_only_the_first() -> void:
	var g := Gloam.new_state()
	var w := _parried(g)
	Gloam.strike(g, int(w.id), 1, _here(), 1.2, 4.0, false)
	var before := float(w.hp)
	var r := Gloam.strike(g, int(w.id), 1, _here(), 1.5, 4.0, false)
	check(not bool(r.riposte), "the second blow is plain")
	check(is_equal_approx(before - float(w.hp), 4.0), "4 off, no more")


func test_too_late_is_plain() -> void:
	var g := Gloam.new_state()
	var w := _parried(g)
	var r := Gloam.strike(g, int(w.id), 1, _here(), 0.8 + Gloam.PARRY_STAGGER + 0.1, 4.0, false)
	check(not bool(r.riposte), "after the reel: no riposte")


func test_no_parry_no_riposte() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, 1, "walker")
	w.state = "hunt"
	w.prey = 1
	var r := Gloam.strike(g, int(w.id), 1, _here(), 1.0, 4.0, false)
	check(not bool(r.riposte), "a plain blow")
