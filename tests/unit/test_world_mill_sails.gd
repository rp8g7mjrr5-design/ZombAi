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


func test_the_shaft_creaks_now_and_then_but_not_in_a_lull() -> void:
	var ms := MillSails.new()
	ms.axis = Vector3.BACK
	var t := 0.0
	while t < 600.0:
		ms.advance(0.1)
		t += 0.1
	var per_min := float(ms.creaks) / 10.0
	check(per_min >= 4.0 and per_min <= 14.0, "a creak every few seconds, not a constant grind (%.1f a minute)" % per_min)
	var lull := -1.0
	t = 0.0
	while t < 600.0 and lull < 0.0:
		if MillSails.speed_at(t) / MillSails.DRIFT < MillSails.CREAK_QUIET:
			lull = t
		t += 0.5
	check(lull >= 0.0, "the wind has lulls")
	check_eq(MillSails.creak_due(lull, 0.0), -1.0, "and in a lull the sails are too slow to creak")
	ms.free()


func test_the_creak_is_generated_quiet_and_short() -> void:
	for v in Sfx.CREAK_VARIANTS:
		var w := Sfx.mill_creak(v)
		var peak := 0
		for i in range(0, w.data.size(), 2):
			peak = maxi(peak, absi(w.data.decode_s16(i)))
		var secs := float(w.data.size()) / 2.0 / float(Sfx.RATE)
		check(secs > 0.8 and secs <= Sfx.CREAK_LENGTH + 0.01, "about a second (%.2f s)" % secs)
		check(float(peak) / 32767.0 < 0.5, "quiet: peak under half scale")
		check(float(peak) / 32767.0 > 0.1, "but there")
	check(Sfx.mill_creak(0).data != Sfx.mill_creak(1).data, "two variants, not one copied")
