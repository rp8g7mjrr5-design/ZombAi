extends TestCase
## World stream, basics 3 (fast to load): the landmarks' camera columns, cheaper. A first landing
## on a big island cuts every ruin wall, beam and hull into about 50,000 thin columns
## (`WorldSolids.box_columns`), and the old loop over each cell's eight corners was mostly
## GDScript calls. The corners are now written out. Not one column may move by a bit: this holds
## box_columns to a frozen copy of the old one on every landmark part of two islands and on
## random boxes (turned, tipped, flat, upright, tiny and long), and asks it to be quicker.
## Puts the world back to Ashgrove.

const CONFIGS := [[1126, 3000.0, WorldGen.ISLAND_FINDS], [5, 2000.0, WorldGen.ISLAND_HILLS]]


func test_same_columns_on_every_landmark_part() -> void:
	for cfg in CONFIGS:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var label := "seed %d v%d" % [cfg[0], cfg[2]]
		var boxes := _landmark_boxes()
		check(boxes.size() > 2000, "%s: the island has landmark parts to cut (%d)" % [label, boxes.size()])
		var differ := 0
		var cols := 0
		var first := ""
		for b in boxes:
			var want := _frozen_box_columns(b[0], b[1], b[2], b[3], b[4])
			var got := WorldSolids.box_columns(b[0], b[1], b[2], b[3], b[4])
			cols += want.size()
			if var_to_bytes(got) != var_to_bytes(want):
				differ += 1
				if first == "":
					first = "%s not %s" % [str(got), str(want)]
		check(cols > 5000, "%s: many columns compared (%d)" % [label, cols])
		check_eq(differ, 0, "%s: every landmark part's columns are bit-for-bit the old ones %s" % [label, first])
	WorldGen.reset()


func test_same_columns_on_random_boxes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2112
	var differ := 0
	var first := ""
	for n in 3000:
		var basis := Basis.from_euler(Vector3(rng.randf_range(-PI, PI), rng.randf_range(-PI, PI), rng.randf_range(-PI, PI)))
		if n % 3 == 0:
			basis = Basis(Vector3.UP, rng.randf_range(-PI, PI)) # upright, turned
		elif n % 7 == 0:
			basis = Basis.IDENTITY
		var size := Vector3(rng.randf_range(0.0, 14.0), rng.randf_range(0.0, 6.0), rng.randf_range(0.0, 3.0))
		if n % 11 == 0:
			size.y = 0.0 # flat
		var origin := Vector3(rng.randf_range(-1500.0, 1500.0), rng.randf_range(-5.0, 60.0), rng.randf_range(-1500.0, 1500.0))
		var ax := basis.x * size.x
		var ay := basis.y * size.y
		var az := basis.z * size.z
		var base := origin + Vector3(rng.randf_range(-2.0, 2.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-2.0, 2.0))
		var want := _frozen_box_columns(origin, ax, ay, az, base)
		var got := WorldSolids.box_columns(origin, ax, ay, az, base)
		if var_to_bytes(got) != var_to_bytes(want):
			differ += 1
			if first == "":
				first = "%s not %s" % [str(got), str(want)]
	check_eq(differ, 0, "random boxes: columns bit-for-bit the old ones %s" % first)


func test_quicker_than_the_old_loop() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var boxes := _landmark_boxes()
	var best_old := INF
	var best_new := INF
	for round in 2:
		var t := Time.get_ticks_usec()
		for b in boxes:
			_frozen_box_columns(b[0], b[1], b[2], b[3], b[4])
		best_old = minf(best_old, Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
		for b in boxes:
			WorldSolids.box_columns(b[0], b[1], b[2], b[3], b[4])
		best_new = minf(best_new, Time.get_ticks_usec() - t)
	# Measured about 2x here; asked only for a clear gain, so a busy CI box doesn't flake it.
	check(best_new < best_old * 0.85, "box_columns is quicker (%.0f ms, the old loop %.0f ms)" % [best_new / 1000.0, best_old / 1000.0])
	WorldGen.reset()


## The very boxes part_solid cuts on the current world: [origin, ax, ay, az, base] for each
## ruin, bridge and beach landmark part big enough to get a solid.
func _landmark_boxes() -> Array:
	var out: Array = []
	var ruin_meshes := RuinKit._meshes()
	for r in Ruins.all():
		if not RuinLayout.has_plan(str(r.kind)):
			continue
		for part in RuinKit.parts(r):
			if str(part.name) in RuinKit.FLAT_PARTS or part.has("spin"):
				continue
			_add_box(out, part.xform, ruin_meshes[part.layer])
	for br in WorldGen.bridges():
		for part in RuinKit.bridge_parts(br):
			if not str(part.name) in RuinKit.FLAT_PARTS:
				_add_box(out, part.xform, ruin_meshes[part.layer])
	var beach_meshes := BeachProps.meshes()
	for b in BeachGen.all():
		for lm in b.landmarks:
			for part in BeachProps.landmark_parts(lm, b):
				_add_box(out, part.xform, beach_meshes[part.layer])
	return out


## part_solid's own preamble.
func _add_box(out: Array, xf: Transform3D, mesh: Mesh) -> void:
	var box := WorldSolids._bounds(mesh)
	var ax := xf.basis.x * box.size.x
	var ay := xf.basis.y * box.size.y
	var az := xf.basis.z * box.size.z
	if maxf(ax.length(), maxf(ay.length(), az.length())) < WorldSolids.MIN_PART:
		return
	var origin := xf * box.position
	var lowest := INF
	for i in 8:
		var c := origin + ax * float(i & 1) + ay * float((i >> 1) & 1) + az * float((i >> 2) & 1)
		lowest = minf(lowest, c.y)
	var mid := origin + (ax + ay + az) * 0.5
	out.append([origin, ax, ay, az, Vector3(mid.x, lowest, mid.z)])


## WorldSolids.box_columns as it was before 2026-12-20, frozen.
func _frozen_box_columns(origin: Vector3, ax: Vector3, ay: Vector3, az: Vector3, base: Vector3) -> Array:
	var edges := [ax, ay, az]
	var n: Array[int] = []
	for e in edges:
		var flat := Vector2((e as Vector3).x, (e as Vector3).z).length()
		n.append(clampi(ceili(flat / WorldSolids.CELL_SIZE - 0.001), 1, WorldSolids.MAX_SPLIT))
	var out: Array = []
	for i in n[0]:
		for j in n[1]:
			for k in n[2]:
				var lo := origin + ax * (float(i) / n[0]) + ay * (float(j) / n[1]) + az * (float(k) / n[2])
				var dx := ax / n[0]
				var dy := ay / n[1]
				var dz := az / n[2]
				var centre := lo + (dx + dy + dz) * 0.5
				var r := 0.0
				var y0 := INF
				var y1 := -INF
				for c in 8:
					var w := lo + dx * float(c & 1) + dy * float((c >> 1) & 1) + dz * float((c >> 2) & 1)
					r = maxf(r, Vector2(w.x - centre.x, w.z - centre.z).length())
					y0 = minf(y0, w.y)
					y1 = maxf(y1, w.y)
				out.append([r, y0 - base.y, y1 - base.y, centre.x - base.x, centre.z - base.z])
	return out
