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
		var tris := RealBody.shown_tris(a)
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
	# The look's near body stays built for the wince test next (sculpting it again was about 6 s
	# of the unit run); its materials go, so the wince starts from fresh ones.
	RealBody.forget_materials()


func test_a_face_winces_straining_and_hurt() -> void:
	# the animator's wince: up through a heavy windup, full as it lands, a knock, and a hurt
	var a := AvatarAnimator.new()
	check(a.wince() == 0.0, "a calm face")
	a.swing("heavy", 0.5, 0.1, 0.4)
	var ctx := {"pos": Vector3.ZERO, "yaw": 0.0}
	for i in 15:
		a.step(1.0 / 60.0, ctx)
	var mid := a.wince()
	check(mid > 0.2 and mid < AvatarAnimator.WINCE_HEAVY, "straining as it winds up (%.2f)" % mid)
	for i in 18:
		a.step(1.0 / 60.0, ctx)
	check(a.wince() > 0.95, "screwed up as the blow lands")
	var b := AvatarAnimator.new()
	b.hurt()
	b.step(1.0 / 60.0, ctx)
	check(b.wince() > 0.95, "hurt")
	for i in 60:
		b.step(1.0 / 60.0, ctx)
	check(b.wince() == 0.0, "and easing off by %.1f s" % AvatarAnimator.WINCE_HURT)
	# the near body swaps to its look's wince material, one per level, shared (the look's body
	# was built by the dressing test just before; the materials start fresh)
	RealBody.forget_materials()
	var sk := Carved.skinned(7, LOOK)
	RealBody.dress(sk, Carved.style(LOOK, 7), true)
	var near := sk.get_node("Real0") as MeshInstance3D
	var base := near.material_override
	check_eq(RealBody.set_wince(sk, 1.0), RealBody.WINCE_STEPS - 1, "full wince")
	var full := near.material_override as ShaderMaterial
	check(full != base and float(full.get_shader_parameter("wince")) == 1.0, "a wincing copy of the look's material")
	check((sk.get_node("Real1") as MeshInstance3D).material_override == base, "the far body is left alone")
	RealBody.set_wince(sk, 0.0)
	check(near.material_override == base, "and back")
	var sk2 := Carved.skinned(7, LOOK)
	RealBody.dress(sk2, Carved.style(LOOK, 7), true)
	RealBody.set_wince(sk2, 1.0)
	check((sk2.get_node("Real0") as MeshInstance3D).material_override == full, "shared by everyone in that look")
	expect_error("Parameter \"m\" is null") # freeing a skinned figure in the headless dummy renderer
	sk.free()
	sk2.free()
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
		var near := RealBody.shown_tris(RealBody.figure_arrays(shape, 0))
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
	# wool's nap lifts more than linen's at a turning edge, and the moonlit edge stays faint
	# (art bible section 5: restrained, never a glow)
	check(RealBody.SHEEN_WOOL > RealBody.SHEEN_LINEN and RealBody.SHEEN_LINEN > 0.0, "wool catches more sheen than linen")
	check(RealBody.SHEEN_WOOL <= 0.6, "the sheen lifts an edge, never whitens it")
	check(RealBody.NIGHT_RIM > 0.0 and RealBody.NIGHT_RIM <= 0.2, "the night edge is faint: %.2f" % RealBody.NIGHT_RIM)
	RealBody.forget()
	var code: String = (RealBody.material().shader as Shader).code
	check(not code.contains("%"), "every number is filled into the shader")
	check(code.contains("global uniform float ember_night"), "the night edge follows the world's night")
	check(not code.contains("RIM_TINT"), "no engine rim: it lights the shadowed side and speckles on rough cloth")
	RealBody.forget()


func test_living_faces_blink_out_of_step() -> void:
	# a blink every few seconds, quick (shut well under a fifth of a second), never on a beat
	var blinks := 0
	var shut_time := 0.0
	var was := false
	var dt := 0.01
	var t := 0.0
	var starts := []
	while t < 120.0:
		var s := RealBody.blink_at(t)
		var now := s > 0.5
		if now and not was:
			blinks += 1
			starts.append(t)
		if now:
			shut_time += dt
		was = now
		t += dt
	check(blinks >= 20 and blinks <= 40, "about one blink every %.0f s: %d in two minutes" % [RealBody.BLINK_GAP, blinks])
	check(shut_time / blinks < 0.15, "a blink is quick: %.3f s shut" % (shut_time / blinks))
	var gaps := {}
	for i in range(1, starts.size()):
		gaps[snappedf(starts[i] - starts[i - 1], 0.25)] = true
	check(gaps.size() >= 5, "the gaps vary (%d distinct)" % gaps.size())
	var seeds := {}
	for i in 20:
		seeds[RealBody.blink_seed("look %d" % i)] = true
	check(seeds.size() >= 18, "looks blink out of step with each other")
	for v in seeds:
		check(v >= 0.0 and v < 1.0, "seed in 0..1")
	RealBody.forget()
	var code: String = (RealBody.material().shader as Shader).code
	check(code.contains("UV.y > 0.5 ? 0.0 : blink("), "the dead never blink")
	RealBody.forget()


