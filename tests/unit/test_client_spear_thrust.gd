extends TestCase
## The spear in use (owner playtest, 2026-12-17: "I crafted a spear and it's in my hand but I
## don't use it"): every weapon used to play the bare-hand clips, so a tap jabbed with the empty
## left fist and a hold swung the spear round like a club. Now a spear thrusts on a tap and lunges
## on a hold (AvatarClips.clip_for, AvatarClips.spear): the right hand draws back to the hip and
## drives the shaft straight out, the point level.


func test_a_spear_thrusts_and_lunges() -> void:
	for spear in ["wooden_spear", "stone_spear"]:
		check_eq(AvatarClips.clip_for("light", spear), "thrust", "%s: a tap is a thrust" % spear)
		check_eq(AvatarClips.clip_for("heavy", spear), "lunge", "%s: a hold is a lunge" % spear)
	check_eq(AvatarClips.clip_for("light", Weapons.FISTS), "light", "bare hands still jab")
	check_eq(AvatarClips.clip_for("heavy", "wooden_club"), "heavy", "a club still swings")
	check_eq(AvatarClips.clip_for("light", "short_bow"), "shoot", "a bow still shoots")


func test_the_right_hand_drives_the_shaft_out() -> void:
	var a := Weapons.attack("wooden_spear", "light")
	var w := float(a.windup)
	var act := float(a.active)
	var r := float(a.recovery)
	var drawn := AvatarClips.swing("thrust", w, w, act, r)
	var out := AvatarClips.swing("thrust", w + act, w, act, r)
	# The right arm (the hand holding the spear) does the work, not the empty left one.
	check(float(drawn["RightUpperArm"].x) > 0.3, "drawn back past the hip")
	check(float(out["RightUpperArm"].x) < -0.8, "driven out in front")
	check(float(out["RightLowerArm"].x) > -0.5, "the elbow opens straight")
	# The shaft runs at right angles to the fist (HeldItems.GRIP): shoulder, elbow and wrist
	# together keep the point level through the thrust, never stabbing the sky or the ground.
	for pose in [AvatarClips.spear_ready(), drawn, out]:
		var pitch := float(pose["RightUpperArm"].x) + float(pose["RightLowerArm"].x) + float(pose["RightHand"].x) \
			+ float(pose["Spine"].x) + float(pose["Chest"].x)
		check(absf(pitch) < 0.35, "the point stays level (%.2f)" % pitch)
	var done := AvatarClips.swing("thrust", w + act + r, w, act, r)
	check_near(float(done["RightUpperArm"].x), float(AvatarClips.spear_ready()["RightUpperArm"].x), 0.001, "back to the ready stance")


func test_the_lunge_goes_further_and_lower() -> void:
	var a := Weapons.attack("stone_spear", "heavy")
	var t := float(a.windup) + float(a.active)
	var lunge := AvatarClips.swing("lunge", t, float(a.windup), float(a.active), float(a.recovery))
	var thrust := AvatarClips.swing("thrust", t, float(a.windup), float(a.active), float(a.recovery))
	check(float(lunge["RightUpperArm"].x) < float(thrust["RightUpperArm"].x), "the arm reaches further")
	check(float(lunge.crouch) > float(thrust.crouch), "the hips sink lower")
	check(float((lunge.feet as Vector2).x) > float((thrust.feet as Vector2).x), "the lead foot steps longer")


func test_the_client_plays_it_for_anyone_with_a_spear() -> void:
	var Client := load("res://client/client.gd")
	var cl: Node = Client.new()
	var body := Node3D.new()
	cl.add_child(body)
	body.position = Vector3(80, Terrain.height(80, 0), 0)
	cl.avatars[7] = {"node": body, "yaw": 0.0}
	check_eq(cl.swing_clip("light", 7, "stone_spear"), "thrust")
	check_eq(cl.swing_clip("heavy", 7, "stone_spear"), "lunge")
	check_eq(cl.swing_clip("heavy", 99, "wooden_spear"), "lunge", "someone not in view yet: still a lunge")
	cl.free()


func test_a_lunge_strains_the_face() -> void:
	var anim := AvatarAnimator.new()
	anim.swing("lunge", 0.5, 0.14, 0.5)
	anim.step(0.55, {"pos": Vector3.ZERO})
	check(anim.wince() > 0.9, "a lunge is a heavy blow")
