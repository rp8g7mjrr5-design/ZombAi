extends TestCase
## World stream: the marsh's own plants (world backlog "Basics 3: marsh dressing"). On a v3
## island the marsh grows reed clumps on its wet ground and lily beds on its pools, so it reads
## as a wet, slow place from a distance. Version 2 islands, kingdoms and Ashgrove never change
## (the marsh is appended last, and only v3 has a marsh). Every test puts Ashgrove back.

const SEED := 1126
const SIZE := 3000.0


func _v3() -> Array:
	WorldGen.configure(SEED, SIZE, WorldGen.ISLAND_HILLS)
	ResourceNodes.reset()
	return Flora.spots()


func _done() -> void:
	WorldGen.reset()
	ResourceNodes.reset()


func _of(spots: Array, kind: String) -> Array:
	return spots.filter(func(s): return s.kind == kind)


func test_a_v3_marsh_has_reeds_and_lilies_in_their_places() -> void:
	var spots := _v3()
	var reeds := _of(spots, "reeds")
	var lilies := _of(spots, "lilies")
	check(reeds.size() >= 200, "reed clumps in the marsh (%d)" % reeds.size())
	check(lilies.size() >= 20, "lily beds on the marsh pools (%d)" % lilies.size())
	var wl := Terrain.water_level()
	var bad := {}
	for s in reeds:
		var p: Vector3 = s.pos
		if absf(p.y - Terrain.height(p.x, p.z)) > 0.01:
			bad["reed off the ground"] = true
		if p.y < wl + Flora.REED_GROUND.x - 0.01 or p.y > wl + Flora.REED_GROUND.y + 0.01:
			bad["reed out of the wet band"] = true
		if WorldGen.marsh_at(p.x, p.z) < Flora.MARSH_MIN:
			bad["reed outside the marsh"] = true
	for s in lilies:
		var p: Vector3 = s.pos
		check_near(p.y, wl, 0.001, "a lily bed floats on the water")
		var depth := wl - Terrain.height(p.x, p.z)
		if depth < Flora.LILY_DEPTH.x - 0.01 or depth > Flora.LILY_DEPTH.y + 0.01:
			bad["lily bed out of its depth (%.2f)" % depth] = true
		if WorldGen.marsh_at(p.x, p.z) < Flora.MARSH_MIN:
			bad["lily bed outside the marsh"] = true
		for part in Flora.parts(s): # every pad over water, a hair above it
			var o: Vector3 = part.xform.origin
			if o.y < wl + 0.005 or o.y > wl + 0.12:
				bad["a pad not on the surface"] = true
	for s in reeds + lilies:
		if not ResourceNodes.near(s.pos, Flora.NODE_CLEARANCE).is_empty():
			bad["on a resource node"] = true
		if WorldGen.road_distance(s.pos.x, s.pos.z) < WorldGen.ROAD_HALF_WIDTH + 0.99:
			bad["on a road"] = true
	check(bad.is_empty(), "reeds and lilies stay in the marsh, on their ground (%s)" % str(bad.keys()))
	_done()


func test_parts_are_marsh_plants_not_solids() -> void:
	var spots := _v3()
	var reed: Dictionary = _of(spots, "reeds")[0]
	var lily: Dictionary = _of(spots, "lilies")[0]
	var rp := Flora.parts(reed)
	check(rp.size() >= Flora.REED_BLADES - 2, "a clump has its blades (%d)" % rp.size())
	for p in rp:
		check(p.layer == "ReedBlades" or p.layer == "ReedHeads", "reed parts on reed layers")
		var top: Vector3 = p.xform * Vector3(0, 0.5, 0)
		check(top.y - reed.pos.y < 2.8, "a reed stands about head high, not a tree (%.2f)" % (top.y - reed.pos.y))
	for p in Flora.parts(lily):
		check(p.layer == "LilyPads" or p.layer == "LilyBlooms", "lily parts on lily layers")
	check(not Flora.is_solid("reeds") and not Flora.is_solid("lilies"), "you walk through reeds and pads")
	check(Flora.is_solid("birch") and Flora.is_solid("palm"), "trees still stop the camera")
	var lay := Flora.layout([reed, lily])
	check(lay.ReedBlades.size() > 0 and lay.LilyPads.size() > 0, "both draw on their own layers")
	_done()


func test_marsh_colours_are_grounded() -> void:
	for c in [Palette.REED, Palette.REED_DRY, Palette.REED_HEAD, Palette.LILY_PAD, Palette.LILY_BLOOM]:
		check((c as Color).s < 0.45, "marsh colour %s is a muted natural (s %.2f)" % [c, (c as Color).s])


func test_only_v3_grows_a_marsh() -> void:
	WorldGen.configure(SEED, SIZE, WorldGen.ISLAND)
	ResourceNodes.reset()
	check_eq(WorldGen.marsh_at(0.0, 0.0), 0.0, "v2 has no marsh")
	var v2 := Flora.spots()
	check_eq(_of(v2, "reeds").size() + _of(v2, "lilies").size(), 0, "no reeds or lilies on the live v2 island")
	_done()
	check_eq(WorldGen.marsh_at(10.0, 10.0), 0.0, "Ashgrove has no marsh")


func test_marsh_is_deterministic() -> void:
	var a := _v3().duplicate()
	var b := Flora.generate()
	check_eq(a.size(), b.size(), "same number of spots")
	for i in range(a.size() - 1, maxi(a.size() - 400, 0), -7):
		check(a[i].kind == b[i].kind and (a[i].pos as Vector3).is_equal_approx(b[i].pos), "spot %d same every time" % i)
	_done()