func test_a_zombai_tear_frays_at_its_edge() -> void:
	# a Zombai's cloth darkens toward a hole's edge; the living's cloth and the cloth far from a
	# hole keep their colour
	var dark := 0
	var n := 0
	for i in 400:
		var p := Vector3(-0.2 + 0.001 * i, 1.0 + 0.0007 * i, 0.15)
		var a := RealBody._paint_cloth(p, true, true)
		var b := RealBody._paint_cloth(p, true, true, Vector2(100.0, 0.3))
		check(b.get_luminance() <= a.get_luminance() + 0.0001, "a tear only darkens")
		n += 1
		if b.get_luminance() < a.get_luminance() - 0.02:
			dark += 1
	check(dark > 0 and dark < n, "some of the shirt frays, not all of it (%d of %d)" % [dark, n])
	check(RealBody._paint_cloth(Vector3(0, 1.1, 0.15), false, true, Vector2(100.0, 0.3)) == RealBody._paint_cloth(Vector3(0, 1.1, 0.15), false, true), "the living's cloth has no tears")
	check(RealBody.ROT_VEIN > 0.0 and RealBody.ROT_VEIN < 1.0, "the veins darken, never blacken")


func test_fingers_are_whole_tubes_with_nails() -> void:
	# owner, 2026-12-18: "our characters still look like shit kind of the fingers and all". A
	# 1.8 cm finger on the 1.2 cm meshing grid broke into stubs and webbing, so the near hands
	# draw their fingers and thumb as smooth tubes.
	var tb := RealSculpt.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, -0.04, 0), Vector3(0, -0.07, 0.01)]),
		PackedFloat32Array([0.01, 0.009, 0.008]), Vector3.RIGHT, 0.85, 10, 2, true)
	var vs: PackedVector3Array = tb.verts
	check_eq(tb.normals.size(), vs.size(), "a normal for every vertex")
	check_eq(tb.nail.size(), vs.size(), "a nail weight for every vertex")
	var out := 0
	var tris: PackedInt32Array = tb.tris
	for i in range(0, tris.size(), 3):
		var f := (vs[tris[i + 1]] - vs[tris[i]]).cross(vs[tris[i + 2]] - vs[tris[i]])
		if f.dot(tb.normals[tris[i]] + tb.normals[tris[i + 1]] + tb.normals[tris[i + 2]]) > 0.0:
			out += 1
	check_eq(out, 0, "every triangle winds like the grid's (clockwise seen from outside)")
	var nailed := 0
	for i in vs.size():
		if tb.nail[i] > 0.5:
			nailed += 1
			check(vs[i].y < -0.05 and vs[i].x > 0.0, "the nail is on the back of the tip (%s)" % vs[i])
	check(nailed > 0, "a fingernail")
	# the near hands: ten digits, and the far body still meshes its hands from the grid
	var near := RealBody.part_arrays("hands:1", 0)
	var far := RealBody.part_arrays("hands:1", 1)
	check((near.tris as PackedInt32Array).size() / 3 > (far.tris as PackedInt32Array).size() / 3, "the near hands carry the fingers")
	check_eq(RealBody._digits(1.0, false).size(), 5, "four fingers and a thumb")
	var lo := INF
	for v in near.verts:
		if (v as Vector3).x > 0.0:
			lo = minf(lo, (v as Vector3).y)
	check(lo < RealBody.WRIST.y - 0.16, "the fingers hang below the palm (lowest %.3f)" % lo)


