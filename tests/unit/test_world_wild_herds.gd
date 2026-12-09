extends TestCase
## World stream: generator v4's herds out across the island and up on the hills (Wildlife,
## "deer on the hills"), while v3, the live island, keeps exactly the herds it has. Puts the
## world back to Ashgrove.


func test_version_three_keeps_its_herds() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var v3 := Wildlife.generate()
	check_eq(Wildlife.describe(), "18 grazers in 5 herds", "the live island's herds")
	for c in v3:
		check(c.pos.y <= Wildlife.MAX_HEIGHT, "v3 grazers keep to the lower slopes")
	WorldGen.reset()


func test_version_four_has_herds_across_the_island_and_on_the_hills() -> void:
	for s in [1126, 7]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_HILLS)
		var v3 := Wildlife.generate()
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var v4 := Wildlife.generate()
		check(v4.size() > v3.size() + 30, "seed %d: v4 has many more grazers (%d vs %d)" % [s, v4.size(), v3.size()])
		var sp := WorldGen.spawn_point()
		var far := 0
		var high := 0
		var homes := {}
		for c in v4:
			check_eq(int(c.id), v4.find(c), "ids follow the list")
			homes[c.herd] = c.home
			if Vector2(c.home.x - sp.x, c.home.z - sp.z).length() >= Wildlife.WILD_MIN_SPAWN:
				far += 1
				check(Ruins.at(c.home).is_empty(), "a wild herd's home is off every ruin's pad")
			if c.pos.y > Wildlife.MAX_HEIGHT:
				high += 1
			check(Wildlife.good_ground(c.pos.x, c.pos.z) or c.pos == c.home, "grazer %d stands on good ground" % c.id)
			check(c.pos.y <= Wildlife.HILL_HEIGHT and c.pos.y < WorldGen.SNOW_LINE, "under the snow")
		check(far > 30, "seed %d: most grazers live out in the wild (%d)" % [s, far])
		check(high > 0, "seed %d: some graze up on the hills (%d)" % [s, high])
		var keys := homes.keys()
		for i in keys.size():
			for j in range(i + 1, keys.size()):
				var a: Vector3 = homes[keys[i]]
				var b: Vector3 = homes[keys[j]]
				if Vector2(a.x - sp.x, a.z - sp.z).length() >= Wildlife.WILD_MIN_SPAWN:
					check(Vector2(a.x - b.x, a.z - b.z).length() >= Wildlife.WILD_SPACING - 0.01 or Vector2(b.x - sp.x, b.z - sp.z).length() < Wildlife.WILD_MIN_SPAWN,
						"wild herds keep apart")
	WorldGen.reset()


func test_ashgrove_is_untouched() -> void:
	WorldGen.reset()
	var a := Wildlife.generate()
	check(a.size() > 0 and a.size() <= Wildlife.HERD_COUNT * Wildlife.HERD_MAX_SIZE, "Ashgrove keeps only its meadow herds")
