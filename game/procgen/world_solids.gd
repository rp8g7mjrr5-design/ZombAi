class_name WorldSolids
## Camera clearance shapes for everything decorative in the world: the scatter forest's ash,
## pine and rocks (`Props.scatter`), the lake-shore birches and mossy boulders (`Flora`), the
## Spawn Meadow lanterns (`Lamps`), the workbench (`Workbench`), and the landmarks you walk
## into: every ruin's walls, timbers, roof, well, cart and loot (`RuinKit`) and every beach
## landmark's hull, ribs, pier, shack and bones (`BeachProps`). Resource nodes have their
## own hand-made columns (`NodeProps.solid_columns`); these are worked out from the very parts
## and meshes the world draws, so the camera and the meshes can never drift apart.
##
## Each solid is a Dictionary that `NodeProps.inside_solid` (and so the client's
## `ActionCamera.inside_prop` / `clear_arm`) understands as-is:
##   {kind: "deco", source: "ash"|"pine"|"rock"|"birch"|"boulder"|"lantern"|"workbench"|"ruin"|"beach",
##    pos: Vector3 (base), reach: float (furthest column edge from pos, in x/z),
##    columns: Array of [radius, y_from, y_to, offset_x, offset_z]}
## Heights are metres above `pos.y`; offsets are world x/z metres from `pos`. A point is inside
## when it is inside any one column, so the union of columns holds every vertex of every part
## (a unit test checks every vertex). Wildflowers, reeds and lily pads have none
## (`FloraParts.is_solid`): stems and pads you walk through are not worth a camera bump, and the
## camera already keeps clear of the ground.
##
## Landmark parts are long walls, beams, roofs and hulls, so a column around a whole part
## would be a fat invisible pillar beside every wall. Instead each part is cut into cells about
## CELL_SIZE across along its own axes, one column per cell holding that cell's corners
## (`box_columns`): a 5 m wall becomes a row of thin columns that hug it.
##
## Usage (client): `WorldSolids.near(pos, radius)` next to `ResourceNodes.near(pos, radius)`, and
## `near_placed` for the workbenches players set down (they come and go, so they're kept apart).

const KIND := "deco"
const CELL := 16.0 ## grid cell for near(): about the camera's reach, so a query reads a few cells
const CELL_SIZE := 0.8 ## metres: a landmark part is cut into cells about this long per axis
const MAX_SPLIT := 16 ## cells per axis at most (a 13 m keel: 16 cells of 0.8 m)
const MIN_PART := 0.3 ## metres: landmark parts smaller than this every way (a rope, a boot) get none

static var _all: Array = [] ## every solid; null where a packed list (set_packed) hasn't made it yet
static var _built_for: Dictionary = {} ## the WorldGen config `_all` was built for
static var _grid: Dictionary = {} ## cell -> indices into `_all`, in order (or, from set_packed, the cell's number in grid_at)
static var _grid_at := PackedInt32Array() ## set_packed's grid_at: where each cell's run starts in _grid_ids
static var _grid_ids := PackedInt32Array() ## set_packed's grid_ids
static var _pos := PackedVector3Array() ## each solid's pos, so near() makes only the solids it finds
static var _reach := PackedFloat64Array() ## and its reach
static var _max_reach := 0.0
static var _packed: Dictionary = {} ## the packed list set_packed took (kept to write back as is), else {}
static var _unmade := 0 ## nulls left in `_all`
static var _verts: Dictionary = {} # mesh instance id -> PackedVector3Array (unique vertices)
static var _profiles: Dictionary = {} # mesh instance id -> [r_xz, y_min, y_max]
static var _boxes: Dictionary = {} # mesh instance id -> AABB of its vertices
static var _bench_key := "" ## Benches.placed as text, when _bench_solids was built for it
static var _bench_solids: Array = []


## Every decorative solid, built once (deterministic: the same world on every machine).
static func all() -> Array:
	if _all.is_empty() or _built_for != WorldGen.config():
		_build()
	if _unmade > 0:
		for i in _all.size():
			if _all[i] == null:
				_all[i] = _make(i)
		_unmade = 0
	return _all


