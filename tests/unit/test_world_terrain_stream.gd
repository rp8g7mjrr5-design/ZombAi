extends TestCase
## World stream: the terrain in chunks around the camera (TerrainStream), so a 3 km island
## opens at once. A small world is still built whole; a big one starts with the chunks near
## you and streams the rest on a thread, nearest first, without changing a single height.


func _verts(arrays: Array) -> PackedVector3Array:
	return arrays[Mesh.ARRAY_VERTEX]


func test_ashgrove_is_built_whole_as_before() -> void:
	WorldGen.reset()
	var t := TerrainStream.make()
	check(not t.streaming, "a 512 m world isn't streamed")
	check_eq(t.get_child_count(), 64, "every chunk, up front")
	check_eq(t.name, &"Terrain")
	check_eq((t.get_child(0) as Node).get_meta("chunk"), Vector2i(0, 0), "the first chunk is the north-west one, as before")
	check_eq((t.get_child(63) as Node).get_meta("chunk"), Vector2i(7, 7), "and the last the south-east one")
	expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
	t.free()


func test_an_island_starts_near_you_and_streams_the_rest() -> void:
	WorldGen.configure(4, 3000.0, WorldGen.ISLAND)
	var sp := WorldGen.spawn_point()
	var t0 := Time.get_ticks_msec()
	var t := TerrainStream.make()
	t.keep_arrays = true
	var ms := Time.get_ticks_msec() - t0
	check(t.streaming, "a 3 km island is streamed")
	var start := t.get_child_count()
	check(start > 4 and start < 40, "only the chunks near spawn up front (%d)" % start)
	check(ms < 3000, "the start is quick (%d ms)" % ms)
	var here := Vector2i(int((sp.x + 1500.0) / TerrainStream.SPAN), int((sp.z + 1500.0) / TerrainStream.SPAN))
	check(t.is_built(here), "the chunk you stand on is there before the first frame")
	# The thread builds the rest, nearest first, and the heights match a direct build.
	t.rethink(sp)
	var deadline := Time.get_ticks_msec() + 120000
	while t.busy() and Time.get_ticks_msec() < deadline:
		t.take_finished(64)
		OS.delay_msec(5)
	t.take_finished(100000)
	var want := t.cells_within(sp, TerrainStream.RANGE)
	var missing := 0
	for c in want:
		if not t.is_built(c):
			missing += 1
	check_eq(missing, 0, "every chunk within range got built")
	check(t.built().size() < 47 * 47, "but not the whole island (%d of %d)" % [t.built().size(), 47 * 47])
	var c: Vector2i = want[want.size() - 1]
	var mi := t.chunk_node(c)
	check(mi != null and mi.has_meta("arrays"), "the farthest chunk was streamed")
	if mi != null and mi.has_meta("arrays"):
		var direct := TerrainMesh.chunk_arrays(t.corner(c).x, t.corner(c).y)
		check(_verts(mi.get_meta("arrays")) == _verts(direct), "a streamed chunk is the same ground as a direct build")
	# Walk to the far side: the old chunks go, the new ones come.
	var far := Vector3(-sp.x, 0.0, -sp.z)
	t.rethink(far)
	t.take_finished(100000)
	check(not t.is_built(here), "chunks far behind you are dropped")
	deadline = Time.get_ticks_msec() + 120000
	while t.busy() and Time.get_ticks_msec() < deadline:
		t.take_finished(64)
		OS.delay_msec(5)
	t.take_finished(100000)
	var there: Vector2i = t.cells_within(far, 40.0)[0]
	check(t.is_built(there), "and the ground ahead of you is built")
	t.finish()
	expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
	t.free()
	WorldGen.reset()


## Everything a set of surface arrays draws, one triangle per entry, in an order of its own.
func _triangles(list: Array) -> Array:
	var out := []
	for a in list:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in range(0, v.size(), 3):
			out.append([v[i], v[i + 1], v[i + 2], n[i], n[i + 1], n[i + 2], c[i], c[i + 1], c[i + 2]])
	out.sort()
	return out


