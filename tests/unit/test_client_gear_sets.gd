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
	st.scarf = -1 # a mantle takes a neckerchief's place: count the mantle alone
	var n0 := Carved.parts(st).size()
	st.mantle = true
	check_eq(Carved.parts(st).size(), n0 + 1, "one more carved part")
	st.headwear = 1
	var hooded := Carved.parts(st).size()
	st.mantle = false
	check_eq(Carved.parts(st).size(), hooded, "and none under a hood")


func test_some_carry_a_satchel_instead_of_a_pack() -> void:
	var n := 0
	for sd in 400:
		if Carved.carries_satchel(sd):
			n += 1
	check(n > 70 and n < 130, "about one in %d (%d of 400)" % [Carved.SATCHEL_ONE_IN, n])
	var st := Carved.style({"body": 2, "headwear": 0}, 9)
	st.satchel = true
	var parts := RealBody.parts_of(RealBody.shape_of(st))
	check(parts.has("satchel:2") and not parts.has("pack:2"), "a satchel instead of the pack")
	st.satchel = false
	check(RealBody.parts_of(RealBody.shape_of(st)).has("pack:2"), "or the pack")
	var dead := Carved.zombai_style(1)
	dead.satchel = true
	check(not RealBody.shape_of(dead).satchel, "the Zombai carry nothing")


func test_the_satchel_is_closed_and_its_strap_painted() -> void:
	var near: PackedInt32Array = RealBody.part_arrays("satchel:1", 0).tris
	check(near.size() > 150 * 3, "a satchel up close has its shape (%d triangles)" % (near.size() / 3))
	var a := RealBody.part_arrays("satchel:1", 1)
	var t: PackedInt32Array = a.tris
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
	check_eq(int((a.uvs as PackedVector2Array)[0].y), RealBody.R_SATCHEL, "tells the shader it is the satchel")
	var st := Carved.style({"body": 1, "headwear": 0}, 9)
	st.satchel = false
	var pack_m := RealBody.look_material(st)
	st.satchel = true
	var sat_m := RealBody.look_material(st)
	check(pack_m != sat_m, "the strap is painted its own way")
	check_eq(float(sat_m.get_shader_parameter("carry")), 1.0, "a sash across the body")
	check_eq(float(pack_m.get_shader_parameter("carry")), 0.0, "or the pack's two straps")
	RealBody.forget()


func test_the_far_figure_carries_it_too() -> void:
	var st := Carved.style({"body": 1, "headwear": 0}, 9)
	st.satchel = false
	var with_pack := Carved.parts(st).size()
	st.satchel = true
	check_eq(Carved.parts(st).size(), with_pack - 4 + 3, "the pack, bedroll and two straps become a satchel and its strap")
