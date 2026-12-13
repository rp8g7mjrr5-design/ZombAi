extends TestCase
## The crouch on the client (Crouch, protocol v28): C is bound and listed, the body sinks low
## with the feet on the ground at a shorter stride (stepped quicker, so they never slide), it eases in and out, the
## steps go soft, and your predicted move creeps like the server's.

const DT := 1.0 / 60.0


func _ankles(pose: Dictionary) -> Dictionary:
	var sk := AvatarSkeleton.build()
	AvatarAnimator.apply_pose(sk, pose)
	var out := {}
	for s in ["Left", "Right"]:
		out[s] = sk.get_bone_global_pose(sk.find_bone(s + "Foot")).origin
	out["hips"] = sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	sk.free()
	return out


func test_c_is_bound_and_listed() -> void:
	ControlsOverlay.install_input()
	check(InputMap.has_action("crouch"), "crouch is in the InputMap")
	check_eq(ControlsOverlay.key_text("crouch"), "C")
	check(ControlsOverlay.listed_actions().has("crouch"), "the controls list shows it")


func test_the_body_sinks_and_the_feet_stay_put() -> void:
	for p in [AvatarClips.gait(0.0, 0.0), AvatarClips.gait(0.15, 1.8), AvatarClips.gait(0.6, 1.8)]:
		var low: Dictionary = (p as Dictionary).duplicate()
		AvatarClips.crouch(low, 1.0)
		var a := _ankles(p)
		var b := _ankles(low)
		check(b.hips.y < a.hips.y - AvatarClips.CROUCH_DROP * 0.8, "hips sink (%.2f to %.2f)" % [a.hips.y, b.hips.y])
		for s in ["Left", "Right"]:
			var fa: Vector3 = a[s]
			var fb: Vector3 = b[s]
			check(fb.y > fa.y - 0.03, "%s foot never sinks into the turf (%s vs %s)" % [s, fa, fb])
			if fa.z >= 0.0: # a foot behind the hips goes up on its toes (CROUCH_HEEL); ahead, it stays down
				check(absf(fb.y - fa.y) < 0.03, "%s foot ahead as high as it was (%s vs %s)" % [s, fa, fb])
			var want := fa.z / AvatarClips.CROUCH_CADENCE # the creep's short stride
			check(absf(fb.z - want) < 0.05, "%s foot at the short stride (%.2f, want %.2f)" % [s, fb.z, want])
		for k in low:
			if low[k] is Vector3:
				check((low[k] as Vector3).is_finite(), "%s finite" % k)
	var none := AvatarClips.gait(0.3, 0.0)
	var same: Dictionary = none.duplicate()
	AvatarClips.crouch(same, 0.0)
	check_eq(same, none, "no crouch changes nothing")


func test_it_eases_in_and_out() -> void:
	var anim := AvatarAnimator.new()
	var ctx := {"pos": Vector3.ZERO, "yaw": 0.0}
	for i in 30:
		anim.step(DT, ctx)
	check_eq(anim.crouch, 0.0, "standing")
	anim.crouched = true
	anim.step(DT, ctx)
	check(anim.crouch > 0.0 and anim.crouch < 0.5, "starts down, not snapped (%.2f)" % anim.crouch)
	for i in 40:
		anim.step(DT, ctx)
	check_eq(anim.crouch, 1.0, "all the way down")
	check(float((anim.pose().root_pos as Vector3).y) < -AvatarClips.CROUCH_DROP * 0.8, "the pose is low")
	anim.crouched = false
	for i in 40:
		anim.step(DT, ctx)
	check_eq(anim.crouch, 0.0, "back up")


func test_soft_steps() -> void:
	var anim := AvatarAnimator.new()
	check_eq(Footsteps.crouch_db(anim), 0.0, "standing: as ever")
	anim.crouch = 1.0
	check_near(Footsteps.crouch_db(anim), Footsteps.CROUCH_DB, 0.001, "crouched: a soft pad")
	check(Footsteps.CROUCH_DB <= -6.0, "clearly quieter")
	check_eq(Footsteps.crouch_db(RefCounted.new()), 0.0, "an animator with no crouch")


func test_the_crouch_input_presses_and_retries() -> void:
	var c := GuardInput.new()
	check_eq(c.update(true, true, 0.0), "raise", "down on the press")
	check(c.up, "low at once")
	check_eq(c.update(true, true, 0.05), "", "held: nothing more")
	c.on_server(false, 0.1) # a knock-down stood you up while C is held
	check(not c.up, "the server's word")
	check_eq(c.update(true, true, 0.1 + GuardInput.RETRY), "raise", "held: down again")
	check_eq(c.update(false, true, 1.0), "lower", "let go: up")
