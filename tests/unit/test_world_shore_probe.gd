extends TestCase
## World stream, basics 3 (fast to load): a birch looks 8 ways for water before it grows
## (FloraSpots._is_shore), and those looks were most of the birches' share of a first landing.
## On version 3+ islands a look now skips reading the ground where a floor under the land proves
## it above the water (WorldGen.surely_above, IslandGen.surely_dry with its own bar). Only looks
## that would have said "no water" may skip, so no birch moves: this holds the probe to a frozen
## copy of the old one, the birches to the old ones spot for spot, and surely_above to the real
## ground. Puts the world back to Ashgrove.


func test_birches_where_they_were_and_quicker_on_the_live_island() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	_check_birches("v3 seed 1126", true)
	WorldGen.reset()


func test_birches_where_they_were_on_a_version_four_island() -> void:
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	_check_birches("v4 seed 7", false)
	WorldGen.reset()


func test_the_probe_answers_as_before_on_every_world() -> void:
	for cfg in [[1126, 3000.0, WorldGen.ISLAND_HILLS], [7, 1500.0, WorldGen.ISLAND_FINDS], [5, 1500.0, WorldGen.ISLAND], [77, 800.0, WorldGen.KINGDOM], []]:
		if cfg.is_empty():
			WorldGen.reset()
		else:
			WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var rng := RandomNumberGenerator.new()
		rng.seed = 404
		var h := WorldGen.half_size() - 4.0
		var asked := 0
		var shores := 0
		var differ := 0
		var tries := 0
		# Spots in the birch's height band, where the probe is really asked.
		while asked < 1500 and tries < 200000:
			tries += 1
			var x := rng.randf_range(-h, h)
			var z := rng.randf_range(-h, h)
			var y := Terrain.height(x, z)
			if not FloraSpots._shore_band(x, z, y):
				continue
			asked += 1
			var want := _old_is_shore(x, z, y, 0.3)
			if want:
				shores += 1
			if FloraSpots._is_shore(x, z, y, 0.3) != want:
				differ += 1
		var label := "Ashgrove" if cfg.is_empty() else "v%d seed %d" % [cfg[2], cfg[0]]
		check(asked >= 500, "%s: the probe is asked on enough spots (%d)" % [label, asked])
		check(shores > 0, "%s: some spots really are by the water (%d)" % [label, shores])
		check_eq(differ, 0, "%s: every probe answers as the old one" % label)
	WorldGen.reset()


func test_surely_above_is_never_wrong() -> void:
	for gv in [WorldGen.ISLAND_HILLS, WorldGen.ISLAND_FINDS]:
		WorldGen.configure(1126, 3000.0, gv)
		var rng := RandomNumberGenerator.new()
		rng.seed = 55
		var h := WorldGen.half_size()
		for bar in [WorldGen.KINGDOM_WATER, 1.0, 5.0]:
			var said := 0
			var wrong := 0
			var land := 0
			for i in 15000:
				var x := rng.randf_range(-h, h)
				var z := rng.randf_range(-h, h)
				if WorldGen.open_sea(x, z):
					continue
				land += 1
				if WorldGen.surely_above(x, z, bar):
					said += 1
					if WorldGen.height(x, z) <= bar:
						wrong += 1
			check_eq(wrong, 0, "v%d: surely above %.1f m is never wrong" % [gv, bar])
			if bar == WorldGen.KINGDOM_WATER:
				check(said > land / 3, "v%d: it proves most of the land above the water (%d of %d)" % [gv, said, land])
	# surely_dry's own bar (sand) is unchanged when no bar is given.
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	WorldGen.height(0.0, 0.0) # lays the island out if no earlier test left it kept (WorldKeep): _L is empty until then
	var L := WorldGen._L
	var rng := RandomNumberGenerator.new()
	rng.seed = 56
	var more := 0
	for i in 4000:
		var x := rng.randf_range(-1400.0, 1400.0)
		var z := rng.randf_range(-1400.0, 1400.0)
		var dry := IslandGen.surely_dry(L, x, z)
		if dry:
			check(IslandGen.surely_dry(L, x, z, WorldGen.KINGDOM_WATER), "proved off the sand is proved above the water")
		elif IslandGen.surely_dry(L, x, z, WorldGen.KINGDOM_WATER):
			more += 1
	check(more > 0, "the water's bar proves more ground than the sand's (%d more)" % more)
	WorldGen.reset()
	check(not WorldGen.surely_above(0.0, 0.0, -100.0), "Ashgrove never answers surely above")
	WorldGen.configure(5, 1500.0, WorldGen.ISLAND)
	check(not WorldGen.surely_above(0.0, 0.0, -100.0), "a version 2 island never answers surely above")
	WorldGen.reset()


func _check_birches(label: String, timed: bool) -> void:
	ResourceNodes.all()
	var n := FloraSpots.scale_for_world()
	var count := int(FloraSpots.BIRCHES * sqrt(n))
	var trees := ForestScatter.scatter()
	var runs := {}
	var took := {}
	for which in (["old", "new", "old again", "new again"] if timed else ["old", "new"]):
		var blockers := FloraSpots._Grid.new(FloraSpots.TREE_CLEARANCE)
		for it in trees:
			blockers.add(it.pos)
		var out: Array = []
		var fits := _old_is_shore if which.begins_with("old") else FloraSpots._is_shore
		var t0 := Time.get_ticks_usec()
		FloraSpots._scatter(out, "birch", count, FloraSpots.SEED_OFFSET, blockers, FloraSpots._shore_band, fits)
		took[which] = Time.get_ticks_usec() - t0
		runs[which] = out
	check(runs.old.size() > 50, "%s: birches grow (%d)" % [label, runs.old.size()])
	check_eq(runs.new.size(), runs.old.size(), "%s: as many birches as before" % label)
	check(runs.new == runs.old, "%s: every birch where it was, in the same order" % label)
	if timed:
		# About 415 to 340 ms here (v4 about 520 to 405); asked only to be quicker, best of two
		# and then up to three more rounds (TestCase.check_quicker), so a busy CI box can't flake it.
		var grow := func(fits: Callable) -> void:
			var blockers := FloraSpots._Grid.new(FloraSpots.TREE_CLEARANCE)
			for it in trees:
				blockers.add(it.pos)
			FloraSpots._scatter([], "birch", count, FloraSpots.SEED_OFFSET, blockers, FloraSpots._shore_band, fits)
		var old_us: int = mini(took.old, took["old again"])
		var new_us: int = mini(took.new, took["new again"])
		check_quicker(new_us, old_us, grow.bind(FloraSpots._is_shore), grow.bind(_old_is_shore),
			"%s: the birches grow quicker" % label, 4)


## FloraSpots._is_shore before its looks could skip the ground (until 2026-12-15), frozen. Do not
## change it.
func _old_is_shore(x: float, z: float, y: float, slope: float) -> bool:
	if y < Terrain.water_level() + 0.6 or y > Terrain.water_level() + 5.0 or slope > 0.9:
		return false
	var probe := FloraSpots.SHORE_PROBE + (WorldGen.SAND_CLEAR if WorldGen.is_kingdom() else 0.0)
	for i in 8:
		var a := TAU * i / 8.0
		if Terrain.height(x + cos(a) * probe, z + sin(a) * probe) < Terrain.water_level():
			return true
	return false