func test_whole_blocks_are_drawn_as_one_piece() -> void:
	WorldGen.configure(4, 1500.0, WorldGen.ISLAND)
	var t := TerrainStream.make(Vector3.ZERO)
	t.keep_arrays = true
	var before := t.built()
	var was := t.get_child_count()
	check_eq(was, before.size(), "one piece a chunk until they are joined")
	var b := Vector2i.ZERO
	for c in before: # a block whose chunks all stand
		if t.block_cells(c / TerrainStream.BLOCK).all(func(m: Vector2i) -> bool: return t.is_built(m)):
			b = c / TerrainStream.BLOCK
			break
	var cells := t.block_cells(b)
	check_eq(cells.size(), TerrainStream.BLOCK * TerrainStream.BLOCK, "a whole block stands at the start")
	check_eq(t.join_blocks(1), 1, "no more are joined at once than asked for")
	var joined := t.join_blocks(1000) + 1
	check(joined > 1, "the rest of the whole blocks follow (%d)" % joined)
	check_eq(t.join_blocks(1000), 0, "and each only once")
	check(t.built() == before, "every chunk still counts as built")
	var mi := t.chunk_node(cells[0])
	var apart := []
	for c in cells:
		check(t.is_joined(c) and t.chunk_node(c) == mi, "chunk %s is drawn by its block" % c)
		apart.append(TerrainMesh.chunk_arrays(t.corner(c).x, t.corner(c).y))
	check(_triangles([mi.get_meta("arrays")]) == _triangles(apart), "the very same triangles, shading and colours")
	var shown := 0
	for n in t.get_children():
		if (n as Node3D).visible and not n.is_queued_for_deletion():
			shown += 1
	check_eq(shown, before.size() - joined * (TerrainStream.BLOCK * TerrainStream.BLOCK - 1), "no ground is drawn twice")
	# Walking off: a block goes only once all of it is far, and then whole.
	var mid := t._centre(cells[0])
	var away := Vector2(1.0, 0.0) if t._centre(cells[1]).x > mid.x else Vector2(-1.0, 0.0)
	var at := mid - away * (TerrainStream.DROP + 1.0) # the near column just inside DROP + 1, the far one past it
	at += away * 2.0
	t.rethink(Vector3(at.x, 0.0, at.y))
	check(cells.all(func(m: Vector2i) -> bool: return t.is_built(m)), "a block half out of range stays whole")
	at -= away * 200.0
	t.rethink(Vector3(at.x, 0.0, at.y))
	check(not cells.any(func(m: Vector2i) -> bool: return t.is_built(m)), "and goes whole once it is all far")
	check(mi.is_queued_for_deletion(), "its piece freed")
	t.finish()
	expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
	t.free()
	WorldGen.reset()


func test_blocks_reach_the_worlds_far_edge() -> void:
	WorldGen.configure(4, 3000.0, WorldGen.ISLAND)
	var t := TerrainStream.new()
	t.streaming = true
	t._half = WorldGen.half_size()
	t._n = 47 # odd: the last row and column of blocks are a chunk short
	var corner := Vector2i(46, 46)
	check_eq(t.block_cells(corner / TerrainStream.BLOCK).size(), 1, "the far corner's block is the one chunk the world has there")
	t._add_built(corner, {})
	check_eq(t.join_blocks(10), 1, "and it is whole with just that")
	check(t.is_joined(corner), "so it is joined like any other")
	expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
	t.free()
	WorldGen.reset()


func test_ashgrove_is_not_joined() -> void:
	WorldGen.reset()
	var t := TerrainStream.make()
	check_eq(t.join_blocks(1000), 0, "a world built whole keeps its 64 m pieces")
	expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
	t.free()


func test_cells_within_is_nearest_first() -> void:
	WorldGen.configure(4, 1500.0, WorldGen.ISLAND)
	var t := TerrainStream.make(Vector3(0, 0, 0))
	var cells := t.cells_within(Vector3(100, 0, -50), 300.0)
	var last := -1.0
	var ok := true
	for c in cells:
		var d := (t.corner(c) + Vector2(32, 32)).distance_to(Vector2(100, -50))
		if d < last - 0.001:
			ok = false
		last = d
	check(ok and cells.size() > 50, "nearest first (%d cells)" % cells.size())
	expect_error("Parameter \"m\" is null") # freeing meshes on the headless dummy renderer
	t.free()
	WorldGen.reset()
