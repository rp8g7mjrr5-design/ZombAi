extends TestCase
## World stream: the sprinter's figure (SprinterBody), for gameplay's Combat 5. A lean,
## longer-limbed, hunched Zombai on the walker's own bodies, inside the walker's budget.


func test_every_variant_is_a_lean_zombai_with_no_new_shapes() -> void:
	for v in SprinterBody.VARIANTS:
		var st := SprinterBody.style(v)
		check(bool(st.zombai), "variant %d is one of the dead" % v)
		var shape := RealBody.shape_of(st)
		check_eq(int(shape.build), 0, "variant %d wears the Lean build" % v)
		check_eq(int(shape.headwear), 0, "no hat")
		check_eq(int(shape.beard), 0, "no beard")
		# Only parts RealBody already builds for the Zombai: the same budget, the same look family.
		for part in RealBody.parts_of(shape):
			check(not str(part).begins_with("jerkin") and not str(part).begins_with("pack"),
				"variant %d carries nothing (%s)" % [v, part])


func test_near_and_far_bodies_stay_in_the_walkers_budget() -> void:
	var near := RealBody.figure_arrays(RealBody.shape_of(SprinterBody.style(0)), 0)
	var tris: int = (near.tris as PackedInt32Array).size() / 3
	check(tris > 10000 and tris <= RealBody.MAX_TRIS, "near body %d triangles" % tris)
	for v in SprinterBody.VARIANTS:
		var far := RealBody.figure_arrays(RealBody.shape_of(SprinterBody.style(v)), 1)
		var ft: int = (far.tris as PackedInt32Array).size() / 3
		check(ft > 1500 and ft <= RealBody.MAX_TRIS_FAR, "variant %d far body %d triangles" % [v, ft])
		var carved := SprinterBody.far_mesh(v)
		var ct := carved.surface_get_array_len(0) / 3
		if carved.surface_get_format(0) & Mesh.ARRAY_FORMAT_INDEX:
			ct = carved.surface_get_array_index_len(0) / 3
		check(ct > 300 and ct <= Carved.MAX_TRIS, "variant %d carved figure %d triangles" % [v, ct])


func test_longer_limbs_still_stand_on_their_soles() -> void:
	var walker := {}
	for b in AvatarSkeleton.bones():
		walker[b.name] = b.world
	var spr := SprinterBody.world_rest()
	for side in ["Left", "Right"]:
		check_near((spr[side + "Foot"] as Vector3).y, (walker[side + "Foot"] as Vector3).y, 0.0005, "%s ankle on the ground" % side)
		var arm := (spr[side + "Hand"] as Vector3).distance_to(spr[side + "UpperArm"])
		var arm0 := (walker[side + "Hand"] as Vector3).distance_to(walker[side + "UpperArm"])
		check_near(arm / arm0, SprinterBody.ARM_STRETCH, 0.001, "%s arm longer" % side)
		var leg := (spr[side + "Foot"] as Vector3).distance_to(spr[side + "UpperLeg"])
		var leg0 := (walker[side + "Foot"] as Vector3).distance_to(walker[side + "UpperLeg"])
		check_near(leg / leg0, SprinterBody.LEG_STRETCH, 0.001, "%s leg longer" % side)
		check((spr[side + "Hand"] as Vector3).y < (walker[side + "Hand"] as Vector3).y, "%s hand hangs lower" % side)
	var tall: float = (spr.Head as Vector3).y - (walker.Head as Vector3).y
	check(tall > 0.05 and tall < 0.12, "a head taller by a few cm, not a giant (%.3f m)" % tall)


