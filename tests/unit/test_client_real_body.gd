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


func test_the_busiest_looks_stay_in_budget() -> void:
	# a broad build under a hood, and a broad build with long hair and a full beard
	for lk in [{"body": 3, "headwear": 1, "beard": 3, "hair": 0}, {"body": 3, "headwear": 0, "beard": 3, "hair": 3}]:
		var look := LOOK.duplicate()
		look.merge(lk, true)
		var shape := RealBody.shape_of(Carved.style(look, 7))
		var near: int = (RealBody.figure_arrays(shape, 0).tris as PackedInt32Array).size() / 3
		var far: int = (RealBody.figure_arrays(shape, 1).tris as PackedInt32Array).size() / 3
		check(near <= RealBody.MAX_TRIS, "%s: %d near triangles" % [lk, near])
		check(far <= RealBody.MAX_TRIS_FAR, "%s: %d far triangles" % [lk, far])
	RealBody.forget()


func test_arms_are_their_own_and_never_web_to_the_belt() -> void:
	# owner, 2026-12-03: "our arms look connected weird to our belt". The sleeves are a part of
	# their own, and nothing at the waist rides an arm bone, so a swinging arm never drags the
	# belt, the hip or the shirt's skirt along with it.
	var arms := []
	for s in ["Left", "Right"]:
		for b in ["UpperArm", "LowerArm", "Hand"]:
			arms.append(AvatarSkeleton.index_of(s + b))
	for key in ["belt:2", "shirt:2:", "jerkin:2", "trousers:2:"]:
		var a := RealBody.part_arrays(key, 1)
		var bad := 0
		for i in (a.verts as PackedVector3Array).size():
			if a.verts[i].y > 1.25:
				continue
			for j in 4:
				if a.weights[i * 4 + j] > 0.0 and a.bones[i * 4 + j] in arms:
					bad += 1
		check_eq(bad, 0, "%s: nothing below the chest rides an arm" % key)
	var sl := RealBody.part_arrays("sleeves:2:", 1)
	var on_arm := 0
	for i in (sl.verts as PackedVector3Array).size():
		if sl.bones[i * 4] in arms:
			on_arm += 1
	check(on_arm > sl.verts.size() * 0.9, "the sleeves ride the arms (%d of %d)" % [on_arm, sl.verts.size()])
	RealBody.forget()


func test_every_part_is_closed_and_knows_its_garment() -> void:
	# a garment's surface never stops at the edge of its box (an open hem or sole showed the dark
	# inside), and each garment tells the shader which seams and stitches to draw
	var shape := RealBody.shape_of(Carved.style({"body": 1, "headwear": 1, "hair": 0, "beard": 0}, 7))
	var want := {"shirt": RealBody.R_SHIRT, "sleeves": RealBody.R_SLEEVE, "jerkin": RealBody.R_JERKIN,
		"belt": RealBody.R_BELT, "boots": RealBody.R_BOOT, "trousers": RealBody.R_TROUSER, "hood": RealBody.R_HOOD,
		"pack": RealBody.R_PACK, "bracers": RealBody.R_BRACER, "wraps": RealBody.R_WRAP}
	for key in RealBody.parts_of(shape):
		if key.begins_with("eyes") or key.begins_with("head"):
			continue # (the face's eyelids are thinner than the far cell)
		var a := RealBody.part_arrays(key, 1)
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
		check_eq(open, 0, "%s is a closed surface" % key)
		var name: String = key.split(":")[0]
		if want.has(name):
			var region := int((a.uvs as PackedVector2Array)[0].y)
			check_eq(region, want[name], "%s tells the shader its garment" % name)
	var z := RealBody.part_arrays("shirt:1:z", 1)
	check_eq(int((z.uvs as PackedVector2Array)[0].y), RealBody.R_ZSHIRT, "a Zombai's shirt has no laces or straps painted on")
	RealBody.forget()


func test_hanging_gear_rides_its_own_bones() -> void:
	var idx := {}
	for b in ["Pack", "Sheath", "Pouch", "Hood", "Chest", "Hips"]:
		idx[b] = AvatarSkeleton.index_of(b)
	var share := func(a: Dictionary, bone: int, pick: Callable) -> Array:
		var n := 0
		var on := 0
		for i in a.verts.size():
			if not pick.call(a.verts[i]):
				continue
			n += 1
			for j in 4:
				if a.bones[i * 4 + j] == bone and a.weights[i * 4 + j] > 0.5:
					on += 1
		return [on, n]
	var pack := RealBody.part_arrays("pack:1", 1)
	var low: Array = share.call(pack, idx.Pack, func(v: Vector3) -> bool: return v.y < 1.35)
	check(low[1] > 0 and low[0] == low[1], "the pack's body swings on its bone (%d of %d)" % low)
	var tops: Array = share.call(pack, idx.Pack, func(v: Vector3) -> bool: return v.y > 1.475)
	check_eq(tops[0], 0, "the straps' tops stay on the shoulders")
	var belt := RealBody.part_arrays("belt:1", 0) # the sheath is too thin for the far mesh
	var tip: Array = share.call(belt, idx.Sheath, func(v: Vector3) -> bool: return v.y < 0.9 and v.x < -0.17 and v.z > 0.09)
	check(tip[1] > 0 and tip[0] == tip[1], "the sheath's tip swings (%d of %d)" % tip)
	var buckle: Array = share.call(belt, idx.Sheath, func(v: Vector3) -> bool: return absf(v.x) < 0.05 and v.z > 0.1)
	check_eq(buckle[0], 0, "the buckle stays on the hips")
	var hood := RealBody.part_arrays("hood:0", 1)
	var face: Array = share.call(hood, idx.Hood, func(v: Vector3) -> bool: return v.z > 0.04 and v.y > 1.55)
	check_eq(face[0], 0, "the hood round the face stays on the head")


func test_materials_catch_light_their_own_way() -> void:
	# The owner's polish list (2026-12-05): leather, wool and iron catch light differently, and
	# a restrained rim light at night so a figure reads against the dark.
	var code := RealBody.material().shader.code
	check(code.contains("global uniform float ember_night"), "the shader reads the night from Emberlight")
	check(not code.contains("%RIM_"), "the night rim's colour is filled in")
	check(code.contains("CLEARCOAT = 0.18 + 0.22 * rub"), "leather has a waxed gloss that rubs higher")
	check(code.contains("RIM = 0.08"), "wool and linen catch the light at their edges")
	check(code.contains("rough = 0.3 + 0.28 * vn("), "iron is worn bright in places and dull in others")
	check(code.contains("EMISSION = NIGHT_RIM * pow(1.0 - facing, 3.0) * ember_night"), "the moonlit edge only shows at night")
	var rim := RealBody.NIGHT_RIM
	check(maxf(rim.r, maxf(rim.g, rim.b)) <= 0.22, "restrained: a faint edge, not a glow (%s)" % rim)
	check(rim.b > rim.r and rim.b > rim.g, "the moonlight's blue, not ember")
