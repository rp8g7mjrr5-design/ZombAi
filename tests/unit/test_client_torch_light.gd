extends TestCase
## Client stream: your own torch lights the ground round you (HeldItems.light_torch).


func test_energy_faint_by_day_full_at_night_and_flickering() -> void:
	var day := 0.0
	var night := 0.0
	var lo := INF
	var hi := 0.0
	for i in 600:
		var t := float(i) * 0.05
		day += HeldItems.torch_energy(t, 0.0)
		var e := HeldItems.torch_energy(t, 1.0)
		night += e
		lo = minf(lo, e)
		hi = maxf(hi, e)
	check(night > day * 4.0, "the night is when a torch matters (%.1f vs %.1f)" % [night / 600.0, day / 600.0])
	check(hi - lo > 0.3, "it gutters (%.2f to %.2f)" % [lo, hi])
	check(lo > 0.0, "and never goes out")


func test_only_your_own_torch_carries_a_light() -> void:
	expect_error("Parameter \"m\" is null")
	var sk := Carved.skinned(31)
	HeldItems.attach(sk, "torch")
	check(HeldItems.light_torch(sk, false, 1.0, 1.0) == null, "someone else's torch only glows")
	var omni := HeldItems.light_torch(sk, true, 1.0, 1.0)
	check(omni != null and not omni.shadow_enabled, "yours lights the ground, unshadowed")
	check(HeldItems.light_torch(sk, true, 1.2, 1.0) == omni, "the same light, frame after frame")
	check(omni.get_parent().get_parent().name == HeldItems.NODE_NAME and omni.position == HeldItems.TORCH_FLAME_AT, "at the flame, in your hand")
	HeldItems.attach(sk, "stone_axe")
	check(HeldItems.light_torch(sk, true, 1.3, 1.0) == null, "put the torch away and it's dark")
	var lights := sk.find_children("*", "OmniLight3D", true, false).filter(func(n): return not n.is_queued_for_deletion())
	check_eq(lights.size(), 0, "no light left behind")
	sk.free()


func test_the_flame_in_a_hand_gutters() -> void:
	expect_error("Parameter \"m\" is null")
	check_eq(HeldItems.mesh("torch").get_surface_count(), 2, "the whole torch keeps its flame (pack preview, icons)")
	check_eq(HeldItems.mesh("torch", false).get_surface_count(), 1, "in a hand the flame is its own node")
	var lo := INF
	var hi := -INF
	for i in 300:
		var u := HeldItems.flame_leap(float(i) * 0.02)
		lo = minf(lo, u)
		hi = maxf(hi, u)
	check(hi > 0.1 and lo < -0.1 and hi <= HeldItems.FLAME_LEAP + 0.001, "it leaps and sinks (%.2f..%.2f)" % [lo, hi])
	var sk := Carved.skinned(41)
	HeldItems.attach(sk, "torch")
	var fl := HeldItems.animate_flame(sk, 1.0)
	check(fl != null and fl.position == HeldItems.FLAME_BASE, "the flame sits on the wrap")
	var a := fl.scale
	HeldItems.animate_flame(sk, 1.07)
	check(fl.scale != a, "and moves frame to frame")
	HeldItems.attach(sk, "stone_axe")
	check(HeldItems.animate_flame(sk, 1.1) == null, "nothing to gutter on an axe")
	sk.free()
