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


## Dropping and taking in sound and motion: a bundle that appears while you are in the world
## lands (falls, squashes, flumps); what a login finds is already lying there.
func test_a_new_bundle_lands_but_a_login_finds_them_lying() -> void:
	var st := GroundDrops.new_state()
	GroundDrops.add(st, "ash_wood", 12, Vector3(3, 1, 4), 0.0)
	var v := GroundDropsView.new()
	v.reset()
	check_eq(v.sync(GroundDrops.to_wire(st)).size(), 0, "a login's list lands silently")
	check(not v.is_processing(), "and nothing settles")
	var id := GroundDrops.add(st, "stone", 2, Vector3(-6, 0.5, 2), 1.0)
	var landed := v.sync(GroundDrops.to_wire(st))
	check_eq(landed.size(), 1, "one new bundle lands")
	check_eq(int(landed[0].id), id, "the new one")
	check(v.is_processing(), "and settles")
	check_eq(v.sync(GroundDrops.to_wire(st)).size(), 0, "the same list again lands nothing")
	var k := 0 if int(v.drops[0].id) == id else 1
	var high: float = (GroundDropsView.parts_for(v.drops[k], v.age_of(id))[0][0] as Transform3D).origin.y
	v._process(GroundDropsView.SETTLE_SECONDS + GroundDropsView.SQUASH_SECONDS + 0.01)
	check_eq(v.age_of(id), INF, "and is at rest")
	check(not v.is_processing(), "nothing left settling")
	var rest: float = (GroundDropsView.parts_for(v.drops[k], v.age_of(id))[0][0] as Transform3D).origin.y
	check(high > rest + 0.2, "it fell onto its spot (%.2f -> %.2f)" % [high, rest])
	st.drops.erase(id)
	check_eq(v.sync(GroundDrops.to_wire(st)).size(), 0, "a bundle taken up lands nothing")
	v.reset()
	check_eq(v.sync(GroundDrops.to_wire(st)).size(), 0, "a reconnect lands nothing")
	v.free()


func test_the_settle_falls_squashes_and_rests() -> void:
	check_near(GroundDropsView.settle(0.0).x, GroundDropsView.SETTLE_DROP, 0.001, "starts a little above")
	check(GroundDropsView.settle(GroundDropsView.SETTLE_SECONDS * 0.5).x > GroundDropsView.settle(GroundDropsView.SETTLE_SECONDS * 0.9).x, "falls")
	var mid := GroundDropsView.settle(GroundDropsView.SETTLE_SECONDS + GroundDropsView.SQUASH_SECONDS * 0.5)
	check(mid.x == 0.0 and mid.y < 0.9, "squashes on the ground (%.2f)" % mid.y)
	check_eq(GroundDropsView.settle(INF), Vector2(0.0, 1.0), "at rest")
	check_eq(GroundDropsView.settle(GroundDropsView.SETTLE_SECONDS + GroundDropsView.SQUASH_SECONDS), Vector2(0.0, 1.0), "and rests when done")


func test_the_flump_and_the_lift_are_short_and_quiet() -> void:
	for lift in [false, true]:
		var w := Sfx.bundle(lift)
		var n := w.data.size() / 2
		check_near(float(n) / Sfx.RATE, Sfx.BUNDLE_LIFT_LENGTH if lift else Sfx.BUNDLE_LENGTH, 0.01, "short")
		var peak := 0
		for i in n:
			peak = maxi(peak, absi(w.data.decode_s16(i * 2)))
		check(peak > 1500 and peak <= int(0.36 * 32767.0), "heard, but soft (lift %s, peak %d)" % [lift, peak])
		check(absi(w.data.decode_s16((n - 1) * 2)) < 200, "faded at the end")
