extends TestCase
## World stream: a windmill's sails still creak round (MillSails, RuinKit.spin_layout): they hang
## on their own node about the windshaft, turn slowly and unevenly but never stop, keep the
## same parts, and are left out of the camera's solids. Puts the world back to Ashgrove.


func _mill() -> Dictionary:
	return Ruins.all().filter(func(r): return r.kind == "windmill")[0]


func test_the_sails_hang_on_their_own_turning_node() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var m := _mill()
	var sails := RuinKit.parts(m).filter(func(p): return p.has("spin"))
	check(sails.size() >= 20, "the three sails' stocks, rails and bars turn (%d parts)" % sails.size())
	for p in sails:
		check(str(p.name) in ["mill_stock", "mill_rail", "mill_bar"], "only sail parts turn, not %s" % p.name)
	var node := RuinKit.build_ruin(m)
	var turning := node.get_children().filter(func(c): return c is MillSails)
	check_eq(turning.size(), 1, "one turning node per mill")
	var ms: MillSails = turning[0]
	var drawn := 0
	for c in ms.get_children():
		drawn += (c as MultiMeshInstance3D).multimesh.instance_count
	check_eq(drawn, sails.size(), "every sail part is drawn on it")
	var still := 0
	for c in node.get_children():
		if c is MultiMeshInstance3D:
			still += (c as MultiMeshInstance3D).multimesh.instance_count
	check_eq(still + drawn, RuinKit.parts(m).size(), "and nothing is drawn twice or lost")
	# The pivot is the windshaft: up high, off the mill's breast, the axis level.
	check(ms.position.y - m.pos.y > 7.0, "the hub is up on the body (%.1f m)" % (ms.position.y - m.pos.y))
	check(absf(ms.axis.y) < 0.01, "the shaft is level")
	node.free()
	WorldGen.reset()


func test_they_turn_slowly_unevenly_and_never_stop() -> void:
	var lo := INF
	var hi := -INF
	var t := 0.0
	while t < 600.0:
		var v := MillSails.speed_at(t)
		lo = minf(lo, v)
		hi = maxf(hi, v)
		t += 0.5
	check(lo > 0.0, "never quite stops (%.3f rad/s)" % lo)
	check(lo < MillSails.DRIFT * 0.5, "but the lulls nearly stop it")
	check(hi > MillSails.DRIFT * 1.3, "and the gusts push it on")
	check(hi < 0.5, "never spins like a motor (%.2f rad/s)" % hi)
	var ms := MillSails.new()
	ms.axis = Vector3.BACK
	ms.advance(1.0)
	check(ms.turned > 0.0, "it turns")
	check(ms.basis.x.is_equal_approx(Basis(Vector3.BACK, -ms.turned).x), "about its shaft")
	ms.free()


func test_the_sails_are_not_camera_solids() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var m := _mill()
	var meshes := RuinKit._meshes()
	var bases := {}
	for s in WorldSolids.landmark_solids():
		bases[str(s.pos)] = true
	var checked := 0
	for p in RuinKit.parts(m):
		var s := WorldSolids.part_solid("ruin", p.xform, meshes[p.layer])
		if s.is_empty():
			continue
		check_eq(bases.has(str(s.pos)), not p.has("spin"), "%s: a solid only if it stands still" % p.name)
		checked += 1
	check(checked > 20, "the mill's parts were checked (%d)" % checked)
	WorldGen.reset()
