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


func test_version_four_has_a_herd_near_every_landing() -> void:
	for s in [1126, 7, 42]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_HILLS)
		var v3 := Wildlife.generate()
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var v4 := Wildlife.generate()
		for l in WorldGen.landings():
			var best := INF
			for c in v4:
				best = minf(best, Vector2(c.home.x, c.home.z).distance_to(l))
			check(best <= Wildlife.LANDING_HERD_REACH, "seed %d: a herd within %.0f m of landing %s (nearest %.0f m)" % [s, Wildlife.LANDING_HERD_REACH, l, best])
		for c in v4:
			check(Wildlife.good_ground(c.pos.x, c.pos.z) or c.pos == c.home, "seed %d: grazer %d stands on good ground" % [s, c.id])
			check(Ruins.at(Vector3(c.home.x, 0.0, c.home.z)).is_empty() or Vector2(c.home.x, c.home.z).distance_to(Vector2(WorldGen.spawn_point().x, WorldGen.spawn_point().z)) < Wildlife.WILD_MIN_SPAWN,
				"seed %d: no herd home on a ruin's pad" % s)
		# The landing herds come last: every grazer v4 had before keeps its id and home.
		var before := v4.filter(func(c): return Vector2(c.home.x, c.home.z).distance_to(Vector2(WorldGen.spawn_point().x, WorldGen.spawn_point().z)) < Wildlife.HERD_MAX_RADIUS + 1.0)
		check(before.size() > 0 and int(before[0].id) == 0, "seed %d: the landing ring still leads the list" % s)
		check(v4.size() >= v3.size(), "seed %d: v4 keeps v3's count or more" % s)
	WorldGen.reset()


func test_landing_herds_come_last_and_are_the_same_every_time() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var all := Wildlife.generate()
	var again := Wildlife.generate()
	check_eq(again.size(), all.size(), "the same list every time")
	for i in all.size():
		check_eq(again[i].home, all[i].home, "grazer %d's home is the same every time" % i)
	# The last herd is a landing herd: inside its reach band of some landing, off the first one.
	var last: Vector3 = all[all.size() - 1].home
	var in_band := false
	for l in WorldGen.landings().slice(1):
		var d := Vector2(last.x, last.z).distance_to(l)
		if d >= Wildlife.LANDING_HERD_MIN - 0.01 and d <= Wildlife.LANDING_HERD_MAX + 0.01:
			in_band = true
	check(in_band, "the landing herds are appended after the wild ones")
	WorldGen.reset()
