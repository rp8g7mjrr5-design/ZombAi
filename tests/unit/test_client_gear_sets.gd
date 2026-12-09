extends TestCase
## Client stream: gear sets, so no two travellers look alike (a wool mantle on some, Carved.wears_mantle).


func test_some_travellers_wear_a_mantle() -> void:
	var n := 0
	for sd in 300:
		if Carved.wears_mantle(sd):
			n += 1
		check(Carved.wears_mantle(sd) == Carved.wears_mantle(sd), "steady per traveller")
	check(n > 70 and n < 130, "about one in %d (%d of 300)" % [Carved.MANTLE_ONE_IN, n])


func test_shape_and_parts() -> void:
	var st := Carved.style({"body": 1, "headwear": 0, "hair": 1, "beard": 0}, 5)
	st.mantle = true
	var shape := RealBody.shape_of(st)
	check(shape.mantle, "a bare head shows the mantle")
	check(RealBody.parts_of(shape).has("mantle:1"), "the mantle is a part, sized to the build")
	var plain := st.duplicate()
	plain.mantle = false
	check(RealBody.key_of(RealBody.shape_of(plain)) != RealBody.key_of(shape), "its own mesh")
	var hooded := st.duplicate()
	hooded.headwear = 1
	check(not RealBody.shape_of(hooded).mantle, "a hood has its own cowl")
	var dead := Carved.zombai_style(0)
	dead.mantle = true
	check(not RealBody.shape_of(dead).mantle, "the Zombai keep their few shapes")
	check(not RealBody.parts_of(RealBody.shape_of(plain)).has("mantle:1"), "no mantle, no part")


func test_the_mantle_is_closed_and_painted_as_itself() -> void:
	var a := RealBody.part_arrays("mantle:1", 1)
	var t: PackedInt32Array = a.tris
	check(t.size() > 300, "a mantle has triangles (%d)" % (t.size() / 3))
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
	check_eq(int((a.uvs as PackedVector2Array)[0].y), RealBody.R_MANTLE, "tells the shader it is the mantle")
	var lo := Vector3.ONE * INF
	for v in a.verts:
		lo = lo.min(v)
	check(lo.y > 1.2, "it ends at the chest, clear of the arms' swing (%.2f)" % lo.y)
	RealBody.forget()


func test_the_far_figure_wears_it_too() -> void:
	var st := Carved.style({"body": 1, "headwear": 0}, 5)
	st.mantle = false
	var n0 := Carved.parts(st).size()
	st.mantle = true
	check_eq(Carved.parts(st).size(), n0 + 1, "one more carved part")
	st.headwear = 1
	var hooded := Carved.parts(st).size()
	st.mantle = false
	check_eq(Carved.parts(st).size(), hooded, "and none under a hood")
