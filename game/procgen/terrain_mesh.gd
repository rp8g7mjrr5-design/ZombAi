class_name TerrainMesh
## Builds the flat-shaded, vertex-coloured terrain from the shared Terrain height field.

const CELL := 4.0 ## metres per grid cell
const CHUNK_CELLS := 16 ## cells per chunk side (64 m chunks)


const AO_REACH := 2 ## grid cells (8 m) to each side that decide whether a vertex sits in a hollow
const AO_DARK := 0.06 ## darkening per metre a vertex sits below its surroundings
const AO_MAX := 0.32 ## deepest baked shadow in a hollow
const AO_LIGHT_MAX := 0.06 ## ridges and knolls catch a little more light


## Builds one chunk whose minimum corner is at world (x0, z0). Flat-shaded (one ground colour
## per triangle) with ambient occlusion baked into each vertex, so hollows and valley floors
## sit darker and ridges lighter, and every face carries a gentle gradient (Emberlight).
static func build_chunk(x0: float, z0: float, cells: int = CHUNK_CELLS, cell: float = CELL) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, chunk_arrays(x0, z0, cells, cell))
	return mesh


## build_chunk's surface as plain arrays (Mesh.ARRAY_*), no RenderingServer involved, so a
## background thread can work them out (TerrainStream) and the main thread only wraps them.
##
## `shared` (optional) lets chunks built together share the ground heights along their edges:
## a Dictionary of grid point (Vector2i, in cells from the world's corner) to height, read and
## filled here, with `at` the grid point of this chunk's corner. Neighbouring chunks ask for
## the same heights at the same spots (whole metres), so the ground comes out bit for bit the
## same whether a height was worked out here or by the chunk next door.
static func chunk_arrays(x0: float, z0: float, cells: int = CHUNK_CELLS, cell: float = CELL, shared: Variant = null, at := Vector2i.ZERO) -> Array:
	var m := AO_REACH
	var side := cells + 1 + 2 * m
	var hg := PackedFloat32Array()
	hg.resize(side * side)
	if shared is Dictionary:
		var known: Dictionary = shared
		for gz in side:
			for gx in side:
				var key := Vector2i(at.x + gx - m, at.y + gz - m)
				var h: Variant = known.get(key)
				if h == null:
					h = Terrain.height(x0 + (gx - m) * cell, z0 + (gz - m) * cell)
					known[key] = h
				hg[gz * side + gx] = h
	else:
		for gz in side:
			for gx in side:
				hg[gz * side + gx] = Terrain.height(x0 + (gx - m) * cell, z0 + (gz - m) * cell)
	var ao := PackedFloat32Array()
	ao.resize((cells + 1) * (cells + 1))
	for iz in cells + 1:
		for ix in cells + 1:
			var c := (iz + m) * side + ix + m
			var around := (hg[c - m] + hg[c + m] + hg[c - m * side] + hg[c + m * side]) * 0.25
			ao[iz * (cells + 1) + ix] = ao_factor(around - hg[c])
	# Every corner's position and baked light once, then each triangle reads them by index: the
	# same vertices, colours and order as before (test_client_terrain_build holds it to the old
	# build bit for bit), without a small Array made for every corner of every triangle.
	var row := cells + 1
	var pos := PackedVector3Array()
	pos.resize(row * row)
	for iz in row:
		for ix in row:
			pos[iz * row + ix] = Vector3(x0 + ix * cell, hg[(iz + m) * side + ix + m], z0 + iz * cell)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in cells:
		for ix in cells:
			var a := iz * row + ix
			var b := a + 1
			var c := a + row
			var d := c + 1
			# Alternate the diagonal so the faceting doesn't look like a grid.
			if (ix + iz) % 2 == 0:
				_tri_at(st, pos, ao, a, b, c)
				_tri_at(st, pos, ao, b, d, c)
			else:
				_tri_at(st, pos, ao, a, d, c)
				_tri_at(st, pos, ao, a, b, d)
	st.generate_normals()
	return st.commit_to_arrays()


## Baked light at a vertex that sits `depth` metres below the average of its surroundings
## (negative on a ridge): 1.0 is untouched, lower is darker.
static func ao_factor(depth: float) -> float:
	if depth >= 0.0:
		return 1.0 - minf(depth * AO_DARK, AO_MAX)
	return 1.0 + minf(-depth * AO_DARK * 0.5, AO_LIGHT_MAX)


static func _p(x: float, z: float) -> Vector3:
	return Vector3(x, Terrain.height(x, z), z)


## One flat-coloured triangle from corners `ia`, `ib`, `ic` of `pos` (with their baked light in
## `ao`): the ground colour at its centre, shaded per corner.
static func _tri_at(st: SurfaceTool, pos: PackedVector3Array, ao: PackedFloat32Array, ia: int, ib: int, ic: int) -> void:
	var pa := pos[ia]
	var pb := pos[ib]
	var pc := pos[ic]
	var n := (pb - pa).cross(pc - pa).normalized()
	var slope := 1.0 - absf(n.y)
	var center := (pa + pb + pc) / 3.0
	var j := (fposmod(sin(center.x * 12.9898 + center.z * 78.233) * 43758.5453, 1.0) - 0.5) * 0.08
	var base := Palette.ground_at(center.x, center.z, center.y, slope, j).srgb_to_linear() # palette is sRGB; vertex colours are linear
	var k := ao[ia]
	st.set_color(Color(base.r * k, base.g * k, base.b * k, 1.0))
	st.add_vertex(pa)
	k = ao[ib]
	st.set_color(Color(base.r * k, base.g * k, base.b * k, 1.0))
	st.add_vertex(pb)
	k = ao[ic]
	st.set_color(Color(base.r * k, base.g * k, base.b * k, 1.0))
	st.add_vertex(pc)


## The terrain's material: the shared Emberlight "solid" (rim kept low, so flat ground seen
## at a grazing angle doesn't light up like a silhouette).
static func material() -> ShaderMaterial:
	var m := Emberlight.material("solid", "terrain")
	m.set_shader_parameter("rim_strength", 0.05)
	m.set_shader_parameter("texel_size", 0.4) # the ground is big: coarser texels, like a tiled low-res ground texture
	m.set_shader_parameter("texel_grain", 0.07)
	Emberlight.paint_material(m, "ground") # grass clumps, earth and pebbles underfoot
	return m
