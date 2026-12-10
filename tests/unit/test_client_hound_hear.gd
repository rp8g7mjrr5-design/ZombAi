extends TestCase
## Client stream: run near an unaware pack and the hounds' heads come up to the noise (HoundBody.prick).


func _run(state: String, loud_at: Array, seconds: float, quiet_after := 0.0) -> Dictionary:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	view.feed(PackedFloat32Array([21.0, 0.0, 0.0, 0.0, float(Gloam.STATES.find(state)), 0.0, float(Gloam.KIND_ORDER.find("hound"))]), 0.0)
	var now := 0.0
	figs.loud = loud_at
	while now < seconds:
		now += 0.05
		figs.sync(view, now, 0.05)
	figs.loud = []
	var end := now + quiet_after
	while now < end:
		now += 0.05
		figs.sync(view, now, 0.05)
	var p: Dictionary = figs.poses[21]
	figs.clear()
	figs.free()
	return p


func _left_of_facing(dist: float) -> Vector3:
	var view := ZombaiView.new()
	view.feed(PackedFloat32Array([21.0, 0.0, 0.0, 0.0, float(Gloam.STATES.find("wander")), 0.0, float(Gloam.KIND_ORDER.find("hound"))]), 0.0)
	var yaw := view.facing(21, 0.0)
	return Vector3(sin(yaw + 0.7), 0.0, cos(yaw + 0.7)) * dist


func test_a_runner_near_brings_its_head_up_and_round() -> void:
	var p := _run("wander", [_left_of_facing(10.0)], 1.0)
	check(float(p.head_pitch) < 0.0, "head up, listening (%.2f)" % float(p.head_pitch))
	check(float(p.head_yaw) > 0.4, "turned towards the noise (%.2f)" % float(p.head_yaw))


func test_far_off_it_doesnt_hear() -> void:
	var near := _run("wander", [_left_of_facing(10.0)], 1.0)
	var far := _run("wander", [_left_of_facing(HoundBody.PRICK_RANGE + 5.0)], 1.0)
	check(absf(float(far.head_yaw) - float(near.head_yaw)) > 0.2, "out of earshot it goes on with its nose")


func test_it_listens_a_while_then_goes_back_to_the_ground() -> void:
	var held := _run("wander", [_left_of_facing(10.0)], 1.0, HoundBody.PRICK_HOLD * 0.5)
	check(float(held.head_pitch) < 0.2, "still listening a moment after the noise stops")
	# long enough to settle, and landing in its own sniff (it was born at 21 * 1.3 s: 36.3 s is
	# 0.19 through a SNIFF_BOUT, nose down), not in the timed listen it does anyway
	var back := _run("wander", [_left_of_facing(10.0)], 1.0, 36.3 - 21.0 * 1.3 - 1.0)
	check(float(back.head_pitch) > float(held.head_pitch) + 0.2, "then back to work")


func test_a_hunting_hound_is_already_on_you() -> void:
	var a := _run("hunt", [_left_of_facing(10.0)], 1.0)
	var b := _run("hunt", [], 1.0)
	check_near(float(a.head_yaw), float(b.head_yaw), 0.001, "no listening: it has you")
