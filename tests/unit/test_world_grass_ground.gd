extends TestCase
## World stream, basics 3 (fast to load): after a landing, the grass's first fill (every cell
## around the camera at once, `Grass._Field`) was the whole stall of the island's first frame,
## about 0.6 s under software GL (builder note 2026-12-16), and most of it was the ground under
## the cells: 121 heights a cell, edges read twice by neighbours, and all 81 points even for a far
## cell that keeps two tufts. `Grass.Ground` reads one shared lattice, and only the points the
## kept tufts stand between. Not a tuft may move or change colour: this holds every cell to a
## frozen copy of the old way (`samples()` and `tufts()` before 2026-12-16), on Ashgrove, the
## live island (v3) and a v4 island, at every tier a cell is built with. Puts the world back.


func test_same_tufts_on_ashgrove() -> void:
	WorldGen.reset()
	_check_same("Ashgrove", Vector3(3.0, 0.0, -2.0))


func test_same_tufts_on_the_live_island() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	_check_same("v3 1126", WorldGen.spawn_point())
	# And a stretch inland, off the beach: farmland and forest, roads and ruins.
	var inland := WorldGen.landing_for(3) * 0.6
	_check_same("v3 1126 inland", Vector3(inland.x, 0.0, inland.z))
	WorldGen.reset()


func test_same_tufts_on_a_version_four_island() -> void:
	WorldGen.configure(7, 1500.0, WorldGen.ISLAND_FINDS)
	_check_same("v4 7", WorldGen.spawn_point())
	WorldGen.reset()


func test_any_order_any_cap_same_tufts() -> void:
	# The field builds a far cell small, then again bigger as you walk up to it, on a ground its
	# neighbours already read. Whatever the ground holds, a cell's tufts are the same.
	WorldGen.reset()
	var ground := Grass.Ground.new()
	var cells: Array[Vector2i] = Grass.cells_near(Vector3(3.0, 0.0, -2.0))
	cells.reverse() # far first, the opposite of the field's order
	for c in cells:
		Grass.tufts_on(c.x, c.y, ground, 1.0, 0.04)
	for c in cells.slice(0, 40):
		for cap in [0.04, 0.34, 1.0]:
			check_eq(Grass.tufts_on(c.x, c.y, ground, 1.0, cap), Grass.tufts_on(c.x, c.y, Grass.Ground.new(), 1.0, cap), "cell %s at cap %.2f" % [c, cap])
	check_eq(Grass.cell(2, -3), _old_tufts(2, -3, _old_samples(2, -3)), "cell() is the old cell")
	check_eq(Grass.cell(0, 0, 0.5), _old_tufts(0, 0, _old_samples(0, 0), 0.5), "and at half density")


func test_reads_each_height_once_and_only_what_it_needs() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var at := WorldGen.spawn_point()
	var ground := Grass.Ground.new()
	var cells: Array[Vector2i] = Grass.cells_near(at)
	for c in cells:
		Grass.tufts_on(c.x, c.y, ground, 1.0, Grass.tier_cap(Grass.cell_distance(c, at)))
	var old := cells.size() * (Grass.STEPS + 3) * (Grass.STEPS + 3) # samples(): 11 x 11 a cell
	check(ground.read < old * 0.45, "the first fill reads %d heights, the old one %d" % [ground.read, old])
	# Forgetting the far cells frees their slots, and reading them again gives the same tufts.
	var before := ground.cells()
	var c0: Vector2i = cells[0]
	ground.forget(func(c: Vector2i) -> bool: return c == c0)
	check(ground.cells() < before, "far ground forgotten (%d cells, was %d)" % [ground.cells(), before])
	var far: Vector2i = cells[cells.size() - 1]
	check_eq(Grass.tufts_on(far.x, far.y, ground, 1.0, 1.0), _old_tufts(far.x, far.y, _old_samples(far.x, far.y)), "a cell read again on a reused slot")
	check_eq(Grass.tufts_on(c0.x, c0.y, ground, 1.0, 1.0), _old_tufts(c0.x, c0.y, _old_samples(c0.x, c0.y)), "the kept cell still reads the same")
	WorldGen.reset()


func test_first_fill_quicker_on_the_live_island() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var at := WorldGen.spawn_point()
	var cells: Array[Vector2i] = Grass.cells_near(at)
	var run_new := func() -> void:
		var ground := Grass.Ground.new()
		for c in cells:
			Grass.tufts_on(c.x, c.y, ground, 1.0, Grass.tier_cap(Grass.cell_distance(c, at)))
	var run_old := func() -> void:
		for c in cells:
			_old_tufts(c.x, c.y, _old_samples(c.x, c.y), 1.0, Grass.tier_cap(Grass.cell_distance(c, at)))
	run_old.call() # the island's lazy state, so neither timing pays it
	# About 315 ms to 250 ms on a 4-core box; asked only to be quicker, so CI can't flake it.
	check_quicker(time_us(run_new), time_us(run_old), run_new, run_old, "the grass's first fill on the live island is quicker")
	WorldGen.reset()


