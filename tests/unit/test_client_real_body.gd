extends TestCase
## Client stream: the realistic survivors and Zombai (RealBody; art bible section 3), sculpted
## in code and slimmed to run: a near and a far body, the carved figure past that.

const LOOK := {"body": 2, "height": 3, "skin": 4, "face": 1, "hair": 3, "hair_colour": 1,
	"beard": 3, "headwear": 0, "tunic": 2, "trousers": 1}


func _span(verts: PackedVector3Array) -> Array:
	var lo := Vector3.ONE * INF
	var hi := -Vector3.ONE * INF
	for v in verts:
		lo = lo.min(v)
		hi = hi.max(v)
	return [lo, hi]


func test_every_option_builds_a_far_body() -> void:
	# LOD 1 is cheap to build, so every choice of every shaping option is tried there
	var seen := {}
	for key in ["body", "face", "hair", "beard", "headwear"]:
		for i in Appearance.count(key):
			var lk := LOOK.duplicate()
			lk[key] = i
			var a := RealBody.figure_arrays(RealBody.shape_of(Carved.style(lk, 7)), 1)
			var tris: int = (a.tris as PackedInt32Array).size() / 3
			check(tris > 1500 and tris <= RealBody.MAX_TRIS_FAR, "%s %d: %d far triangles" % [key, i, tris])
			seen[tris] = true
	check(seen.size() >= 8, "options change the shape (%d distinct)" % seen.size())


func test_near_bodies_stay_in_budget() -> void:
	for st in [Carved.style(LOOK, 7), Carved.zombai_style(1)]:
		var a := RealBody.figure_arrays(RealBody.shape_of(st), 0)
		var tris: int = (a.tris as PackedInt32Array).size() / 3
		check(tris > 10000 and tris <= RealBody.MAX_TRIS, "near body %d triangles" % tris)
		var s := _span(a.verts)
		check(s[1].y > 1.72 and s[1].y < 1.9, "about 1.8 m before height scaling (%.2f)" % s[1].y)
		check(s[0].y > -0.03 and s[0].y < 0.03, "stands on its soles (%.3f)" % s[0].y)
		check(s[1].x - s[0].x < 0.85, "arms by its sides (%.2f m across)" % (s[1].x - s[0].x))


func test_skinned_to_the_avatar_skeleton() -> void:
	var a := RealBody.figure_arrays(RealBody.shape_of(Carved.style(LOOK, 7)), 1)
	var bones: PackedInt32Array = a.bones
	var weights: PackedFloat32Array = a.weights
	var verts: PackedVector3Array = a.verts
	var n := AvatarSkeleton.names().size()
	var bad := 0
	for i in range(0, weights.size(), 4):
		var sum := weights[i] + weights[i + 1] + weights[i + 2] + weights[i + 3]
		for j in 4:
			if weights[i + j] > 0.0 and (bones[i + j] < 0 or bones[i + j] >= n):
				bad += 1
		if absf(sum - 1.0) > 0.001:
			bad += 1
	check_eq(bad, 0, "every vertex's weights sum to one on real bones")
	var top := 0
	var low := 0
	for i in verts.size():
		if verts[i].y > verts[top].y:
			top = i
		if verts[i].y < verts[low].y:
			low = i
	check_eq(bones[top * 4], AvatarSkeleton.index_of("Head"), "the crown rides the head")
	check(bones[low * 4] in [AvatarSkeleton.index_of("LeftFoot"), AvatarSkeleton.index_of("RightFoot")], "the soles ride the feet")


func test_dressing_keeps_one_material_and_the_carved_far_figure() -> void:
	var sk := Carved.skinned(7, LOOK)
	RealBody.dress(sk, Carved.style(LOOK, 7), true)
	check(RealBody.is_dressed(sk), "dressed at once when asked to build now")
	var near := sk.get_node("Real0") as MeshInstance3D
	var shadow := sk.get_node("RealShadow") as MeshInstance3D
	var far := sk.get_node("Real1") as MeshInstance3D
	var carved := sk.get_node("Mesh") as MeshInstance3D
	check(near.mesh == RealBody.meshes_now(RealBody.shape_of(Carved.style(LOOK, 7)))[0], "built once, shared by every figure in this look")
	check_eq(near.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the near body casts no shadow")
	check_eq(shadow.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the far body casts it")
	check_near(near.visibility_range_end, far.visibility_range_begin, 0.001, "far takes over where near ends")
	check_near(carved.visibility_range_begin, far.visibility_range_end, 0.001, "the carved figure takes over past that")
	check(carved.visible, "the carved figure stays as the far stand-in")
	check((near.material_override as ShaderMaterial).get_shader_parameter("tunic_dye") == Carved.style(LOOK, 7).tunic, "the look's dye reaches the body")
	check(near.material_override == RealBody.look_material(Carved.style(LOOK, 7)), "one material per look, shared")
	check(far.material_override == near.material_override, "near and far share it")
	expect_error("Parameter \"m\" is null") # freeing a skinned figure in the headless dummy renderer
	sk.free()
	RealBody.forget()


func test_quality_sets_the_ranges() -> void:
	var was := Quality.level
	Quality.use(Quality.LOW)
	var low: Array = RealBody.ranges.duplicate()
	Quality.use(Quality.HIGH)
	var high: Array = RealBody.ranges.duplicate()
	Quality.use(was)
	check(float(low[0]) < float(high[0]) and float(low[1]) < float(high[1]), "Low draws the full body nearer than High")
