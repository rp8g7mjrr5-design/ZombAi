extends TestCase
## World stream: generator v4's ford (IslandGen.FORD, RuinLayout.ford, RuinKit._ford_stones):
## stepping stones across a river where no bridge was built, a waymark cairn, a stuck cart. On
## the map with its loot. Version 3 has none. Puts the world back to Ashgrove.


func _fords() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "ford")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_fords().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_stones_cross_a_river() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var fs := _fords()
		check(fs.size() >= 1, "seed %d has a ford (%d)" % [s, fs.size()])
		var L: Dictionary = WorldGen._L
		for f in fs:
			check_eq(int(f.grade), 1, "grade 1")
			check_eq(Ruins.label(f.kind), "Ford", "it has a name on the map")
			check(float(f.pos.y) > WorldGen.water_level(), "seed %d: the site stands dry" % s)
			for b in (L.get("bridges", []) as Array):
				check(Vector2(f.pos.x, f.pos.z).distance_to(((b.a as Vector2) + (b.b as Vector2)) * 0.5) >= IslandGen.FORD_BRIDGE, "seed %d: no bridge nearby" % s)
			var wet := 0
			var dry_ends := 0
			var stones := []
			for p in RuinKit.parts(f):
				if p.name == "ford_stone":
					stones.append(p)
			check(stones.size() >= 6, "seed %d: a line of stones (%d)" % [s, stones.size()])
			for i in stones.size():
				var o: Vector3 = (stones[i].xform as Transform3D).origin
				var top: float = o.y + (stones[i].xform as Transform3D).basis.get_scale().y * 0.5
				var ground := Terrain.height(o.x, o.z)
				check(top > WorldGen.water_level() + 0.1, "seed %d: a stone's top stands over the water (%.2f)" % [s, top])
				if ground < WorldGen.water_level():
					wet += 1
				elif i == 0 or i == stones.size() - 1:
					dry_ends += 1
			check(wet >= 3, "seed %d: stones stand in the river (%d)" % [s, wet])
			# A worn path runs down to the first stone and up from the last, on dry ground.
			var near_path := 0
			var far_path := 0
			var first: Vector3 = (stones[0].xform as Transform3D).origin
			var last: Vector3 = (stones[stones.size() - 1].xform as Transform3D).origin
			for p in RuinKit.parts(f):
				if p.name == "ford_path":
					var o: Vector3 = (p.xform as Transform3D).origin
					check(Terrain.height(o.x, o.z) > WorldGen.water_level(), "seed %d: the path stays dry" % s)
					if o.distance_to(first) < o.distance_to(last):
						near_path += 1
					else:
						far_path += 1
			check(near_path >= 4 and far_path >= 3, "seed %d: a path on both banks (%d, %d)" % [s, near_path, far_path])
			var back := RuinLayout.to_world(f, Vector2(0.0, -4.0))
			check(RuinLayout.is_bare(back.x, back.z), "seed %d: no grass on the path" % s)
			check_eq(dry_ends, 2, "seed %d: both ends on dry ground" % s)
	WorldGen.reset()


func test_a_cairn_a_cart_and_the_drowned() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var f: Dictionary = _fords()[0]
	var plan := RuinLayout.plan(f)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
		check((q.pos as Vector2).length() < float(f.radius), "%s stands on the pad" % q.piece)
	check_eq(count, {"ford_stones": 1, "cairn": 1, "cart": 1}, "its pieces")
	var kinds := {}
	for l in RuinLayout.loot_spots(f):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - f.pos.x, l.pos.z - f.pos.z).length() < float(f.radius), "%s on the pad" % l.kind)
	check_eq(kinds, {"crate": 1, "sack": 1, "body": 1}, "the cart's crate, the carter's sack, the drowned")
	for p in RuinKit.parts(f):
		check(p.color.s < 0.45 and p.color.v > 0.12, "the ford's %s is a muted natural" % p.name)
	WorldGen.reset()


func test_a_ford_keeps_supplies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 103
	var got := {}
	for i in 300:
		for item in Loot.roll(1, "crate", rng, "ford"):
			got[str(item)] = true
	check(got.has("cooked_meat") and got.has("waterskin"), "food and water (%s)" % str(got.keys()))


func test_same_seed_same_ford() -> void:
	check_eq(RuinLayout.ford(42), RuinLayout.ford(42), "deterministic")
	check(str(RuinLayout.ford(42)) != str(RuinLayout.ford(43)), "another seed lays it out differently")
