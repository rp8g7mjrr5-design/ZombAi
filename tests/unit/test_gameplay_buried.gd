extends TestCase
## Buried (Gloam.BRUTE_BURIED): a brute's slam dodged late (a close call, Gloam.overreach) leaves
## its fists in the ground: it keeps its feet, but recovers BRUTE_BURIED longer.


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func test_a_late_dodge_buries_the_brutes_fists() -> void:
	var g := Gloam.new_state()
	var b := Gloam.rise(g, _here(), 0.0, 1, "brute")
	b.prey = 1
	b.state = "recover"
	b.until = 1.0 + Gloam.blow_recover("brute")
	check(Gloam.overreach(g, int(b.id), 1.0), "it counts")
	check_eq(str(b.state), "recover", "on its feet")
	check(is_equal_approx(float(b.until), 1.0 + Gloam.blow_recover("brute") + Gloam.BRUTE_BURIED), "recovers BRUTE_BURIED longer")
	check_eq(int(g.get("buried", 0)), 1, "counted")


func test_it_stays_put_until_then() -> void:
	var g := Gloam.new_state()
	var b := Gloam.rise(g, _here(), 0.0, 1, "brute")
	b.prey = 1
	b.state = "recover"
	b.until = 1.0 + Gloam.blow_recover("brute")
	Gloam.overreach(g, int(b.id), 1.0)
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -3.0)}
	var t := 1.0
	var at: Vector3 = b.pos
	while t < 1.0 + Gloam.blow_recover("brute") + Gloam.BRUTE_BURIED - 0.1:
		t += 0.05
		Gloam.step(g, [me], [], t, 0.05, false)
	check_eq(str(b.state), "recover", "still buried just before the end")
	check(Vector2(b.pos.x - at.x, b.pos.z - at.z).length() < 0.01, "and hasn't moved")
