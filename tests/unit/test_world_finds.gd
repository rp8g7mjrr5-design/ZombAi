extends TestCase
## World stream: generator v4's small finds between the places (IslandGen.FINDS): a
## traveller's rest, a lone grave and a cairn, two loot spots each, never on the map, while
## version 3, the live island, stays bit-for-bit what it was. Puts the world back to Ashgrove.

const LOOT := {"travellers_rest": ["body", "sack"], "lone_grave": ["body", "crate"], "cairn_cache": ["crate", "sack"], "hunters_blind": ["body", "sack"], "charcoal_camp": ["body", "crate"], "barrow_tomb": ["body", "chest"]}


func _fingerprint() -> String:
	var sum := 0.0
	var bio := ""
	for j in 40:
		for i in 40:
			var x := -1500.0 + 37.0 * i + 11.0
			var z := -1500.0 + 37.0 * j + 7.0
			var h := Terrain.height(x, z)
			sum += h * (1 + (i * 40 + j) % 7)
			bio += WorldGen.biome_for(x, z, h).substr(0, 2)
	return "%.4f %d %d %d %d" % [sum, WorldGen.node_spots().size(), bio.hash(), WorldGen.ruin_sites().size(), RuinLayout.all_loot_spots().size()]


func test_version_three_is_untouched() -> void:
	# The live island since the 3 December wipe, and seed 7, as they were before version 4.
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check_eq(_fingerprint(), "19370.1184 4022 2547796835 32 179", "1126 v3 is bit-for-bit what it was")
	check(Ruins.all().filter(func(r): return Ruins.is_find(r.kind)).is_empty(), "v3 has no finds")
	WorldGen.configure(7, 3000.0, WorldGen.ISLAND_HILLS)
	check_eq(_fingerprint(), "14244.2957 3906 4099418256 36 203", "7 v3 is bit-for-bit what it was")
	WorldGen.reset()


func test_version_four_keeps_every_place_and_adds_finds_after_them() -> void:
	check_eq(WorldGen.LATEST, WorldGen.ISLAND_FINDS, "the next wipe rolls version 4")
	for s in [1126, 7]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_HILLS)
		var v3 := Ruins.all()
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var v4 := Ruins.all()
		check(WorldGen.is_island(), "version 4 is an island")
		for i in v3.size():
			check_eq([v4[i].id, v4[i].kind, v4[i].pos.x, v4[i].pos.z], [v3[i].id, v3[i].kind, v3[i].pos.x, v3[i].pos.z], "site %d is where v3 has it" % i)
		var finds := v4.slice(v3.size()).filter(func(r): return Ruins.is_find(r.kind)) # after the v4 windmills
		check(finds.size() >= 24 and finds.size() <= 36, "a 3 km island has about thirty finds (%d)" % finds.size())
		for k in IslandGen.FINDS:
			check(finds.filter(func(r): return r.kind == k).size() >= 4, "plenty of %s" % k)
		for r in finds:
			check(Ruins.is_find(r.kind) and int(r.grade) == 1, "%s is a grade 1 find" % r.kind)
			check(Vector2(r.pos.x, r.pos.z).distance_to(Vector2(WorldGen.spawn_point().x, WorldGen.spawn_point().z)) > 80.0, "%s is not on the spawn" % r.kind)
			for o in v4:
				if o.id != r.id:
					check(Vector2(r.pos.x, r.pos.z).distance_to(Vector2(o.pos.x, o.pos.z)) > float(o.radius) + IslandGen.FIND_RADIUS + IslandGen.FIND_GAP - 0.01,
						"%s stands clear of %s" % [r.kind, o.kind])
	WorldGen.reset()


func test_every_find_has_its_set_piece_and_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var all := RuinLayout.all_loot_spots()
	var seen := {}
	for r in Ruins.all().filter(func(x): return Ruins.is_find(x.kind)):
		seen[r.kind] = true
		check(RuinLayout.has_plan(r.kind), "%s has a set piece" % r.kind)
		var spots := RuinLayout.loot_spots(r)
		var kinds := spots.map(func(l): return l.kind)
		kinds.sort()
		check_eq(kinds, LOOT[r.kind], "%s's loot" % r.kind)
		check(spots[0].pos.distance_to(spots[1].pos) > 1.5, "%s's loot spots are apart" % r.kind)
		for l in spots:
			check(Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length() < RuinLayout.FIND_YARD, "%s's %s inside its yard" % [r.kind, l.kind])
			check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "%s's %s sits on the ground" % [r.kind, l.kind])
		check_eq(all.filter(func(l): return l.get("ruin_id", -1) == r.id).size(), 2, "the server's loot list holds %s's spots" % r.kind)
		check(RuinLayout.is_bare(r.pos.x + 1.0, r.pos.z), "%s's ground is trodden bare" % r.kind)
		var ps := RuinKit.parts(r)
		check(ps.size() > 4 and ps.size() < 80, "%s is small (%d parts)" % [r.kind, ps.size()])
		for p in ps:
			var o: Vector3 = p.xform.origin
			check(p.layer in RuinKit.LAYERS, "%s is on a known layer" % p.name)
			check(Vector2(o.x - r.pos.x, o.z - r.pos.z).length() < RuinLayout.FIND_YARD + 1.5, "%s's %s stays on the pad" % [r.kind, p.name])
			check(o.y > Terrain.height(o.x, o.z) - 0.2, "%s's %s is not under the ground" % [r.kind, p.name])
			check(p.color.s < 0.45 and p.color.v > 0.12, "%s's %s is a muted natural" % [r.kind, p.name])
		for l in spots:
			var on := ps.filter(func(p): return (p.name == l.kind or p.name == "body_cloak" and l.kind == "body") \
				and Vector2(p.xform.origin.x - l.pos.x, p.xform.origin.z - l.pos.z).length() < 0.05)
			check(on.size() == 1, "%s's %s drawn on its spot" % [r.kind, l.kind])
	for kind in IslandGen.FINDS:
		check(seen.has(kind), "the island has a %s" % kind)
	WorldGen.reset()


func test_finds_are_not_on_the_map() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	BeachGen.reset()
	var ruins := MapWindow.marks().filter(func(x): return x.kind == "ruin")
	var places := Ruins.all().filter(func(r): return not Ruins.is_find(r.kind))
	check_eq(ruins.size(), places.size(), "every place is marked and no find is")
	check(places.size() < Ruins.count(), "the island has finds to stumble on")
	BeachGen.reset()
	WorldGen.reset()


func test_same_seed_same_find() -> void:
	for f in [RuinLayout.travellers_rest, RuinLayout.lone_grave, RuinLayout.cairn_cache, RuinLayout.hunters_blind, RuinLayout.charcoal_camp, RuinLayout.barrow_tomb]:
		check_eq(f.call(42), f.call(42), "deterministic")
		check(str(f.call(42)) != str(f.call(43)), "another seed lays it out differently")
