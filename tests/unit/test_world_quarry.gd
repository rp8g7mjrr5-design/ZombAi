extends TestCase
## World stream: generator v4's old quarry (IslandGen.QUARRY, RuinLayout.quarry, RuinKit's
## quarry pieces): a stepped face of pale worked stone cut into a hillside with the masons'
## treadwheel crane over its floor, on the map, with its loot; version 3 has none. Puts the
## world back to Ashgrove.


func _quarries() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "quarry")


func test_version_three_has_no_quarry() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_quarries().is_empty(), "the live island has no quarry")
	WorldGen.reset()


func test_version_four_cuts_a_quarry_into_a_hill() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var qs := _quarries()
		check_eq(qs.size(), 1, "seed %d has one quarry" % s)
		for q in qs:
			check_eq(int(q.grade), 2, "a quarry is grade 2")
			check(not Ruins.is_find(q.kind), "a quarry is on the map")
			check_eq(Ruins.label(q.kind), "Old Quarry", "it has a name on the map")
			# The face (local +z) looks into ground that rises behind it.
			var back := RuinLayout.to_world(q, Vector2(0.0, IslandGen.QUARRY_BACK))
			var front := RuinLayout.to_world(q, Vector2(0.0, -IslandGen.QUARRY_BACK))
			check(back.y > front.y, "seed %d: the face is cut into the uphill side (%.1f behind, %.1f in front)" % [s, back.y, front.y])
	WorldGen.reset()


func test_a_quarry_is_pale_tall_muted_and_looted() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var q: Dictionary = _quarries()[0]
	var ps := RuinKit.parts(q)
	var top := -INF
	var far := 0
	var names := {}
	for p in ps:
		var o: Vector3 = p.xform.origin
		names[p.name] = true
		top = maxf(top, o.y - q.pos.y)
		check(p.color.s < 0.45 and p.color.v > 0.12, "the quarry's %s is a muted natural" % p.name)
		check(Vector2(o.x - q.pos.x, o.z - q.pos.z).length() < float(q.radius), "the quarry's %s stays on its pad" % p.name)
		if p.far:
			far += 1
	for n in ["quarry_tier", "wheel_tread", "crane_jib", "crane_block", "stack_block", "sledge_block", "fallen_block"]:
		check(names.has(n), "it has its %s" % n)
	check(top > 6.5, "the face and crane stand tall (%.1f m)" % top)
	check(far >= 30, "the face, wheel and jib are drawn far off (%d parts)" % far)
	check(ps.size() < 260, "and it is not too many parts (%d)" % ps.size())
	check(RuinKit.QUARRY_STONE.v > RuinKit.STONE.v, "the worked face is paler than field stone")
	var loot := RuinLayout.loot_spots(q).map(func(l): return l.kind)
	loot.sort()
	check_eq(loot, ["body", "crate", "sack"], "a quarry's loot")
	WorldGen.reset()


func test_same_seed_same_quarry() -> void:
	var a := RuinLayout.quarry(42, Vector3(10.0, 0.0, 20.0))
	var b := RuinLayout.quarry(42, Vector3(10.0, 0.0, 20.0))
	check_eq(str(a), str(b), "the same seed builds the same quarry")



func test_the_quarry_has_rich_seams_at_the_foot_of_its_face() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	ResourceNodes.reset()
	var q: Dictionary = _quarries()[0]
	var seams := ResourceNodes.all().filter(func(n): return Vector2(n.pos.x - q.pos.x, n.pos.z - q.pos.z).length() < float(q.radius))
	check_eq(seams.size(), ResourceNodes.QUARRY_SEAMS.size(), "three seams in the quarry")
	var older := ResourceNodes.all().size() - seams.size() - ResourceNodes.windfall_spots().size() # the windfalls come after
	for n in seams:
		check_eq(str(n.kind), "stone", "a seam is stone")
		check(Gathering.needs_tool(n), "it needs a stone pickaxe, like the ring's rich seams")
		check_eq(int(n.tier), 2, "tier 2")
		check(int(n.id) >= older, "appended after every older node, so no id moves")
		var local := Vector2(n.pos.x - q.pos.x, n.pos.z - q.pos.z).rotated(float(q.rot))
		check(local.y > 5.0, "at the face end of the floor (%.1f)" % local.y)
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	ResourceNodes.reset()
	check(ResourceNodes.quarry_seam_spots().is_empty(), "the live island has none")
	WorldGen.reset()
	ResourceNodes.reset()


func test_the_beach_pickings_are_still_found_after_the_seams() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	ResourceNodes.reset()
	BeachGen.reset()
	var beach := ResourceNodes.beach_range()
	check_eq(beach.y - beach.x, BeachGen.nodes().size(), "every beach picking in the range")
	var list := ResourceNodes.all()
	for i in range(beach.x, beach.y):
		check(ResourceNodes.BEACH_KINDS.has(list[i].kind), "node %d is a beach picking, not %s" % [i, list[i].kind])
	check(beach.y < list.size(), "the seams come after them")
	WorldGen.reset()
	ResourceNodes.reset()
	BeachGen.reset()
