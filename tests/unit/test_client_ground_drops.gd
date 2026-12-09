extends TestCase
## The bundles drawn for stacks lying on the ground (GroundDropsView, s2c_drops from protocol v22).


func test_sync_draws_one_bundle_a_drop_and_clears() -> void:
	var st := GroundDrops.new_state()
	GroundDrops.add(st, "ash_wood", 12, Vector3(3, 1, 4), 0.0)
	GroundDrops.add(st, "stone", 2, Vector3(-6, 0.5, 2), 0.0)
	var v := GroundDropsView.new()
	v.sync(GroundDrops.to_wire(st))
	check_eq(v.drops.size(), 2)
	var mmi := v.get_node("Bundles") as MultiMeshInstance3D
	check(mmi != null and mmi.visible, "drawn")
	check_eq(mmi.multimesh.instance_count, 2 * GroundDropsView.parts_for(v.drops[0]).size(), "one bundle each")
	check_eq(str(v.nearest(Vector3(3.5, 1, 4)).item), "ash_wood", "standing at it finds it")
	check(v.nearest(Vector3(20, 0, 20)).is_empty(), "nothing out of reach")
	v.sync(PackedFloat32Array())
	check(not mmi.visible, "an empty list clears them")
	check(v.nearest(Vector3(3.5, 1, 4)).is_empty(), "and nothing is left to pick up")
	v.free()


func test_a_bundle_sits_on_the_ground_where_it_lies() -> void:
	var d := {"id": 5, "item": "stone", "n": 3, "pos": Vector3(10, 2, -4)}
	for p in GroundDropsView.parts_for(d):
		var t: Transform3D = p[0]
		check(t.origin.distance_to(d.pos) < 0.5, "every part at the drop: %s" % t.origin)
		check(t.origin.y >= d.pos.y and t.origin.y < d.pos.y + 0.3, "low on the ground: %s" % t.origin)
		var c: Color = p[1]
		check(c.s <= 0.45, "a muted natural (art bible): saturation %.2f" % c.s)
