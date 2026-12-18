extends TestCase
## Client, Basics 3: a landing rolls no sparks. `Motes.build()` makes an empty node and the pool
## (about 11,000 sparks over 1,200 ember ashes on a 3 km island, some 12 ms of GDScript) is
## rolled the first time the motes show, at dusk or on a night landing. Plumes put out before
## then (a login's empty nodes) still come up dark.


func _world() -> Node3D:
	var world := Node3D.new()
	world.add_child(Motes.build())
	return world


func _first(kind: String) -> Dictionary:
	for n in ResourceNodes.all():
		if n.kind == kind:
			return n
	return {}


func test_a_landing_rolls_no_sparks() -> void:
	var world := _world()
	var mmi := world.get_node(Motes.NODE_NAME) as MultiMeshInstance3D
	check(not Motes.is_filled(mmi), "built empty")
	check_eq(mmi.multimesh.instance_count, 0, "no instances until dusk")
	check(not mmi.visible, "hidden by day")
	check(mmi.material_override == Motes.material(), "the one shared material, ready")
	Motes.apply(world, 0.0)
	check(not Motes.is_filled(mmi), "a day repaint rolls nothing")
	world.free()


func test_dusk_rolls_the_whole_pool_once() -> void:
	var world := _world()
	var mmi := world.get_node(Motes.NODE_NAME) as MultiMeshInstance3D
	var anchors := Motes.anchors()
	var was := Quality.level
	Quality.level = Quality.MEDIUM
	Motes.apply(world, 0.4)
	check(Motes.is_filled(mmi), "dusk fills it")
	check(mmi.visible, "and shows it")
	check_eq(mmi.multimesh.instance_count, anchors.size() * Motes.per_anchor(Motes.MAX_SCALE), "the whole High pool")
	check_eq(mmi.multimesh.visible_instance_count, anchors.size() * Motes.PER_ANCHOR, "Medium's share drawn")
	check_eq(int(mmi.get_meta("anchors")), anchors.size(), "every anchor counted")
	var customs: PackedColorArray = mmi.get_meta("customs")
	check_eq(customs, Motes.pool(anchors)[1], "the same sparks the old build rolled")
	Motes.apply(world, 1.0)
	check(mmi.get_meta("customs") == customs, "rolled once, not again at full night")
	Quality.level = was
	world.free()


func test_plumes_put_out_by_day_come_up_dark() -> void:
	var world := _world()
	var mmi := world.get_node(Motes.NODE_NAME) as MultiMeshInstance3D
	var ash := _first("ash")
	var pine := _first("pine")
	check(not ash.is_empty() and not pine.is_empty(), "the island has ashes and pines")
	check(Motes.set_dark(world, int(ash.id), true), "an ash's plume can go out before the roll")
	check(not Motes.set_dark(world, int(pine.id), true), "a pine has none")
	check(not Motes.set_dark(world, -5, true), "nor an unknown id")
	check(Motes.is_dark(world, int(ash.id)), "remembered")
	check(not Motes.is_filled(mmi), "and nothing rolled for it")
	Motes.apply(world, 1.0)
	check(Motes.is_dark(world, int(ash.id)), "still out after the roll")
	# The live look keeps its sparks, so a regrown ash gets them back.
	var ids: Dictionary = mmi.get_meta("ids")
	var count: int = mmi.get_meta("anchors")
	var customs: PackedColorArray = mmi.get_meta("customs")
	for i in Motes.slots(int(ids[int(ash.id)]), count):
		check(customs[i].a > 0.0, "slot %d keeps its live size" % i)
	check(Motes.set_dark(world, int(ash.id), false), "regrows after the roll")
	check(not Motes.is_dark(world, int(ash.id)), "lit again")
	world.free()


func test_the_drawn_look_puts_out_only_those_plumes() -> void:
	var anchors := [
		{"pos": Vector3.ZERO, "kind": "ash", "scale": 1.0, "weight": 1.0, "id": 7},
		{"pos": Vector3(5, 0, 5), "kind": "ash", "scale": 1.0, "weight": 1.0, "id": 8},
	]
	var customs: PackedColorArray = Motes.pool(anchors)[1]
	var ids := {7: 0, 8: 1}
	check(Motes.drawn(customs, ids, {}, 2) == customs, "nothing out: the live look as it is")
	var out := Motes.drawn(customs, ids, {8: true, 99: true}, 2)
	var dark := {}
	for i in Motes.slots(1, 2):
		dark[i] = true
	for i in customs.size():
		if dark.has(i):
			check_eq(out[i].a, 0.0, "slot %d of the felled ash is out" % i)
		else:
			check_eq(out[i], customs[i], "slot %d untouched" % i)
	check(customs[Motes.slots(1, 2)[0]].a > 0.0, "the live look itself is left lit")


func test_own_anchors_still_work_before_the_roll() -> void:
	var world := Node3D.new()
	var mmi := Motes.build([{"pos": Vector3.ZERO, "kind": "ash", "scale": 1.0, "weight": 1.0, "id": 9001}])
	world.add_child(mmi)
	check(Motes.set_dark(world, 9001, true), "a test's own anchor is known before the roll")
	Motes.fill(mmi)
	check_eq(mmi.multimesh.instance_count, Motes.per_anchor(Motes.MAX_SCALE), "one anchor's pool")
	check(Motes.is_dark(world, 9001), "and stays out")
	world.free()
