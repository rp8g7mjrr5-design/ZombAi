extends TestCase
## World stream: the forest's new country dressing (CountryDressing "lean_to" and
## "feeding_ground"): someone's shelter on the run, and where the dead fed. Version 4 only.


func test_the_woods_have_shelters_and_feeding_grounds() -> void:
	var seen := {}
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		for sp in CountryDressing.spots():
			if sp.kind in ["lean_to", "feeding_ground"]:
				seen[sp.kind] = seen.get(sp.kind, 0) + 1
				check(WorldGen.biome_at(sp.pos.x, sp.pos.y) in ["forest", "pine_hills"], "%s stands in the woods" % sp.kind)
	check(seen.get("lean_to", 0) >= 3 and seen.get("feeding_ground", 0) >= 3, "both turn up across the islands (%s)" % str(seen))
	WorldGen.reset()


func test_a_shelter_and_a_carcass_are_built() -> void:
	var out: Array = []
	CountryDressing.dress(out, {"kind": "lean_to", "pos": Vector2.ZERO, "yaw": 0.0, "seed": 4})
	var branches := out.filter(func(p): return p.name == "lean_branch").size()
	check_eq(branches, 7, "seven branches against the ridge")
	out.clear()
	CountryDressing.dress(out, {"kind": "feeding_ground", "pos": Vector2.ZERO, "yaw": 0.0, "seed": 4})
	var names := {}
	for p in out:
		names[p.name] = names.get(p.name, 0) + 1
		check(p.color.s < 0.45 and p.color.v > 0.12, "%s is muted" % p.name)
	check_eq(names.get("rib", 0), 6, "six ribs")
	check(names.has("skull") and names.has("spine"), "a skull and a spine")
