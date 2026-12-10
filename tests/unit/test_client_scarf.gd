extends TestCase
## Client stream: gear sets, so no two travellers look alike: a neckerchief on some (Carved.scarf_of).


func test_some_travellers_wear_a_neckerchief_in_a_few_dyes() -> void:
	var n := 0
	var dyes := {}
	for sd in 400:
		var k := Carved.scarf_of(sd)
		check_eq(Carved.scarf_of(sd), k, "steady per traveller")
		if k >= 0:
			n += 1
			dyes[k] = true
			check(k < Palette.SCARF_DYES.size(), "a real dye")
	check(n > 70 and n < 130, "about one in %d (%d of 400)" % [Carved.SCARF_ONE_IN, n])
	check_eq(dyes.size(), Palette.SCARF_DYES.size(), "every dye turns up")


func test_shape_and_parts() -> void:
	var st := Carved.style({"body": 1, "headwear": 0, "hair": 1, "beard": 0}, 5)
	st.mantle = false
	st.scarf = 2
	var shape := RealBody.shape_of(st)
	check_eq(int(shape.scarf), 2, "a bare throat shows it")
	check(RealBody.parts_of(shape).has("scarf:2"), "a part per dye")
	var other := st.duplicate()
	other.scarf = 0
	check(RealBody.key_of(RealBody.shape_of(other)) != RealBody.key_of(shape), "each dye its own mesh")
	var plain := st.duplicate()
	plain.scarf = -1
	check(not RealBody.key_of(RealBody.shape_of(plain)).contains(".k"), "no neckerchief, the old key")
	var hooded := st.duplicate()
	hooded.headwear = 1
	check_eq(int(RealBody.shape_of(hooded).scarf), -1, "a hood's cowl covers the throat")
	var mantled := st.duplicate()
	mantled.mantle = true
	check_eq(int(RealBody.shape_of(mantled).scarf), -1, "so does a mantle's collar")
	var dead := Carved.zombai_style(0)
	dead.scarf = 1
	check_eq(int(RealBody.shape_of(dead).scarf), -1, "the Zombai keep their few shapes")


func test_the_neckerchief_is_closed_and_sits_at_the_neck() -> void:
	var a := RealBody.part_arrays("scarf:0", 1)
	var t: PackedInt32Array = a.tris
	check(t.size() > 150, "it has triangles (%d)" % (t.size() / 3))
	var uses := {}
	for i in range(0, t.size(), 3):
		for e in [[t[i], t[i + 1]], [t[i + 1], t[i + 2]], [t[i + 2], t[i]]]:
			var k := Vector2i(mini(e[0], e[1]), maxi(e[0], e[1]))
			uses[k] = uses.get(k, 0) + 1
	var open := 0
	for k in uses:
		if uses[k] == 1:
			open += 1
	check_eq(open, 0, "a closed surface")
	var lo := Vector3.ONE * INF
	var hi := -Vector3.ONE * INF
	for v in a.verts:
		lo = lo.min(v)
		hi = hi.max(v)
	check(lo.y > 1.38 and hi.y < 1.56, "round the neck, clear of chin and chest (%.2f..%.2f)" % [lo.y, hi.y])
	check(hi.z - lo.z < 0.22 and hi.x - lo.x < 0.22, "a cloth, not a collar of armour")
	RealBody.forget()


func test_the_far_figure_wears_it_too() -> void:
	var st := Carved.style({"body": 1, "headwear": 0, "hair": 1, "beard": 0}, 5)
	st.mantle = false
	st.scarf = 1
	var found := false
	for p in Carved.parts(st):
		if (p[2] as Color).is_equal_approx(Palette.SCARF_DYES[1]):
			found = true
	check(found, "a band in its dye on the carved figure")
