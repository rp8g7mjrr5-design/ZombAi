extends TestCase
## Client stream: mud and blood build up on a traveller and wash off in water (Grime, RealBody.set_wear).


func test_mud_builds_walking_and_fast_in_a_marsh() -> void:
	var w := Grime.new()
	var p := Vector3.ZERO
	w.step(1, p, 0.016, -10.0, false)
	for i in 200: # 200 m of dry road, 1 m a frame
		p.x += 1.0
		w.step(1, p, 0.016, -10.0, false)
	var walked := w.mud(1)
	check(walked > 0.1 and walked < 0.4, "a long walk muddies the boots (%.2f)" % walked)
	for i in 120: # two seconds wading a marsh
		w.step(1, p, 1.0 / 60.0, -10.0, true)
	check(w.mud(1) > walked + 0.4, "a marsh cakes you fast (%.2f)" % w.mud(1))
	w.step(1, p + Vector3(500, 0, 0), 0.016, -10.0, false)
	check(w.mud(1) < 1.0, "a teleport is not a walk")


func test_blood_and_washing_off() -> void:
	var w := Grime.new()
	w.hurt(2)
	check(w.blood(2) == 0.0, "nobody to spatter before they are seen")
	w.step(2, Vector3.ZERO, 0.016, -10.0, false)
	w.hurt(2)
	w.struck(2)
	check_near(w.blood(2), Grime.BLOOD_HURT + Grime.BLOOD_STRIKE, 0.01, "a grab and a landed blow")
	for i in 60:
		w.step(2, Vector3.ZERO, 1.0 / 60.0, -10.0, true)
	for i in 240: # four seconds standing in the shallows
		w.step(2, Vector3.ZERO, 1.0 / 60.0, 0.5, false)
	check(w.mud(2) == 0.0 and w.blood(2) == 0.0, "clear water washes it all off")
	w.forget(2)
	check(w.mud(2) == 0.0, "forgotten when they leave")


func test_wear_shows_on_both_bodies_and_the_face_only_near() -> void:
	RealBody.forget()
	var look := {"body": 2, "height": 3, "skin": 4, "face": 1, "hair": 3, "hair_colour": 1,
		"beard": 3, "headwear": 0, "tunic": 2, "trousers": 1}
	var sk := Carved.skinned(7, look)
	RealBody.dress(sk, Carved.style(look, 7), true)
	var near := sk.get_node("Real0") as MeshInstance3D
	var far := sk.get_node("Real1") as MeshInstance3D
	var shadow := sk.get_node("RealShadow") as MeshInstance3D
	var base := shadow.material_override
	RealBody.set_wear(sk, 1.0, 0.5)
	check(far.material_override != base and float((far.material_override as ShaderMaterial).get_shader_parameter("mud")) == 1.0, "mud on the far body too")
	check_near(float((near.material_override as ShaderMaterial).get_shader_parameter("blood")), 0.5, 0.001, "blood on the near")
	RealBody.set_wince(sk, 1.0)
	check(float((near.material_override as ShaderMaterial).get_shader_parameter("wince")) == 1.0, "the near face winces through the mud")
	check(float((far.material_override as ShaderMaterial).get_shader_parameter("wince")) == 0.0, "the far one doesn't")
	check(shadow.material_override == base, "the shadow caster keeps the plain look")
	RealBody.set_wear(sk, 0.0, 0.0)
	RealBody.set_wince(sk, 0.0)
	check(near.material_override == base and far.material_override == base, "clean again, the look's own material")
	expect_error("Parameter \"m\" is null") # freeing a skinned figure in the headless dummy renderer
	sk.free()
	RealBody.forget()


func test_water_soaks_you_and_you_dry_from_the_top() -> void:
	var w := Grime.new()
	var p := Vector3(0, 0.0, 0)
	w.step(3, p, 0.016, -10.0, false)
	check(w.wet(3) == 0.0, "dry on dry land")
	for i in 120: # two seconds standing in water 0.6 m deep
		w.step(3, p, 1.0 / 60.0, 0.6, false)
	check_near(w.wet(3), 0.6 / RealBody.WET_HEIGHT, 0.01, "soaked up to the water's depth")
	for i in 120:
		w.step(3, p, 1.0 / 60.0, 0.2, false)
	check_near(w.wet(3), 0.6 / RealBody.WET_HEIGHT - 2.0 * Grime.DRY, 0.01, "shallower water doesn't un-soak you at once")
	for i in 60 * 120:
		w.step(3, p, 1.0 / 60.0, -10.0, false)
	check(w.wet(3) == 0.0, "dry again a while out of it")
	for i in 120:
		w.step(3, p, 1.0 / 60.0, -10.0, true)
	check_near(w.wet(3), Grime.WADE_WET, 0.01, "a marsh soaks you to the knees")


func test_wet_shows_on_the_bodies() -> void:
	RealBody.forget()
	var look := {"body": 1, "headwear": 0}
	var sk := Carved.skinned(8, look)
	RealBody.dress(sk, Carved.style(look, 8), true)
	var base := (sk.get_node("RealShadow") as MeshInstance3D).material_override
	RealBody.set_wear(sk, 0.0, 0.0, 1.0)
	var far := sk.get_node("Real1") as MeshInstance3D
	check(far.material_override != base and float((far.material_override as ShaderMaterial).get_shader_parameter("wet")) == 1.0, "soaked, near and far")
	RealBody.set_wear(sk, 0.0, 0.0, 0.0)
	check(far.material_override == base, "dry: the look's own material")
	check(RealBody.state_material(base, 0, 0, 0, 2) == RealBody.state_material(base, 0, 0, 0, 2), "one copy per state, shared")
	expect_error("Parameter \"m\" is null")
	sk.free()
	RealBody.forget()