func test_the_rig_takes_the_stretch_and_poses_from_it() -> void:
	var sk := SprinterBody.rig(1)
	var spr := SprinterBody.world_rest()
	for bone in ["Hips", "LeftHand", "RightFoot", "Head"]:
		var i := sk.find_bone(bone)
		check(i >= 0, bone)
		check((sk.get_bone_global_rest(i).origin as Vector3).distance_to(spr[bone]) < 0.0005, "%s rests where world_rest says" % bone)
	# AvatarAnimator poses every bone from its rest, so a clip keeps the long limbs
	AvatarAnimator.apply_pose(sk, SprinterBody.stance(1.0))
	var hand := sk.find_bone("LeftHand")
	check_near((sk.get_bone_pose_position(hand) as Vector3).length(), (sk.get_bone_rest(hand).origin as Vector3).length(), 0.0001, "the forearm stays long when posed")
	check(RealBody.wanted() or not RealBody.is_dressed(sk), "headless keeps the carved figure (no thread)")
	expect_error("Parameter \"m\" is null") # freeing a skinned figure in the headless dummy renderer
	sk.free()


func test_hunched_and_ready() -> void:
	for t in [0.0, 1.7, 5.3]:
		var p := SprinterBody.stance(t)
		var bow: float = (p.Spine as Vector3).x + (p.Chest as Vector3).x
		check(bow > ZombaiBody.HUNCH, "bowed further than a walker (%.2f)" % bow)
		check((p.Neck as Vector3).x + (p.Head as Vector3).x < 0.0, "the head comes up to look ahead")
		check((p.LeftLowerLeg as Vector3).x > 0.5 and (p.RightLowerLeg as Vector3).x > 0.5, "knees bent")
		check((p.LeftUpperArm as Vector3).x < -0.3, "the long arms hang ahead of it")


func test_rags_are_muted_and_paler_than_a_walkers_far_clothes() -> void:
	for v in SprinterBody.VARIANTS:
		var st := SprinterBody.style(v)
		for k in ["tunic", "trousers", "skin"]:
			var c: Color = st[k]
			check(c.s < 0.45, "variant %d %s is muted (s %.2f)" % [v, k, c.s])
		var walker := Carved.zombai_style(v)
		check((st.tunic as Color).get_luminance() > (walker.tunic as Color).get_luminance(), "variant %d shirt paler than a walker's" % v)


func test_a_sprinter_keeps_its_body() -> void:
	for id in [0, 1, 7, 42, 1001]:
		var v := SprinterBody.variant_of(id)
		check(v >= 0 and v < SprinterBody.VARIANTS, "id %d picks a body" % id)
		check_eq(SprinterBody.variant_of(id), v, "steady")


func test_near_rags_are_bleached_and_match_the_far_figure() -> void:
	var walker_m := RealBody.look_material(Carved.zombai_style(0))
	check_eq(float(walker_m.get_shader_parameter("rag_bleach")), 0.0, "a walker's rags stay grimed")
	for v in SprinterBody.VARIANTS:
		var st := SprinterBody.style(v)
		var m := RealBody.look_material(st)
		check(m != walker_m, "variant %d has its own material" % v)
		check(absf(float(m.get_shader_parameter("rag_bleach")) - SprinterBody.BLEACH) < 0.001, "variant %d's near rags are bleached" % v)
	var grimed := Palette.WOOL.darkened(0.1).lerp(Palette.GRIME, 0.3)
	check(RealBody.bleach(grimed, 0.0).is_equal_approx(grimed), "no bleach, no change")
	var pale := RealBody.bleach(grimed, 1.0)
	check(pale.get_luminance() > grimed.get_luminance() + 0.1, "bleached reads clearly paler (%.2f vs %.2f)" % [pale.get_luminance(), grimed.get_luminance()])
	check(pale.s < grimed.s, "bleaching greys the wool")
	check(pale.get_luminance() < Palette.BONE.get_luminance(), "pale, never white")
	check(SprinterBody.rag(true).is_equal_approx(pale), "the far figure wears what the near body shows")


func test_travellers_cloth_is_never_bleached() -> void:
	var m := RealBody.look_material(Carved.style({}, 7))
	check_eq(float(m.get_shader_parameter("rag_bleach")), 0.0, "a traveller's hood and wraps keep their wool")
	check(RealBody.material().shader.code.contains("const float RAG_LIFT = 2.3000;"), "the shader bleaches by RealBody.RAG_LIFT")
