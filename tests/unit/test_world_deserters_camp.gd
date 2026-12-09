extends TestCase
## World stream: generator v4's deserters' camps (IslandGen.DESERTERS, RuinLayout.deserters_camp,
## RuinKit._palisade and _spear_rack): a staked camp in the woods out of sight of every road, on
## the map, with its plunder; version 3 has none. Puts the world back to Ashgrove.


func _camps() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "deserters_camp")


func test_version_three_has_no_deserters() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_camps().is_empty(), "the live island has no deserters' camp")
	WorldGen.reset()


func test_version_four_hides_camps_away_from_the_roads() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var camps := _camps()
		check(camps.size() >= 1 and camps.size() <= 2, "seed %d has a camp or two (%d)" % [s, camps.size()])
		for c in camps:
			check_eq(int(c.grade), 2, "grade 2")
			check(not Ruins.is_find(c.kind), "on the map")
			check_eq(Ruins.label(c.kind), "Deserters' Camp", "named")
			check(WorldGen.road_distance(c.pos.x, c.pos.z) >= WorldGen.ROAD_CAP - 0.5, "seed %d: out of sight of the roads" % s)
			var sp := WorldGen.spawn_point()
			check(Vector2(c.pos.x - sp.x, c.pos.z - sp.z).length() > 190.0, "not by the landing")
	WorldGen.reset()


func test_a_camp_is_staked_muted_and_has_plunder() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var c: Dictionary = _camps()[0]
	var ps := RuinKit.parts(c)
	var names := {}
	var stakes := 0
	for p in ps:
		var o: Vector3 = p.xform.origin
		names[p.name] = true
		if p.name == "stake":
			stakes += 1
		check(p.color.s < 0.45 and p.color.v > 0.12, "the camp's %s is a muted natural" % p.name)
		check(Vector2(o.x - c.pos.x, o.z - c.pos.z).length() < float(c.radius), "the camp's %s stays on its pad" % p.name)
	for n in ["stake", "stake_tip", "gate_post", "palisade_rail", "tent_canvas", "blind_pole", "spear", "spear_head"]:
		check(names.has(n), "it has its %s" % n)
	check(stakes > 100, "a ring of stakes (%d)" % stakes)
	check(ps.size() < 520, "and not too many parts (%d)" % ps.size())
	var loot := RuinLayout.loot_spots(c).map(func(l): return l.kind)
	loot.sort()
	check_eq(loot, ["body", "body", "chest", "crate", "sack"], "the plunder and two deserters")
	for l in RuinLayout.loot_spots(c):
		check(Vector2(l.pos.x - c.pos.x, l.pos.z - c.pos.z).length() < 10.4, "the %s is inside the stakes" % l.kind)
	WorldGen.reset()


func test_the_gate_is_open() -> void:
	var plan := RuinLayout.deserters_camp(42, Vector3(10.0, 0.0, 20.0))
	var pal: Dictionary = plan.pieces[0]
	check_eq(str(pal.piece), "palisade", "the stakes come first")
	var site := {"id": 0, "kind": "deserters_camp", "pos": Vector3.ZERO, "rot": 0.0, "radius": 16.0, "layout_seed": 42}
	var gate_dir := Vector2.from_angle(float(pal.gate))
	for p in RuinKit.parts(site):
		if p.name == "stake":
			var o: Vector3 = p.xform.origin
			check(Vector2(o.x, o.z).normalized().dot(gate_dir) < 0.995, "no stake stands in the gate")


func test_same_seed_same_camp() -> void:
	check_eq(str(RuinLayout.deserters_camp(42, Vector3(1.0, 0.0, 2.0))), str(RuinLayout.deserters_camp(42, Vector3(1.0, 0.0, 2.0))), "the same seed builds the same camp")
