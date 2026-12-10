extends TestCase
## World stream: generator v4's fish weir (IslandGen.FISH_WEIR, RuinLayout.fish_weir,
## RuinKit._weir and _trap_pile): a V of stakes and wattle out into a river from its bank, traps
## at its point, a rack and spare traps on the bank. On the map with its loot. Version 3 has none.
## Puts the world back to Ashgrove.


func _weirs() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "fish_weir")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_weirs().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_stakes_a_river() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var ws := _weirs()
		check(ws.size() >= 1, "seed %d has a fish weir (%d)" % [s, ws.size()])
		var L: Dictionary = WorldGen._L
		var water := WorldGen.water_level()
		for f in ws:
			check_eq(int(f.grade), 1, "grade 1")
			check_eq(Ruins.label(f.kind), "Fish weir", "it has a name on the map")
			check(float(f.pos.y) > water, "seed %d: the site stands dry on the bank" % s)
			for b in (L.get("bridges", []) as Array):
				check(Vector2(f.pos.x, f.pos.z).distance_to(((b.a as Vector2) + (b.b as Vector2)) * 0.5) >= IslandGen.FORD_BRIDGE, "seed %d: no bridge nearby" % s)
			var stakes := 0
			var wet := 0
			var traps := 0
			for p in RuinKit.parts(f):
				var o: Vector3 = (p.xform as Transform3D).origin
				if p.name == "weir_stake":
					stakes += 1
					var top: float = o.y + (p.xform as Transform3D).basis.get_scale().y * 0.5
					check(top > water + 0.3, "seed %d: a stake stands out of the water" % s)
					if Terrain.height(o.x, o.z) < water:
						wet += 1
				elif p.name == "weir_trap":
					traps += 1
					check(Terrain.height(o.x, o.z) < water, "seed %d: the traps lie in the stream" % s)
			check(stakes >= 10, "seed %d: two lines of stakes (%d)" % [s, stakes])
			check(wet * 2 >= stakes, "seed %d: most stakes stand in the river (%d of %d)" % [s, wet, stakes])
			check_eq(traps, 2, "seed %d: two traps at the point" % s)
	WorldGen.reset()


func test_a_weir_rack_traps_and_fire() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var f: Dictionary = _weirs()[0]
	var plan := RuinLayout.plan(f)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() < float(f.radius), "%s stands on the pad" % q.piece)
	check_eq(count, {"weir": 1, "rack": 1, "firering": 1, "trap_pile": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(f):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - f.pos.x, l.pos.z - f.pos.z).length() < float(f.radius), "%s on the pad" % l.kind)
		check(Terrain.height(l.pos.x, l.pos.z) > WorldGen.water_level(), "the %s is on dry ground" % l.kind)
	check_eq(kinds, {"body": 1, "sack": 1, "crate": 1}, "the fisher, a sack, a crate")
	for part in RuinKit.parts(f):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the weir's %s is a muted natural" % part.name)
	WorldGen.reset()


func test_a_weir_keeps_food() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 173
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "fish_weir"):
			got[str(item)] = true
	check(got.has("cooked_meat") and got.has("plant_fibre"), "food and fibre (%s)" % str(got.keys()))


func test_same_seed_same_weir() -> void:
	check_eq(RuinLayout.fish_weir(42), RuinLayout.fish_weir(42), "deterministic")
	check(str(RuinLayout.fish_weir(42)) != str(RuinLayout.fish_weir(43)), "another seed lays it out differently")
