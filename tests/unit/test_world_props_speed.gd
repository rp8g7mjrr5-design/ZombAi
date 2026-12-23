extends TestCase
## World stream, basics 3 (fast to load): the forest scatter (Props) skips the open sea
## without reading the ground (WorldGen.open_sea), hands the beach ring the heights it already
## read for the slope (WorldGen.near_sand_at), and the ring skips the biome for ground too high
## to be sand. None of that may change one tree: this test holds Props' kingdom scatter to a
## frozen copy of the old one, spot for spot, on a kingdom and on version 2 (the live island)
## and version 3 islands, and checks the two new answers against the old ones.


func test_same_forest_as_the_old_scatter_on_a_v2_island() -> void:
	WorldGen.configure(1126, 1500.0, WorldGen.ISLAND)
	_check_same("v2 island 1126")
	WorldGen.reset()


func test_same_forest_as_the_old_scatter_on_a_v3_island() -> void:
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND_HILLS)
	_check_same("v3 island 5")
	WorldGen.reset()


func test_same_forest_as_the_old_scatter_on_a_kingdom() -> void:
	WorldGen.configure(77, 800.0, WorldGen.KINGDOM)
	_check_same("kingdom 77")
	WorldGen.reset()


func test_open_sea_is_only_ever_water() -> void:
	for gv in [WorldGen.ISLAND, WorldGen.ISLAND_HILLS]:
		WorldGen.configure(1126, 3000.0, gv)
		var rng := RandomNumberGenerator.new()
		rng.seed = 21
		var h := WorldGen.half_size()
		var seas := 0
		var wrong := 0
		for i in 12000:
			var x := rng.randf_range(-h, h)
			var z := rng.randf_range(-h, h)
			if WorldGen.open_sea(x, z):
				seas += 1
				if WorldGen.biome_at(x, z) != "water":
					wrong += 1
		check_eq(wrong, 0, "v%d: open_sea never says sea where the ground isn't water" % gv)
		check(seas > 3000, "v%d: it finds most of the sea (%d of 12000 probes)" % [gv, seas])
	WorldGen.configure(77, 800.0, WorldGen.KINGDOM)
	check(not WorldGen.open_sea(5000.0, 5000.0), "a kingdom never answers open sea")
	WorldGen.reset()
	check(not WorldGen.open_sea(5000.0, 5000.0), "Ashgrove never answers open sea")


func test_near_sand_answers_as_before() -> void:
	for gv in [WorldGen.ISLAND, WorldGen.ISLAND_HILLS]:
		WorldGen.configure(5, 1500.0, gv)
		var rng := RandomNumberGenerator.new()
		rng.seed = 33
		var h := WorldGen.half_size()
		var bad := 0
		var bad_at := 0
		var yes := 0
		var asked := 0
		for i in 6000:
			var x := rng.randf_range(-h, h)
			var z := rng.randf_range(-h, h)
			var y := Terrain.height(x, z)
			if y < 0.0 or y > 8.0:
				continue # the old ring is only interesting near the coast and low ground
			asked += 1
			var old := _old_near_sand(x, z, WorldGen.SAND_CLEAR)
			if old:
				yes += 1
			if WorldGen.near_sand(x, z) != old:
				bad += 1
			if WorldGen.near_sand_at(x, z, y, Terrain.height(x + 1.0, z), Terrain.height(x, z + 1.0)) != old:
				bad_at += 1
		check_eq(bad, 0, "v%d: near_sand answers as the old ring did" % gv)
		check_eq(bad_at, 0, "v%d: near_sand_at answers as the old ring did" % gv)
		check(yes > 20 and yes < asked, "v%d: both answers get asked (%d of %d near sand)" % [gv, yes, asked])
	WorldGen.reset()


func _check_same(what: String) -> void:
	var now := Props._scatter_kingdom(1800)
	var old := _old_scatter_kingdom(1800)
	check_eq(now.size(), old.size(), "%s: as many trees and rocks as the old scatter" % what)
	var differ := 0
	for i in mini(now.size(), old.size()):
		if str(now[i]) != str(old[i]):
			differ += 1
	check_eq(differ, 0, "%s: every tree and rock where the old scatter put it" % what)
	check(now.size() > 100, "%s: the forest grows (%d)" % [what, now.size()])


# ---------------------------------------------------------------------------------------
# The old scatter and beach ring, frozen (before ws/builder/props-scatter-speed).

func _old_scatter_kingdom(count: int) -> Array:
	var target := Props.count_for_world(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) + 7
	var out: Array = []
	var h := WorldGen.half_size() - 4.0
	var sp := WorldGen.spawn_point()
	var pads := Props.ruin_pads(WorldGen.clear_sites())
	var tries := 0
	while out.size() < target and tries < target * 10:
		tries += 1
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		var keep := rng.randf()
		var r := rng.randf()
		var sc := rng.randf_range(0.7, 1.4)
		var rot := rng.randf() * TAU
		if Vector2(x - sp.x, z - sp.z).length() < Props.KINGDOM_SPAWN_CLEAR:
			continue
		var y := Terrain.height(x, z)
		var biome := WorldGen.biome_for(x, z, y)
		if keep >= float(Props.KINGDOM_KEEP.get(biome, 0.0)):
			continue
		if WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + Props.KINGDOM_ROAD_CLEAR:
			continue
		if Props.on_pad(x, z, pads):
			continue
		if _old_near_sand(x, z, WorldGen.SAND_CLEAR):
			continue
		var slope := absf(Terrain.height(x + 1.0, z) - y) + absf(Terrain.height(x, z + 1.0) - y)
		var kind := "rock"
		if slope < (1.4 if biome == "pine_hills" else 0.8):
			match biome:
				"forest":
					kind = ("pine" if r < 0.8 else "ash") if y > 16.0 else ("ash" if r < 0.6 else ("pine" if r < 0.9 else "rock"))
				"stone_hills":
					kind = "pine" if r < 0.45 else "rock"
				"moor":
					kind = "rock" if r < 0.55 else "pine"
				"pine_hills":
					kind = "pine" if r < 0.88 else "rock"
				"marsh":
					kind = "snag" if r < 0.55 else "ash"
				_:
					kind = "ash" if r < 0.75 else "rock"
		if not ResourceNodes.near(Vector3(x, 0.0, z), Props.NODE_CLEARANCE).is_empty():
			continue
		out.append({"pos": Vector3(x, y - 0.1, z), "scale": sc, "kind": kind, "rot": rot})
	return out


static func _old_near_sand(x: float, z: float, r: float) -> bool:
	if not WorldGen.is_kingdom():
		return false
	var h := Terrain.height(x, z)
	if h > WorldGen.SAND_HIGH:
		return false
	var g := Vector2(Terrain.height(x + 1.0, z) - h, Terrain.height(x, z + 1.0) - h).length()
	if h - (g * 1.5 + 0.3) * r > WorldGen.SAND_TOP:
		return false
	if _old_sandy(x, z, h):
		return true
	for ring: float in [0.5, 1.0]:
		var n: int = 6 if ring < 1.0 else 10
		for i in n:
			var q: Vector2 = Vector2(x, z) + Vector2.from_angle(TAU * (float(i) + 0.5 * ring) / n) * r * ring
			if _old_sandy(q.x, q.y, Terrain.height(q.x, q.y)):
				return true
	return false


static func _old_sandy(x: float, z: float, h: float) -> bool:
	var b := WorldGen.biome_for(x, z, h)
	return b == "shore" or b == "water"
