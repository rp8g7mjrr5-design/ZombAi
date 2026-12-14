extends TestCase
## The terrain around you on landing builds faster (Basics 3, "the rest of the draw in about a
## second"): TerrainMesh.chunk_arrays reads each corner's position and baked light from one
## packed array instead of making a small Array for every corner of every triangle. Not one
## vertex, normal or colour may move: this holds it to a frozen copy of the old build on the
## live island (v3), the next one (v4) and Ashgrove. Puts the world back to Ashgrove.


func _same(got: Array, want: Array, where: String) -> void:
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
		check(got[slot] == want[slot], "%s: array %d is bit for bit the old build" % [where, slot])
	for slot in Mesh.ARRAY_MAX:
		check_eq(got[slot] == null, want[slot] == null, "%s: array %d is there exactly when it was" % [where, slot])


func test_same_ground_as_before_on_the_islands() -> void:
	for g in [WorldGen.ISLAND_HILLS, WorldGen.ISLAND_FINDS]:
		WorldGen.configure(1126, 3000.0, g)
		var sp := WorldGen.spawn_point()
		# The chunk you land on, one by the beach, one inland and one out at sea.
		for k in [Vector2(sp.x - 32.0, sp.z - 32.0), Vector2(sp.x + 64.0, sp.z - 128.0), Vector2(-64.0, 0.0), Vector2(1400.0, 1400.0)]:
			_same(TerrainMesh.chunk_arrays(k.x, k.y), _old_chunk_arrays(k.x, k.y), "v%d at %s" % [g, k])
	WorldGen.reset()


func test_same_ground_as_before_on_ashgrove() -> void:
	WorldGen.reset()
	for k in [Vector2(-32.0, -32.0), Vector2(-256.0, 192.0)]:
		_same(TerrainMesh.chunk_arrays(k.x, k.y), _old_chunk_arrays(k.x, k.y), "Ashgrove at %s" % k)
	# Any chunk size still works (the map's coarse previews ask for other sizes).
	_same(TerrainMesh.chunk_arrays(10.0, -20.0, 5, 2.0), _old_chunk_arrays(10.0, -20.0, 5, 2.0), "a 5-cell chunk")


func test_chunks_built_together_share_their_edges_and_the_same_ground() -> void:
	for g in [WorldGen.ISLAND_HILLS, WorldGen.ISLAND_FINDS]:
		WorldGen.configure(1126, 3000.0, g)
		var t := TerrainStream.make()
		var shared := {}
		var asked := 0
		var cells: Array = t.cells_within(WorldGen.spawn_point(), TerrainStream.NEAR)
		for c in cells:
			var k := t.corner(c)
			var got := TerrainMesh.chunk_arrays(k.x, k.y, TerrainMesh.CHUNK_CELLS, TerrainMesh.CELL, shared, c * TerrainMesh.CHUNK_CELLS)
			_same(got, TerrainMesh.chunk_arrays(k.x, k.y), "v%d chunk %s, shared" % [g, c])
			asked += 21 * 21
		check(shared.size() < asked * 0.8, "v%d: neighbours share heights (%d worked out for %d asked)" % [g, shared.size(), asked])
		check_eq(t.built().size(), cells.size(), "v%d: make still builds every chunk near you" % g)
		expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
		t.free()
	WorldGen.reset()


func test_the_chunks_near_you_build_quicker() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var sp := WorldGen.spawn_point()
	var corners: Array = []
	for j in 3:
		for i in 3:
			corners.append(Vector2(sp.x - 96.0 + i * 64.0, sp.z - 96.0 + j * 64.0))
	TerrainMesh.chunk_arrays(sp.x, sp.z) # the island's tables, built once
	var best_old := INF
	var best_new := INF
	for rep in 2:
		var t0 := Time.get_ticks_usec()
		for k in corners:
			_old_chunk_arrays(k.x, k.y)
		best_old = minf(best_old, Time.get_ticks_usec() - t0)
		t0 = Time.get_ticks_usec()
		var shared := {}
		for k in corners:
			TerrainMesh.chunk_arrays(k.x, k.y, TerrainMesh.CHUNK_CELLS, TerrainMesh.CELL, shared, Vector2i(roundi((k.x + 1500.0) / TerrainMesh.CELL), roundi((k.y + 1500.0) / TerrainMesh.CELL)))
		best_new = minf(best_new, Time.get_ticks_usec() - t0)
	print("    terrain chunks near spawn: old %.1f ms, now %.1f ms" % [best_old / 1000.0, best_new / 1000.0])
	check(best_new < best_old, "nine chunks built together are quicker than the old way (%.1f vs %.1f ms)" % [best_new / 1000.0, best_old / 1000.0])
	WorldGen.reset()


# --- The old build, frozen (TerrainMesh.chunk_arrays and _tri before this change) ---

static func _old_chunk_arrays(x0: float, z0: float, cells: int = 16, cell: float = 4.0) -> Array:
	var m := TerrainMesh.AO_REACH
	var side := cells + 1 + 2 * m
	var hg := PackedFloat32Array()
	hg.resize(side * side)
	for gz in side:
		for gx in side:
			hg[gz * side + gx] = Terrain.height(x0 + (gx - m) * cell, z0 + (gz - m) * cell)
	var ao := PackedFloat32Array()
	ao.resize((cells + 1) * (cells + 1))
	for iz in cells + 1:
		for ix in cells + 1:
			var c := (iz + m) * side + ix + m
			var around := (hg[c - m] + hg[c + m] + hg[c - m * side] + hg[c + m * side]) * 0.25
			ao[iz * (cells + 1) + ix] = TerrainMesh.ao_factor(around - hg[c])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vp := func(ix: int, iz: int) -> Array:
		return [Vector3(x0 + ix * cell, hg[(iz + m) * side + ix + m], z0 + iz * cell), ao[iz * (cells + 1) + ix]]
	for iz in cells:
		for ix in cells:
			var a: Array = vp.call(ix, iz)
			var b: Array = vp.call(ix + 1, iz)
			var c: Array = vp.call(ix, iz + 1)
			var d: Array = vp.call(ix + 1, iz + 1)
			# Alternate the diagonal so the faceting doesn't look like a grid.
			if (ix + iz) % 2 == 0:
				_old_tri(st, a, b, c)
				_old_tri(st, b, d, c)
			else:
				_old_tri(st, a, d, c)
				_old_tri(st, a, b, d)
	st.generate_normals()
	return st.commit_to_arrays()


static func _old_tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var pa: Vector3 = a[0]
	var pb: Vector3 = b[0]
	var pc: Vector3 = c[0]
	var n := (pb - pa).cross(pc - pa).normalized()
	var slope := 1.0 - absf(n.y)
	var center := (pa + pb + pc) / 3.0
	var j := (fposmod(sin(center.x * 12.9898 + center.z * 78.233) * 43758.5453, 1.0) - 0.5) * 0.08
	var base := Palette.ground_at(center.x, center.z, center.y, slope, j).srgb_to_linear() # palette is sRGB; vertex colours are linear
	for v in [a, b, c]:
		var k: float = v[1]
		st.set_color(Color(base.r * k, base.g * k, base.b * k, 1.0))
		st.add_vertex(v[0])


## The terrain's material: the shared Emberlight "solid" (rim kept low, so flat ground seen