func test_sea_reads_no_neighbours() -> void:
	# Out at sea growth() is none whatever the slope, so a point under the water doesn't read the
	# four heights beside it for a normal: a whole cell at sea reads its own 9 x 9 points, no more.
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var far := WorldGen.half_size() - 40.0
	var c := Vector2i(floori(far / Grass.CELL), floori(far / Grass.CELL))
	var ground := Grass.Ground.new()
	check_eq(Grass.tufts_on(c.x, c.y, ground, 1.0, 1.0).size(), 0, "no grass on the open sea")
	check_eq(ground.read, (Grass.STEPS + 1) * (Grass.STEPS + 1), "a cell at sea reads only its own points")
	WorldGen.reset()


func test_far_cells_read_only_under_tufts_the_clump_could_keep() -> void:
	# The clump noise alone turns most of a thin patch's tufts down, and growth() is never over 1,
	# so a tuft whose keep roll is past its clump's share is turned down unread. A far cell (a
	# small cap, read lazily) looks up the ground only at the corners of tufts that could stand.
	WorldGen.reset()
	var at := Vector3(3.0, 0.0, -2.0)
	var checked := 0
	var skipped := 0
	for c in Grass.cells_near(at):
		var cap := Grass.tier_cap(Grass.cell_distance(c, at))
		if cap <= 0.0 or cap >= Grass.WHOLE_CAP:
			continue
		var ground := Grass.Ground.new()
		Grass.tufts_on(c.x, c.y, ground, 1.0, cap)
		var could := _corners_of_tufts_that_could_stand(c, cap)
		var base := Vector2i(c.x * Grass.STEPS, c.y * Grass.STEPS)
		for j in Grass.STEPS + 1:
			for i in Grass.STEPS + 1:
				var q := base + Vector2i(i, j)
				var looked := _filled(ground, q)
				if looked and not could.has(q):
					check(false, "cell %s at cap %.2f looked up %s, under no tuft that could stand" % [c, cap, q])
					return
				checked += int(looked)
		skipped += _corners_of_tufts_that_could_stand(c, cap, false).size() - could.size()
	check(checked > 500, "far cells to check (%d points looked up)" % checked)
	check(skipped > 200, "the clump spared %d corners" % skipped)


func test_a_whole_cell_reads_what_point_by_point_reads() -> void:
	# A near cell looks its ground up at once (`Ground.whole`, four slots looked up once): the same
	# heights, growth and colours as asking point by point, and not one height more.
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var at := WorldGen.spawn_point()
	var n := Grass.STEPS + 1
	var cells: Array[Vector2i] = Grass.cells_near(at).slice(0, 30)
	var by_point := Grass.Ground.new()
	var at_once := Grass.Ground.new()
	var grew := 0
	for c in cells:
		var got := at_once.whole(c)
		check_eq(got.size(), n * n, "cell %s: an index a point" % c)
		for q in n * n:
			var p := Vector2i(c.x * Grass.STEPS + q % n, c.y * Grass.STEPS + q / n)
			var i := by_point.filled(p)
			var j := got[q]
			var same := by_point.hs[i] == at_once.hs[j] and by_point.ws[i] == at_once.ws[j] and by_point.cols[i] == at_once.cols[j]
			if not same:
				check(false, "cell %s point %s: %f %f %s, point by point %f %f %s" % [c, p, at_once.hs[j], at_once.ws[j], at_once.cols[j], by_point.hs[i], by_point.ws[i], by_point.cols[i]])
				WorldGen.reset()
				return
			grew += int(at_once.ws[j] > 0.0)
	check_eq(at_once.read, by_point.read, "heights read at once and point by point")
	check(grew > 300, "grass grows on %d of the points compared" % grew)
	WorldGen.reset()


