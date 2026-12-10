extends TestCase
## World stream: generator v4's ice house (IslandGen.ICE_HOUSE, RuinLayout.ice_house,
## RuinKit._ice_mound and _straw_bales): a turfed mound in the woods with a stone passage into its
## front, a chest left in the passage. On the map with its loot. Version 3 has none. Puts the
## world back to Ashgrove.


func _ice() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "ice_house")


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_ice().is_empty(), "the live island has none")
	WorldGen.reset()


func test_version_four_hides_one_in_the_trees() -> void:
	var woods := 0
	var total := 0
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var hs := _ice()
		check(hs.size() >= 1, "seed %d has an ice house (%d)" % [s, hs.size()])
		var L: Dictionary = WorldGen._L
		for h in hs:
			total += 1
			check_eq(int(h.grade), 2, "grade 2")
			check_eq(Ruins.label(h.kind), "Ice house", "it has a name on the map")
			if IslandGen.biome_for(L, h.pos.x, h.pos.z, IslandGen.land(L, h.pos.x, h.pos.z)) == "forest":
				woods += 1
	check(woods * 2 >= total, "most are in the woods (%d of %d)" % [woods, total])
	WorldGen.reset()


func test_a_mound_a_passage_and_a_chest_in_it() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var h: Dictionary = _ice()[0]
	var plan := RuinLayout.plan(h)
	var count := {}
	for q in plan.pieces:
		count[q.piece] = count.get(q.piece, 0) + 1
	check_eq(count, {"ice_mound": 1, "straw_bales": 1}, "its pieces")
	var kinds := {}
	var chest := Vector3.ZERO
	for l in RuinLayout.loot_spots(h):
		kinds[l.kind] = kinds.get(l.kind, 0) + 1
		check(Vector2(l.pos.x - h.pos.x, l.pos.z - h.pos.z).length() < float(h.radius), "%s on the pad" % l.kind)
		if l.kind == "chest":
			chest = l.pos
	check_eq(kinds, {"chest": 1, "sack": 1, "body": 1}, "a chest, a sack, the keeper")
	var walls := []
	var mound := 0
	for part in RuinKit.parts(h):
		check(part.color.s < 0.45 and part.color.v > 0.12, "the ice house's %s is a muted natural" % part.name)
		if part.name == "ice_passage":
			walls.append((part.xform as Transform3D).origin)
		elif part.name == "ice_mound":
			mound += 1
	check(mound >= 3, "the mound draws in to its top (%d courses)" % mound)
	check_eq(walls.size(), 2, "the passage has two walls")
	if walls.size() == 2:
		var a: Vector3 = walls[0]
		var b: Vector3 = walls[1]
		var mid := (a + b) * 0.5
		check(Vector2(chest.x - mid.x, chest.z - mid.z).length() < 1.2, "the chest sits in the passage")
	check(RuinKit.FLAT_PARTS.has("ice_floor"), "the passage floor is no camera solid")
	check(RuinLayout.is_bare(chest.x, chest.z), "no grass in the passage")
	WorldGen.reset()


func test_an_ice_house_keeps_meat() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 211
	var got := {}
	for i in 300:
		for item in Loot.roll(2, "chest", rng, "ice_house"):
			got[str(item)] = true
	check(got.has("cooked_meat") and got.has("cloth"), "meat and cloth (%s)" % str(got.keys()))


func test_same_seed_same_ice_house() -> void:
	check_eq(RuinLayout.ice_house(42), RuinLayout.ice_house(42), "deterministic")
	check(str(RuinLayout.ice_house(42)) != str(RuinLayout.ice_house(43)), "another seed lays it out differently")
