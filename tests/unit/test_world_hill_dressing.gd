extends TestCase
## World stream: the stony hills' new country dressing (CountryDressing "rock_shelter" and
## "scree"): an overhang someone wintered under, and spills of broken stone. Version 4 only.


func test_the_hills_have_shelters_and_scree() -> void:
	var seen := {}
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		for sp in CountryDressing.spots():
			if sp.kind in ["rock_shelter", "scree"]:
				seen[sp.kind] = seen.get(sp.kind, 0) + 1
				check(WorldGen.biome_at(sp.pos.x, sp.pos.y) in ["stone_hills", "pine_hills"], "%s stands in the hills" % sp.kind)
	check(seen.get("rock_shelter", 0) >= 2 and seen.get("scree", 0) >= 1, "both turn up across the islands (%s)" % str(seen))
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(CountryDressing.spots().is_empty(), "version 3 has no dressing")
	WorldGen.reset()


func test_a_shelter_and_a_scree_are_built() -> void:
	var out: Array = []
	CountryDressing.dress(out, {"kind": "rock_shelter", "pos": Vector2.ZERO, "yaw": 0.0, "seed": 4})
	var names := {}
	for p in out:
		names[p.name] = names.get(p.name, 0) + 1
		check(p.color.s < 0.45 and p.color.v > 0.12, "%s is muted" % p.name)
	check_eq(names.get("shelter_rock", 0), 2, "two rocks hold the slab")
	check(names.has("shelter_slab") and names.has("shelter_ring"), "a roof slab and a fire ring")
	out.clear()
	CountryDressing.dress(out, {"kind": "scree", "pos": Vector2.ZERO, "yaw": 0.0, "seed": 4})
	var stones := out.filter(func(p): return p.name == "scree_stone").size()
	check(stones >= 14, "a spill of stones (%d)" % stones)
	for p in out:
		check(p.color.s < 0.45 and p.color.v > 0.12, "%s is muted" % p.name)


func test_scree_spills_downhill() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var checked := 0
	for sp in CountryDressing.spots():
		if sp.kind != "scree":
			continue
		var fwd := Vector2(sin(float(sp.yaw)), cos(float(sp.yaw)))
		var a: Vector2 = sp.pos - fwd * 2.5
		var b: Vector2 = sp.pos + fwd * 2.5
		if absf(WorldGen.height(a.x, a.y) - WorldGen.height(b.x, b.y)) < 0.1:
			continue # flat ground: any way will do
		check(WorldGen.height(b.x, b.y) < WorldGen.height(a.x, a.y), "the scree's wide end lies downhill")
		checked += 1
	check(checked > 0, "some scree on a slope")
	WorldGen.reset()