func test_beach_colour_is_the_palettes() -> void:
	# Marram on the beach is coloured from the dune weight growth() already read (`beach_colour`),
	# not by asking Palette.ground_at to look the biome and dunes up again: the same colour, bit
	# for bit, on every point round two landings where it grows. A change to the beach's colour in
	# Palette that this copy misses fails here.
	var worlds := [[1126, WorldGen.ISLAND_HILLS], [1126, WorldGen.ISLAND_FINDS], [7, WorldGen.ISLAND_FINDS]]
	var compared := 0
	for wv in worlds:
		WorldGen.configure(wv[0], 3000.0, wv[1])
		var at := WorldGen.spawn_point()
		for c in Grass.cells_near(at).slice(0, 60):
			for q in (Grass.STEPS + 1) * (Grass.STEPS + 1):
				var x := float(c.x * Grass.STEPS + q % (Grass.STEPS + 1)) * Grass.GRID
				var z := float(c.y * Grass.STEPS + q / (Grass.STEPS + 1)) * Grass.GRID
				var h := Terrain.height(x, z)
				for slope in [0.0, 0.12]:
					var w := Grass.growth(x, z, h, slope)
					if w <= 0.0 or Grass._dune < 0.0:
						continue
					compared += 1
					var want := Palette.ground_at(x, z, h, slope, 0.0)
					var got := Grass.beach_colour(h, Grass._dune)
					if got != want:
						check(false, "v%d %d (%.0f, %.0f): %s, Palette says %s" % [wv[1], wv[0], x, z, got, want])
						WorldGen.reset()
						return
	check(compared > 1000, "marram points compared (%d)" % compared)
	# Anywhere but an island's beach growth() leaves no dune weight behind.
	WorldGen.reset()
	check(Grass.growth(3.0, -2.0, Terrain.height(3.0, -2.0), 0.0) > 0.0, "Ashgrove's meadow grows")
	check_eq(Grass._dune, -1.0, "and reads no dunes")


## The lattice points under the tries of cell `c` ranked under `cap` (all of them, or with
## `clump` only those whose keep roll the clump's share could pass), the same rolls as tufts_on.
func _corners_of_tufts_that_could_stand(c: Vector2i, cap: float, clump := true) -> Dictionary:
	var out := {}
	Grass._ensure_patch()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, int(WorldGen.config().seed) + Grass.SEED_OFFSET))
	var n := Grass.STEPS + 1
	for t in int(Grass.DENSITY * Grass.CELL * Grass.CELL):
		var fx := rng.randf() * Grass.CELL
		var fz := rng.randf() * Grass.CELL
		rng.randf() # rot
		var keep := rng.randf()
		rng.randf() # size
		rng.randf() # tone
		var rank := rng.randf()
		if rank >= cap:
			continue
		var share := clampf(0.55 + Grass._patch.get_noise_2d(c.x * Grass.CELL + fx, c.y * Grass.CELL + fz) * 0.9, 0.0, 1.0)
		if clump and keep >= share + Grass.CLUMP_MARGIN:
			continue
		var i0 := mini(int(fx / Grass.GRID), n - 2)
		var j0 := mini(int(fz / Grass.GRID), n - 2)
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			out[Vector2i(c.x * Grass.STEPS + i0, c.y * Grass.STEPS + j0) + d] = true
	return out


## Whether `ground` worked out the growth at lattice point `q` (not just its height).
func _filled(ground: Grass.Ground, q: Vector2i) -> bool:
	var cell := Grass.Ground.cell_of(q)
	if not ground._slot.has(cell):
		return false
	var o: int = ground._slot[cell]
	return not is_nan(ground.ws[o + (q.y - cell.y * Grass.STEPS) * Grass.STEPS + (q.x - cell.x * Grass.STEPS)])


## Every cell in range of `at`, at the cap the field builds it with there and at full: the
## same buffer from one shared ground as from the frozen copy.
func _check_same(label: String, at: Vector3) -> void:
	var ground := Grass.Ground.new()
	var differ := 0
	var first := ""
	var tufts := 0
	var cells: Array[Vector2i] = Grass.cells_near(at)
	for c in cells:
		for cap in [Grass.tier_cap(Grass.cell_distance(c, at)), 1.0]:
			var want := _old_tufts(c.x, c.y, _old_samples(c.x, c.y), 1.0, cap)
			var got := Grass.tufts_on(c.x, c.y, ground, 1.0, cap)
			tufts += want.size() / Grass.FLOATS
			if got != want:
				differ += 1
				if first == "":
					first = "(cell %s cap %.2f: %d floats, was %d)" % [c, cap, got.size(), want.size()]
	check(tufts > 1000, "%s: grass to compare (%d tufts)" % [label, tufts])
	check_eq(differ, 0, "%s: every cell's tufts as before %s" % [label, first])


# ---------------------------------------------------------------------------------------
# Frozen copy of Grass.samples() and Grass.tufts() before the shared ground (2026-12-16).

