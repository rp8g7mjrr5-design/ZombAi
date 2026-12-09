extends TestCase
## World stream: generator v4's windmills (IslandGen.WINDMILL, RuinLayout.windmill,
## RuinKit._windmill): a post mill on a rise in the farmland or moor, on the map, tall enough
## to steer by, with its loot; version 3 has none. Puts the world back to Ashgrove.


func _mills() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "windmill")


func test_version_three_has_no_windmills() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_mills().is_empty(), "the live island has no windmills")
	WorldGen.reset()


func test_version_four_puts_windmills_on_rises() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var mills := _mills()
		check(mills.size() >= 1 and mills.size() <= 2, "seed %d has a windmill or two (%d)" % [s, mills.size()])
		for m in mills:
			check_eq(int(m.grade), 2, "a windmill is grade 2")
			check(not Ruins.is_find(m.kind), "a windmill is on the map")
			check(Vector2(m.pos.x, m.pos.z).distance_to(Vector2(WorldGen.spawn_point().x, WorldGen.spawn_point().z)) > 100.0, "not on the landing")
			var around := 0.0
			for k in 8:
				var q := Vector2(m.pos.x, m.pos.z) + Vector2.from_angle(TAU * k / 8.0) * 60.0
				around += Terrain.height(q.x, q.y)
			check(m.pos.y > around / 8.0 - 1.0, "seed %d: the mill stands on a rise, not in a hollow (%.1f over %.1f)" % [s, m.pos.y, around / 8.0])
	WorldGen.reset()


func test_a_windmill_is_tall_muted_and_looted() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var m: Dictionary = _mills()[0]
	var ps := RuinKit.parts(m)
	var top := -INF
	var far := 0
	for p in ps:
		var o: Vector3 = p.xform.origin
		top = maxf(top, o.y - m.pos.y)
		check(p.color.s < 0.45 and p.color.v > 0.12, "the mill's %s is a muted natural" % p.name)
		check(Vector2(o.x - m.pos.x, o.z - m.pos.z).length() < float(m.radius), "the mill's %s stays on its pad" % p.name)
		if p.far:
			far += 1
	check(top > 9.0, "the mill stands tall (%.1f m)" % top)
	check(far >= 8, "its body and sails are drawn far off (%d parts)" % far)
	check(ps.size() < 160, "and it is not too many parts (%d)" % ps.size())
	var loot := RuinLayout.loot_spots(m).map(func(l): return l.kind)
	loot.sort()
	check_eq(loot, ["body", "crate", "sack"], "a windmill's loot")
	WorldGen.reset()


func test_same_seed_same_windmill() -> void:
	var a := RuinLayout.windmill(42, Vector3(10.0, 0.0, 20.0))
	var b := RuinLayout.windmill(42, Vector3(10.0, 0.0, 20.0))
	check_eq(str(a), str(b), "the same seed builds the same mill")
