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