## The ground under one cell, sampled once per Grass.GRID metres: heights (with a one-sample border,
## for normals), how much grass grows and its colour. The slow half of `cell()`, so a cell that
## is rebuilt with a higher cap as you walk toward it reuses it.
func _old_samples(cx: int, cz: int) -> Dictionary:
	var n := int(ceil(Grass.CELL / Grass.GRID)) + 1
	var x0 := cx * Grass.CELL
	var z0 := cz * Grass.CELL
	# Terrain.height and the palette are too slow to call for every tuft.
	var hs := PackedFloat32Array()
	hs.resize((n + 2) * (n + 2))
	for j in n + 2:
		for i in n + 2:
			hs[j * (n + 2) + i] = Terrain.height(x0 + (i - 1) * Grass.GRID, z0 + (j - 1) * Grass.GRID)
	var grow := PackedFloat32Array()
	grow.resize(n * n)
	var cols := PackedColorArray()
	cols.resize(n * n)
	var any := false
	for j in n:
		for i in n:
			var k := (j + 1) * (n + 2) + (i + 1)
			var h := hs[k]
			var nrm := Vector3(hs[k - 1] - hs[k + 1], 2.0 * Grass.GRID, hs[k - (n + 2)] - hs[k + (n + 2)]).normalized()
			var x := x0 + i * Grass.GRID
			var z := z0 + j * Grass.GRID
			var w := Grass.growth(x, z, h, 1.0 - nrm.y)
			var c := Color()
			if w > 0.0:
				c = Palette.ground_at(x, z, h, 1.0 - nrm.y, 0.0)
				if c.r > c.g * 1.12: # worn earth and sand: no turf
					w = 0.0
			grow[j * n + i] = w
			cols[j * n + i] = c
			any = any or w > 0.0
	return {"hs": hs, "grow": grow, "cols": cols, "any": any}


## Places a cell's tufts between its `samples()`.
func _old_tufts(cx: int, cz: int, smp: Dictionary, density: float = 1.0, cap: float = 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if density <= 0.0 or cap <= 0.0 or not smp.any:
		return out
	var n := int(ceil(Grass.CELL / Grass.GRID)) + 1
	var x0 := cx * Grass.CELL
	var z0 := cz * Grass.CELL
	var hs: PackedFloat32Array = smp.hs
	var grow: PackedFloat32Array = smp.grow
	var cols: PackedColorArray = smp.cols
	Grass._ensure_patch()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cx, cz, int(WorldGen.config().seed) + Grass.SEED_OFFSET))
	var tries := int(Grass.DENSITY * Grass.CELL * Grass.CELL * density)
	for t in tries:
		var fx := rng.randf() * Grass.CELL
		var fz := rng.randf() * Grass.CELL
		var rot := rng.randf() * TAU
		var keep := rng.randf()
		var s := rng.randf_range(0.75, 1.15)
		var tone := rng.randf()
		var rank := rng.randf()
		if rank >= cap:
			continue
		var gx := fx / Grass.GRID
		var gz := fz / Grass.GRID
		var i0 := mini(int(gx), n - 2)
		var j0 := mini(int(gz), n - 2)
		var u := gx - i0
		var v := gz - j0
		var w := lerpf(lerpf(grow[j0 * n + i0], grow[j0 * n + i0 + 1], u), lerpf(grow[(j0 + 1) * n + i0], grow[(j0 + 1) * n + i0 + 1], u), v)
		if w <= 0.0:
			continue
		var x := x0 + fx
		var z := z0 + fz
		var p := Grass._patch.get_noise_2d(x, z) # meadows in clumps: thick patches, thin gaps
		w *= clampf(0.55 + p * 0.9, 0.0, 1.0)
		if keep >= w:
			continue
		var r := (j0 + 1) * (n + 2) + (i0 + 1)
		var y := lerpf(lerpf(hs[r], hs[r + 1], u), lerpf(hs[r + n + 2], hs[r + n + 3], u), v)
		var c: Color = cols[(j0 + int(v + 0.5)) * n + i0 + int(u + 0.5)]
		if c == Color():
			c = cols[j0 * n + i0]
		# Blades read a little lighter and yellower than the ground they grow from, or the turf
		# disappears into it; some tufts are straw.
		c = c.lightened(0.04 + 0.06 * tone).lerp(Palette.DRY_GRASS, 0.15 + 0.3 * tone * tone)
		var lin := c.srgb_to_linear()
		var tall := s * lerpf(0.8, 1.35, clampf(0.5 + p, 0.0, 1.0))
		var b := Basis(Vector3.UP, rot).scaled(Vector3(s, tall, s))
		out.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, y - 0.03, b.x.z, b.y.z, b.z.z, z,
			lin.r, lin.g, lin.b, 1.0, rank, 0.0, 0.0, 0.0])
	return out
