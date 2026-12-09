extends TestCase
## Client stream: each traveller's leathers are tanned their own way (Carved.leather_tint).


func test_tint_is_steady_per_traveller_and_varied_across_them() -> void:
	check(Carved.leather_tint(4242) == Carved.leather_tint(4242), "the same traveller, the same leathers")
	var seen := {}
	for sd in 60:
		seen[str(Carved.leather_tint(sd))] = true
		check(Palette.LEATHER_TINTS.has(Carved.leather_tint(sd)), "a tint from the palette")
	check(seen.size() == Palette.LEATHER_TINTS.size(), "every tanning shows up in a crowd (%d)" % seen.size())
	check(Carved.leather_tint(-7) is Color, "a negative seed is fine")


func test_tints_stay_earthy() -> void:
	for t: Color in Palette.LEATHER_TINTS:
		var c := Color(Palette.LEATHER.r * t.r, Palette.LEATHER.g * t.g, Palette.LEATHER.b * t.b)
		check(c.r >= c.g and c.g >= c.b, "leather stays brown, never green or blue (%s)" % c)
		check(c.s < 0.75 and c.v < 0.75, "muted, not a bright dye (%s)" % c)


func test_far_and_near_figure_wear_the_tint() -> void:
	var look := Appearance.DEFAULT.duplicate()
	var st := Carved.style(look, 1)
	var a := st.duplicate()
	a.leather_tint = Palette.LEATHER_TINTS[0]
	var b := st.duplicate()
	b.leather_tint = Palette.LEATHER_TINTS[2]
	var ca := {}
	for p in Carved.parts(a): ca[(p[2] as Color).to_html()] = true
	var tinted := 0
	for p in Carved.parts(b):
		if not ca.has((p[2] as Color).to_html()): tinted += 1
	check(tinted >= 4, "the carved far figure's leathers darken (%d parts)" % tinted)
	var ma := RealBody.look_material(a)
	var mb := RealBody.look_material(b)
	check(ma != mb, "a different tanning is a different near material")
	check(RealBody.look_material(b) == mb, "and it is shared by everyone tanned alike")
	var pale := st.duplicate()
	pale.leather_tint = Palette.LEATHER_TINTS[1]
	check(RealBody.look_material(pale) != ma, "a tint brighter than 1.0 is not mistaken for none")
	var v: Vector3 = mb.get_shader_parameter("leather_tint")
	check_near(v.x, Palette.LEATHER_TINTS[2].r, 0.001, "the near material carries the tint")