## Solids whose columns come within `radius` of `pos` in x/z (height is ignored, like
## `ResourceNodes.near`).
static func near(pos: Vector3, radius: float) -> Array:
	if _all.is_empty() or _built_for != WorldGen.config():
		_build()
	var out: Array = []
	var reach := radius + _max_reach
	var c0 := _cell(pos.x - reach, pos.z - reach)
	var c1 := _cell(pos.x + reach, pos.z + reach)
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var cell: Variant = _grid.get(Vector2i(cx, cz))
			if cell == null:
				continue
			# A packed list's cell (set_packed) is its number: its run of grid_ids.
			var ids: Variant = _grid_ids.slice(_grid_at[cell], _grid_at[cell + 1]) if cell is int else cell
			for i in ids:
				var at := _pos[i]
				var d := Vector2(at.x - pos.x, at.z - pos.z).length()
				if d <= radius + _reach[i]:
					out.append(_solid(i))
	return out


## The placed workbenches' solids (placed_bench_solids) within `radius` of `pos`, like near().
static func near_placed(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for s in placed_bench_solids():
		var d := Vector2(s.pos.x - pos.x, s.pos.z - pos.z).length()
		if d <= radius + s.reach:
			out.append(s)
	return out


## Builds the solids if they aren't built for the world in force yet, without making a packed
## list's solids into Dictionaries the way all() does (the draw's last step, WorldBuilder.build).
static func ensure() -> void:
	if not is_built():
		_build()


## True when all() is already built for the world in force (from the roll or the island cache).
static func is_built() -> bool:
	return not _all.is_empty() and _built_for == WorldGen.config()


## Takes a list all() built before for the world in force now (WorldCache keeps it with the
## island, so a landing skips the 0.3 s build): the same solids, filed in the same grid.
static func set_all(solids: Array) -> void:
	_clear()
	_built_for = WorldGen.config()
	for s in solids:
		_add(s)


## The solids as flat packed arrays, what the island file keeps (WorldCache). An Array of
## 25,000 Dictionaries was the slowest piece of the file to read back (about 65 ms of a 3 km v4
## island's landing, then 37 ms more filing them in the grid); these read in about a
## millisecond, the grid comes with them, and a solid is only made a Dictionary when the camera
## first comes near it (near) or someone asks for every one (all).
##   {n, kinds, kind, sources, source, pos, reach, col_at, cols, grid_keys, grid_at, grid_ids, max_reach}
## kinds/sources: the distinct names, kind/source: each solid's index into them; col_at: where
## each solid's columns start in cols (five floats a column, n + 1 entries); grid_*: the cells
## near() reads, their x/z pairs and where each cell's solid indices start in grid_ids.
static func packed() -> Dictionary:
	if not _packed.is_empty() and _built_for == WorldGen.config():
		return _packed
	var list := all()
	var kinds := PackedStringArray()
	var sources := PackedStringArray()
	var kind := PackedInt32Array()
	var source := PackedInt32Array()
	var pos := PackedVector3Array()
	var reach := PackedFloat64Array()
	var col_at := PackedInt32Array([0])
	var cols := PackedFloat64Array()
	var ncols := 0
	for s in list:
		var k := kinds.find(str(s.kind))
		if k < 0:
			kinds.append(str(s.kind))
			k = kinds.size() - 1
		kind.append(k)
		var src := sources.find(str(s.source))
		if src < 0:
			sources.append(str(s.source))
			src = sources.size() - 1
		source.append(src)
		pos.append(s.pos)
		reach.append(s.reach)
		for c in s.columns:
			for j in 5:
				cols.append(c[j])
			ncols += 1
		col_at.append(ncols)
	var grid_keys := PackedInt32Array()
	var grid_at := PackedInt32Array([0])
	var grid_ids := PackedInt32Array()
	for cell in _grid:
		grid_keys.append(cell.x)
		grid_keys.append(cell.y)
		grid_ids.append_array(PackedInt32Array(_grid[cell]))
		grid_at.append(grid_ids.size())
	return {"n": list.size(), "kinds": kinds, "kind": kind, "sources": sources, "source": source,
		"pos": pos, "reach": reach, "col_at": col_at, "cols": cols, "grid_keys": grid_keys,
		"grid_at": grid_at, "grid_ids": grid_ids, "max_reach": _max_reach}


## Takes a packed list (packed) built before for the world in force now. False, and nothing
## changed, unless it is whole: every array there, of its type and the lengths that fit.
static func set_packed(p: Variant) -> bool:
	if not _fits(p):
		return false
	_clear()
	_built_for = WorldGen.config()
	_packed = p
	var n: int = p.n
	_all.resize(n) # nulls: each made on first ask (_solid)
	_unmade = n
	_pos = p.pos
	_reach = p.reach
	_max_reach = p.max_reach
	# Each cell keeps only its number: near() reads its run of grid_ids straight from the packed
	# list, so no Array is cut a cell (about 6 ms of a 3 km v4 island's landing, 7,000 cells).
	_grid_at = p.grid_at
	_grid_ids = p.grid_ids
	var keys: PackedInt32Array = p.grid_keys
	for c in _grid_at.size() - 1:
		_grid[Vector2i(keys[c * 2], keys[c * 2 + 1])] = c
	return true


static func _fits(p: Variant) -> bool:
	if not p is Dictionary:
		return false
	var types := {"n": TYPE_INT, "kinds": TYPE_PACKED_STRING_ARRAY, "kind": TYPE_PACKED_INT32_ARRAY,
		"sources": TYPE_PACKED_STRING_ARRAY, "source": TYPE_PACKED_INT32_ARRAY, "pos": TYPE_PACKED_VECTOR3_ARRAY,
		"reach": TYPE_PACKED_FLOAT64_ARRAY, "col_at": TYPE_PACKED_INT32_ARRAY, "cols": TYPE_PACKED_FLOAT64_ARRAY,
		"grid_keys": TYPE_PACKED_INT32_ARRAY, "grid_at": TYPE_PACKED_INT32_ARRAY, "grid_ids": TYPE_PACKED_INT32_ARRAY,
		"max_reach": TYPE_FLOAT}
	for k in types:
		if typeof(p.get(k)) != types[k]:
			return false
	var n: int = p.n
	if n <= 0 or p.kind.size() != n or p.source.size() != n or p.pos.size() != n or p.reach.size() != n:
		return false
	var col_at: PackedInt32Array = p.col_at
	if col_at.size() != n + 1 or col_at[0] != 0 or col_at[n] * 5 != p.cols.size():
		return false
	# Read through typed locals, and the index ranges by their lowest and highest (a sorted copy,
	# sorted in the engine): the same checks as one loop reading `p` a solid, in about a fifth
	# of the time (that loop was about 14 ms of a 3 km v4 island's landing).
	if not _ascending(col_at) or not _within(p.kind, p.kinds.size()) or not _within(p.source, p.sources.size()):
		return false
	var at: PackedInt32Array = p.grid_at
	if at.size() < 1 or p.grid_keys.size() != (at.size() - 1) * 2 or at[0] != 0 or at[at.size() - 1] != p.grid_ids.size():
		return false
	return _ascending(at) and _within(p.grid_ids, n)


## True when no entry of `a` is smaller than the one before it.
static func _ascending(a: PackedInt32Array) -> bool:
	var last := a[0] if not a.is_empty() else 0
	for v in a:
		if v < last:
			return false
		last = v
	return true


## True when every entry of `a` is in [0, `count`) (an empty `a` is).
static func _within(a: PackedInt32Array, count: int) -> bool:
	if a.is_empty():
		return true
	var s := a.duplicate()
	s.sort()
	return s[0] >= 0 and s[s.size() - 1] < count


## Solid `i` of `_all`, made from the packed list the first time it is asked for.
static func _solid(i: int) -> Dictionary:
	var s: Variant = _all[i]
	if s == null:
		s = _make(i)
		_all[i] = s
		_unmade -= 1
	return s


static func _make(i: int) -> Dictionary:
	var cols: PackedFloat64Array = _packed.cols
	var columns: Array = []
	for c in range(_packed.col_at[i], _packed.col_at[i + 1]):
		columns.append([cols[c * 5], cols[c * 5 + 1], cols[c * 5 + 2], cols[c * 5 + 3], cols[c * 5 + 4]])
	return {"kind": _packed.kinds[_packed.kind[i]], "source": _packed.sources[_packed.source[i]],
		"pos": _pos[i], "reach": _reach[i], "columns": columns}


## Forgets the built solids (tests), so the next all() builds them again.
static func reset() -> void:
	_clear()
	_built_for = {}


static func _clear() -> void:
	_all = []
	_grid = {}
	_grid_at = PackedInt32Array()
	_grid_ids = PackedInt32Array()
	_pos = PackedVector3Array()
	_reach = PackedFloat64Array()
	_max_reach = 0.0
	_packed = {}
	_unmade = 0


## The solids of every workbench players set down (Benches.placed, which the client keeps from
## s2c_benches), from the very parts `PlacedBenches` draws, so the camera never ends up inside
## your own camp's furniture. Rebuilt only when the list changes (a few benches at most).
static func placed_bench_solids() -> Array:
	var key := str(Benches.placed)
	if key != _bench_key:
		_bench_key = key
		_bench_solids = []
		var meshes := Workbench._meshes()
		for b in Benches.placed:
			var spot := {"pos": b.pos, "rot": float(b.rot)}
			_bench_solids.append(solid_of("workbench", b.pos, Workbench.parts(spot), meshes))
	return _bench_solids


## True if `p` is inside `solid` (one of all()), or within `margin` of it.
static func inside(p: Vector3, solid: Dictionary, margin: float = 0.0) -> bool:
	var base: Vector3 = solid.pos
	var bx := p.x - base.x
	var bz := p.z - base.z
	var far: float = solid.reach + margin
	if bx * bx + bz * bz > far * far:
		return false
	var h := p.y - base.y
	for c in solid.columns:
		if h < c[1] - margin or h > c[2] + margin:
			continue
		var dx: float = bx - c[3]
		var dz: float = bz - c[4]
		var r: float = c[0] + margin
		if dx * dx + dz * dz <= r * r:
			return true
	return false


## One solid from a list of parts ({layer, xform}) drawn with `meshes` ({layer: Mesh}), based
## at `base`: one column per part, around that part's own centre, holding all its vertices.
static func solid_of(source: String, base: Vector3, parts: Array, meshes: Dictionary) -> Dictionary:
	var columns: Array = []
	var reach := 0.0
	for p in parts:
		var col := _column(p.xform, meshes[p.layer], base)
		columns.append(col)
		reach = maxf(reach, Vector2(col[3], col[4]).length() + col[0])
	return {"kind": KIND, "source": source, "pos": base, "reach": reach, "columns": columns}


static func _column(xf: Transform3D, mesh: Mesh, base: Vector3) -> Array:
	var c := xf.origin
	var b := xf.basis
	var r := 0.0
	var y0 := INF
	var y1 := -INF
	var hx := Vector2(b.x.x, b.x.z)
	var hz := Vector2(b.z.x, b.z.z)
	var upright := is_zero_approx(b.x.y) and is_zero_approx(b.z.y) and is_zero_approx(b.y.x) and is_zero_approx(b.y.z)
	# Round in plan (the same horizontal scale both ways, axes square): a squashed rock is not,
	# its stretched axes skew under the turn, so it takes the vertex path below.
	var round_plan := is_equal_approx(hx.length(), hz.length()) and absf(hx.dot(hz)) < 0.0001 * hx.length_squared() + 1e-9
	if upright and round_plan:
		# Upright and round in plan (turned about Y, scaled evenly across): the mesh's own
		# profile, scaled. Exact for the widest vertex.
		var prof := _profile(mesh)
		r = prof[0] * hx.length()
		var sy := b.y.y
		y0 = c.y + minf(prof[1] * sy, prof[2] * sy)
		y1 = c.y + maxf(prof[1] * sy, prof[2] * sy)
	else:
		# Tilted or squashed (a leaning birch, a lantern arm, a rock): every vertex.
		for v in _unique_verts(mesh):
			var w := xf * v
			r = maxf(r, Vector2(w.x - c.x, w.z - c.z).length())
			y0 = minf(y0, w.y)
			y1 = maxf(y1, w.y)
	return [r, y0 - base.y, y1 - base.y, c.x - base.x, c.z - base.z]


static func _profile(mesh: Mesh) -> Array:
	var key := mesh.get_instance_id()
	if not _profiles.has(key):
		var r := 0.0
		var y0 := INF
		var y1 := -INF
		for v in _unique_verts(mesh):
			r = maxf(r, Vector2(v.x, v.z).length())
			y0 = minf(y0, v.y)
			y1 = maxf(y1, v.y)
		_profiles[key] = [r, y0, y1]
	return _profiles[key]


static func _unique_verts(mesh: Mesh) -> PackedVector3Array:
	var key := mesh.get_instance_id()
	if not _verts.has(key):
		var seen := {}
		var out := PackedVector3Array()
		for s in mesh.get_surface_count():
			for v in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var k := Vector3i(roundi(v.x * 10000.0), roundi(v.y * 10000.0), roundi(v.z * 10000.0))
				if not seen.has(k):
					seen[k] = true
					out.append(v)
		_verts[key] = out
	return _verts[key]


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


static func _add(s: Dictionary) -> void:
	_all.append(s)
	_pos.append(s.pos)
	_reach.append(s.reach)
	_max_reach = maxf(_max_reach, s.reach)
	var k := _cell(s.pos.x, s.pos.z)
	if not _grid.has(k):
		_grid[k] = []
	_grid[k].append(_all.size() - 1)


static func _build() -> void:
	_clear()
	_built_for = WorldGen.config()
	var scatter_meshes := WorldBuilder.scatter_meshes()
	var items := Props.scatter()
	var per_item := WorldBuilder.scatter_parts(items)
	for i in items.size():
		_add(solid_of(items[i].kind, items[i].pos, per_item[i], scatter_meshes))
	var flora_meshes := Flora._meshes()
	for spot in FloraParts.spots():
		if not FloraParts.is_solid(spot.kind):
			continue
		_add(solid_of(spot.kind, spot.pos, FloraParts.parts(spot), flora_meshes))
	var lamp_meshes := Lamps._meshes()
	for lamp in Lamps.positions():
		_add(solid_of("lantern", lamp.pos, Lamps.parts(lamp), lamp_meshes))
	var bench := Workbench.spot()
	_add(solid_of("workbench", bench.pos, Workbench.parts(bench), Workbench._meshes()))
	for s in landmark_solids():
		_add(s)


## The solids of every ruin set piece and beach landmark on the map (none on Ashgrove), one
## per part big enough to matter, each cut into cells (see box_columns). Pure and cheap: it
## reads the same parts RuinKit and BeachProps draw, not the rest of the world.
static func landmark_solids() -> Array:
	var out: Array = []
	var ruin_meshes := RuinKit._meshes()
	for r in Ruins.all():
		if not RuinLayout.has_plan(str(r.kind)):
			continue
		for part in RuinKit.parts(r):
			if str(part.name) in RuinKit.FLAT_PARTS:
				continue # lying flat on the ground: nothing for the camera to keep out of
			if part.has("spin"):
				continue # a windmill's sails turn: a still solid where they once were would lie
			var s := part_solid("ruin", part.xform, ruin_meshes[part.layer])
			if not s.is_empty():
				out.append(s)
	for br in WorldGen.bridges(): # v4: parapets and walls; the deck is flat
		for part in RuinKit.bridge_parts(br):
			if str(part.name) in RuinKit.FLAT_PARTS:
				continue
			var s := part_solid("ruin", part.xform, ruin_meshes[part.layer])
			if not s.is_empty():
				out.append(s)
	var beach_meshes := BeachProps.meshes()
	for b in BeachGen.all():
		for lm in b.landmarks:
			for part in BeachProps.landmark_parts(lm, b):
				var s := part_solid("beach", part.xform, beach_meshes[part.layer])
				if not s.is_empty():
					out.append(s)
	return out


## One landmark part's solid: its mesh's bounding box under `xf`, cut into cells. Based at the
## part's lowest point under its centre. {} for a part under MIN_PART every way.
static func part_solid(source: String, xf: Transform3D, mesh: Mesh) -> Dictionary:
	var box := _bounds(mesh)
	var ax := xf.basis.x * box.size.x
	var ay := xf.basis.y * box.size.y
	var az := xf.basis.z * box.size.z
	if maxf(ax.length(), maxf(ay.length(), az.length())) < MIN_PART:
		return {}
	var origin := xf * box.position # the box corner every axis runs from
	var lowest := INF
	for i in 8:
		var c := origin + ax * float(i & 1) + ay * float((i >> 1) & 1) + az * float((i >> 2) & 1)
		lowest = minf(lowest, c.y)
	var mid := origin + (ax + ay + az) * 0.5
	var base := Vector3(mid.x, lowest, mid.z)
	var columns := box_columns(origin, ax, ay, az, base)
	var reach := 0.0
	for col in columns:
		reach = maxf(reach, Vector2(col[3], col[4]).length() + col[0])
	return {"kind": KIND, "source": source, "pos": base, "reach": reach, "columns": columns}


## Columns for the box with corner `origin` and edges `ax`, `ay`, `az` (world space), cut along
## each edge into cells about CELL_SIZE long in plan (an edge that stands upright is not cut:
## a column already has its own height). Each column holds its cell's eight corners, so the
## columns together hold the whole box. Relative to `base`, as in solid_of.
static func box_columns(origin: Vector3, ax: Vector3, ay: Vector3, az: Vector3, base: Vector3) -> Array:
	var n0 := clampi(ceili(Vector2(ax.x, ax.z).length() / CELL_SIZE - 0.001), 1, MAX_SPLIT)
	var n1 := clampi(ceili(Vector2(ay.x, ay.z).length() / CELL_SIZE - 0.001), 1, MAX_SPLIT)
	var n2 := clampi(ceili(Vector2(az.x, az.z).length() / CELL_SIZE - 0.001), 1, MAX_SPLIT)
	# The same sums as one loop over a cell's eight corners (`lo + dx * (c & 1) + dy * .. + dz * ..`),
	# written out: a term times 0 adds nothing, so corner c is `lo` plus its set edges in the same
	# order, and every column comes out the same to the bit (test_world_solid_columns). A landing
	# makes about 50,000 of these (every ruin's walls), so the loop's calls were most of its cost.
	var dx := ax / n0
	var dy := ay / n1
	var dz := az / n2
	var half := (dx + dy + dz) * 0.5
	var by := base.y
	var out: Array = []
	out.resize(n0 * n1 * n2)
	var at := 0
	for i in n0:
		var li := origin + ax * (float(i) / n0)
		for j in n1:
			var lij := li + ay * (float(j) / n1)
			for k in n2:
				var lo := lij + az * (float(k) / n2)
				var centre := lo + half
				var p1 := lo + dx
				var p2 := lo + dy
				var p3 := p1 + dy
				var p4 := lo + dz
				var p5 := p1 + dz
				var p6 := p2 + dz
				var p7 := p3 + dz
				var cx := centre.x
				var cz := centre.z
				var r := maxf(maxf(maxf(Vector2(lo.x - cx, lo.z - cz).length(), Vector2(p1.x - cx, p1.z - cz).length()),
						maxf(Vector2(p2.x - cx, p2.z - cz).length(), Vector2(p3.x - cx, p3.z - cz).length())),
						maxf(maxf(Vector2(p4.x - cx, p4.z - cz).length(), Vector2(p5.x - cx, p5.z - cz).length()),
						maxf(Vector2(p6.x - cx, p6.z - cz).length(), Vector2(p7.x - cx, p7.z - cz).length())))
				var y0 := minf(minf(minf(lo.y, p1.y), minf(p2.y, p3.y)), minf(minf(p4.y, p5.y), minf(p6.y, p7.y)))
				var y1 := maxf(maxf(maxf(lo.y, p1.y), maxf(p2.y, p3.y)), maxf(maxf(p4.y, p5.y), maxf(p6.y, p7.y)))
				out[at] = [r, y0 - by, y1 - by, cx - base.x, cz - base.z]
				at += 1
	return out


## The bounding box of a mesh's vertices (cached per mesh).
static func _bounds(mesh: Mesh) -> AABB:
	var key := mesh.get_instance_id()
	if not _boxes.has(key):
		var vs := _unique_verts(mesh)
		var box := AABB(vs[0], Vector3.ZERO)
		for v in vs:
			box = box.expand(v)
		_boxes[key] = box
	return _boxes[key]
