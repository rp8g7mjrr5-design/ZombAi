extends TestCase
## Client stream: a Zombai after someone turns its head to them and holds it there (ZombaiFigures.stare_at).


func test_it_picks_the_nearest_it_can_turn_to() -> void:
	var here := Vector3.ZERO
	# facing +z (yaw 0): a traveller ahead and to its left (+x), another further off
	var s := ZombaiFigures.stare_at(here, 0.0, [Vector3(8, 0, 8), Vector3(2, 0, 3)])
	check(not s.is_empty(), "someone to stare at")
	check_near(float(s.yaw), atan2(2.0, 3.0), 0.001, "the nearer one")
	check(ZombaiFigures.stare_at(here, 0.0, [Vector3(0, 0, -4)]).is_empty(), "never round to straight behind it")
	check(ZombaiFigures.stare_at(here, 0.0, [Vector3(0, 0, 30)]).is_empty(), "nobody close: nothing to stare at")
	var up := ZombaiFigures.stare_at(here, 0.0, [Vector3(0, 2, 3)])
	check(float(up.pitch) < 0.0, "someone up on a wall: it looks up")


func _neck_yaw(eyes: Array, state: String) -> float:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	view.feed(PackedFloat32Array([11.0, 0.0, 0.0, 0.0, float(Gloam.STATES.find(state)), 0.0, 0.0]), 0.0)
	figs.eyes = eyes
	for i in 60:
		figs.sync(view, 0.0, 0.016)
	var sk: Skeleton3D = figs.get_node("Walker11/Skeleton")
	var y := sk.get_bone_pose_rotation(sk.find_bone("Neck")).get_euler().y
	figs.clear()
	figs.free()
	return y


func test_a_hunting_walker_turns_its_head_to_you() -> void:
	var view := ZombaiView.new()
	view.feed(PackedFloat32Array([11.0, 0.0, 0.0, 0.0, float(Gloam.STATES.find("hunt")), 0.0, 0.0]), 0.0)
	var yaw := view.facing(11, 0.0)
	var side := Vector3(sin(yaw + 0.8), 0.0, cos(yaw + 0.8)) * 5.0 # 0.8 rad to its left
	var none := _neck_yaw([], "hunt")
	var looking := _neck_yaw([side], "hunt")
	check(looking > none + 0.2, "the neck turns towards you (%.2f vs %.2f)" % [looking, none])
	var wandering := _neck_yaw([side], "wander")
	check_near(wandering, none, 0.02, "a wanderer that hasn't noticed you doesn't stare")
