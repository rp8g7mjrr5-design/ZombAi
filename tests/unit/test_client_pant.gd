extends TestCase
## Client stream: a winded traveller gasps through an open mouth (AvatarAnimator.pant, RealBody.set_pant).


func test_the_mouth_opens_as_the_breath_runs_out() -> void:
	var a := AvatarAnimator.new()
	check_eq(a.pant(), 0.0, "fresh: mouth shut")
	a.winded = AvatarAnimator.PANT_FROM
	check_eq(a.pant(), 0.0, "a little blown: still shut")
	a.winded = 1.0
	check_near(a.pant(), 1.0, 0.001, "fully winded: gasping")
	a.winded = 0.6
	check(a.pant() > 0.2 and a.pant() < 0.9, "partway back: half open (%.2f)" % a.pant())


func test_a_material_per_open_mouth() -> void:
	var base := RealBody.look_material(Carved.style({"body": 1}, 11))
	check(RealBody.state_material(base, 0, 0, 0, 0, 0) == base, "nothing on: the look's own material")
	var open := RealBody.state_material(base, 0, 0, 0, 0, RealBody.PANT_STEPS - 1)
	check(open != base, "an open mouth is a copy")
	check_near(float(open.get_shader_parameter("pant")), 1.0, 0.001, "wide open")
	check(RealBody.state_material(base, 0, 0, 0, 0, RealBody.PANT_STEPS - 1) == open, "shared by everyone in that state")
	check(RealBody.state_material(base, 1, 0, 0, 0, 1) != RealBody.state_material(base, 1, 0, 0, 0, 0), "a wince and a gasp are different faces")


func test_set_pant_steps_and_remembers() -> void:
	var sk := Skeleton3D.new()
	check_eq(RealBody.set_pant(sk, 0.0), 0)
	check_eq(RealBody.set_pant(sk, 1.0), RealBody.PANT_STEPS - 1)
	check_eq(int(sk.get_meta("pant_step")), RealBody.PANT_STEPS - 1, "kept on the skeleton")
	check_eq(RealBody.set_pant(sk, 0.5), 1, "half")
	sk.free()
