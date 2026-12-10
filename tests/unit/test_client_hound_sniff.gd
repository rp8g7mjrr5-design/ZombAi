extends TestCase
## Client stream: a standing, unaware hound works the ground with its nose and stops to listen (HoundBody.sniff).


func test_standing_unaware_it_sniffs_then_listens() -> void:
	var low := 0
	var high := 0
	var yaws := []
	for i in 280:
		var t := i * 0.05 # two bouts
		var p := HoundBody.pose("wander", 0.0, 0.0, t)
		if float(p.head_pitch) > 0.9:
			low += 1
		if float(p.head_pitch) < 0.0:
			high += 1
		yaws.append(float(p.head_yaw))
	check(low > 140, "mostly nose down (%d of 280)" % low)
	check(high > 30, "and now and then the head comes up to listen (%d)" % high)
	check(yaws.max() > 0.3 and yaws.min() < -0.3, "the nose casts both ways")


func test_its_legs_stand_still() -> void:
	for t in [0.3, 1.7, 4.4]:
		var p := HoundBody.pose("wander", 0.0, 0.0, t)
		for a in p.legs:
			check_near(float(a), 0.0, 0.001, "no pacing in place at %.1f s" % t)


func test_hunting_or_running_it_does_not_sniff() -> void:
	var hunt := HoundBody.pose("hunt", 0.0, 0.0, 1.0)
	check(float(hunt.head_pitch) < 0.5, "a hunting hound stood still keeps its head up on you")
	check_eq(float(hunt.head_yaw), 0.0, "and looks straight at you")
	var run := HoundBody.pose("wander", 0.3, 5.0, 1.0)
	check_eq(float(run.head_yaw), 0.0, "running: head straight")


func test_the_head_turns_on_the_built_hound() -> void:
	var h := HoundBody.build()
	HoundBody.apply(h, HoundBody.pose("wander", 0.0, 0.0, 1.5))
	var head := h.get_node("Body/Head") as Node3D
	check(absf(head.rotation.y) > 0.05, "the head node yaws")
	h.free()
