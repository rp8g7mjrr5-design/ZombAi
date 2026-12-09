extends TestCase
## World stream: generator v4's old battlefield (IslandGen.BATTLEFIELD, RuinLayout.battlefield,
## RuinKit's shield line, trebuchet, war banner and war graves): where the kingdom's last field
## army stood and broke, on the map, with its loot. Version 3 has none. Puts the world back to
## Ashgrove.


func _fields() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "old_battlefield")


func test_version_three_has_no_battlefield() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_fields().is_empty(), "the live island has no battlefield")
	WorldGen.reset()


func test_version_four_has_one_on_open_ground_away_from_the_landing() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var fs := _fields()
		check_eq(fs.size(), 1, "seed %d has one battlefield" % s)
		for f in fs:
			check_eq(int(f.grade), 2, "a battlefield is grade 2")
			check(not Ruins.is_find(f.kind), "it is on the map")
			check_eq(Ruins.label(f.kind), "Old Battlefield", "it has a name on the map")
			var sp := WorldGen.spawn_point()
			check(Vector2(f.pos.x - sp.x, f.pos.z - sp.z).length() >= 200.0, "seed %d: well away from the landing" % s)
	WorldGen.reset()


func test_a_battlefield_is_a_broken_line_an_engine_and_graves() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var f: Dictionary = _fields()[0]
	var ps := RuinKit.parts(f)
	var top := -INF
	var far := 0
	var names := {}
	for p in ps:
		var o: Vector3 = p.xform.origin
		names[p.name] = names.get(p.name, 0) + 1
		top = maxf(top, o.y - f.pos.y)
		check(p.color.s < 0.45 and p.color.v > 0.12, "the battlefield's %s is a muted natural" % p.name)
		check(Vector2(o.x - f.pos.x, o.z - f.pos.z).length() < float(f.radius), "the battlefield's %s stays on its pad" % p.name)
		if p.far:
			far += 1
	for n in ["line_bank", "shield", "spear_tip", "arrow", "treb_arm", "treb_leg", "treb_weight", "banner_cloth", "barrow", "grave_hole", "tent_canvas", "cart_bed"]:
		check(names.has(n), "it has its %s" % n)
	check(int(names.get("shield", 0)) >= 8, "shields all along the line (%d)" % int(names.get("shield", 0)))
	check(top > 4.5, "the trebuchet and banner stand tall (%.1f m)" % top)
	check(far >= 20, "the engine, banner and line are drawn far off (%d parts)" % far)
	check(ps.size() < 420, "and it is not too many parts (%d)" % ps.size())
	var loot := RuinLayout.loot_spots(f).map(func(l): return l.kind)
	loot.sort()
	check_eq(loot, ["body", "body", "chest", "crate"], "a battlefield's loot")
	WorldGen.reset()


func test_same_seed_same_battlefield() -> void:
	var a := RuinLayout.battlefield(42, Vector3(10.0, 0.0, 20.0))
	var b := RuinLayout.battlefield(42, Vector3(10.0, 0.0, 20.0))
	check_eq(str(a), str(b), "the same seed builds the same battlefield")
	var c := RuinLayout.battlefield(43, Vector3(10.0, 0.0, 20.0))
	check(str(a) != str(c), "another seed lays it out differently")