func test_the_near_head_and_hands_are_the_base_body() -> void:
	# owner, 2026-12-24: "Free human base model, our clothes". The near head, neck and hands
	# come from the CC0 base body, fitted to our skeleton; the far body stays sculpted.
	for k in ["head:0:0:", "head:3:1:", "head:1:0:z", "hands:1", "fists:2"]:
		var g := RealBody._base_part(k)
		check(not g.is_empty(), "%s: the base body has it" % k)
		if g.is_empty():
			continue
		check_eq((g.normals as PackedVector3Array).size(), (g.verts as PackedVector3Array).size(), "%s: a normal per vertex" % k)
		var near := RealBody.part_arrays(k, 0)
		check_eq((near.verts as PackedVector3Array).size(), (g.verts as PackedVector3Array).size(), "%s: the near part is the base body's" % k)
	check(RealBody._base_part("boots").is_empty(), "the clothes stay ours")
	var head := RealBody._base_part("head:0:0:")
	var lo := INF
	var hi := -INF
	var near_eye := 0
	for v in head.verts:
		lo = minf(lo, (v as Vector3).y)
		hi = maxf(hi, (v as Vector3).y)
		if ((v as Vector3) - RealBody.EYE_C).length() < RealBody.EYE_R + 0.012:
			near_eye += 1
	check(lo > 1.4 and lo < 1.45, "the neck goes down into the collar (%.3f)" % lo)
	check(absf(hi - 1.783) < 0.02, "the crown is where the sculpted head's was (%.3f)" % hi)
	check(near_eye > 10, "the eye socket wraps the eyeball (%d)" % near_eye)
	var dead := RealBody._base_part("head:0:0:z")
	check(dead.verts != head.verts, "a Zombai's face is its own (older, the jaw hanging)")


func test_the_hands_close_into_fists() -> void:
	# owner, 2026-12-17: "when we block our hands should be in a fist". A living traveller's
	# near body carries a fist for each hand as well as the open hand; only one pair shows.
	for b in [0, 1, 2, 3]:
		var open: int = (RealBody.part_arrays("hands:%d" % b, 0).tris as PackedInt32Array).size() / 3
		var fist := RealBody.part_arrays("fists:%d" % b, 0)
		var n: int = (fist.tris as PackedInt32Array).size() / 3
		check(n > 300 and n <= open, "build %d: a fist pair (%d) never costs more than the open hands (%d)" % [b, n, open])
		# a fist is compact: nothing hangs far below the wrist, as the open fingers do
		var lo := INF
		for v in fist.verts:
			lo = minf(lo, (v as Vector3).y)
		check(lo > RealBody.WRIST.y - 0.13, "build %d: the fingers are rolled up (lowest %.3f)" % [b, lo])
		var skin := RealBody._weights(Vector3(RealBody.WRIST.x, RealBody.WRIST.y - 0.08, 0.0), "Left")
		check(skin[0][0] == AvatarSkeleton.index_of("LeftHand"), "the fist rides the hand bone")
	var shape := RealBody.shape_of(Carved.style(LOOK, 7))
	check(RealBody.parts_of(shape).any(func(k): return str(k).begins_with("fists")), "a traveller has fists")
	check(not RealBody.parts_of(RealBody.shape_of(Carved.zombai_style(1))).any(func(k): return str(k).begins_with("fists")), "a Zombai's hands only claw")
	var far := RealBody.figure_arrays(shape, 1)
	check_eq(RealBody.shown_tris(far), (far.tris as PackedInt32Array).size() / 3, "the far body has no fists")


func test_set_fist_swaps_the_near_material_only_on_a_change() -> void:
	var sk := Carved.skinned(7, LOOK)
	RealBody.dress(sk, Carved.style(LOOK, 7), true)
	var near := sk.get_node("Real0") as MeshInstance3D
	var open_mat := near.material_override
	check(RealBody.set_fist(sk, true), "closed")
	var fist_mat := near.material_override as ShaderMaterial
	check(fist_mat != open_mat, "the near body changed material")
	check_near(float(fist_mat.get_shader_parameter("fist")), 1.0, 0.001, "its hands closed")
	check((sk.get_node("Real1") as MeshInstance3D).material_override == open_mat, "the far body is left alone")
	RealBody.set_fist(sk, true)
	check(near.material_override == fist_mat, "holding a fist changes nothing")
	RealBody.set_fist(sk, false)
	check(near.material_override == open_mat, "opened again")
	expect_error("Parameter \"m\" is null") # freeing a skinned figure in the headless dummy renderer
	sk.free()
	RealBody.forget()


func test_fists_while_guarding_or_punching() -> void:
	var anim := AvatarAnimator.new()
	check(not anim.fists(""), "at rest the hands hang open")
	anim.block(true)
	check(anim.fists(""), "the guard closes them")
	check(anim.fists("wooden_club"), "with a weapon in hand too")
	anim.block(false)
	anim.swing("swing_light", 0.12, 0.1, 0.22)
	check(anim.fists(""), "a bare-handed swing is a punch")
	check(not anim.fists("wooden_club"), "a swing with a club holds it as before")
