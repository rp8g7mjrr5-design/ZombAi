class_name Grass
## Grass tufts near the camera (owner direction 2026-11-24, the test-camp look in the game:
## "whole world first", after the painted surfaces). Crossed cards of alpha-cut blades,
## coloured from the ground under them, swaying a little in the wind.
##
## Only near the camera: the frame budget (art bible section 7) has no room for a whole world
## of grass, and from far away the painted ground texture already reads as turf. The ground
## is cut into CELL x CELL metre cells; each cell's tufts come from a pure, deterministic
## `cell()` (same world, same tufts, on every machine and every visit), and all the cells in
## range share one MultiMesh, so grass is one draw call.
##
## No edge, no pop-in (owner, 2026-11-28: "I don't like how I can see the grass loading in").
## Every tuft carries a rank (0..1, its INSTANCE_CUSTOM.x). Out to FULL metres every tuft stands;
## from there to RANGE the share that stands, `visible_fraction(d)`, falls smoothly to none, and
## the shader grows a tuft out of the ground as that share passes its rank. So the meadow thins
## into the painted turf over 40 metres instead of ending in a wall, and walking toward grass
## thickens it a tuft at a time. A far cell holds only the tufts that could stand there (`cap`,
## in TIERS), and is rebuilt with more as it comes nearer, before any of them could show. The
## grass centre eases after the camera instead of jumping when you turn, so new cells always
## arrive at the thin far edge. Blade mipmaps keep their alpha (`blade_image`), or far tufts
## would fade to nothing in the mip chain.
##
## Client only: WorldBuilder adds it; the server and the bots never build art. Nothing about
## grass is saved, so changing it never touches player data. The Graphics setting thins it
## (the client's `Quality.flora_density()`, read by path like Flora, because the server export
## leaves `client/` out).

const SEED_OFFSET := 509
const CELL := 8.0 ## metres per cell side
const GRID := 1.0 ## metres between ground samples inside a cell (height, colour, where grass grows)
const FULL := 12.0 ## metres from the grass centre within which every tuft stands
const RANGE := 52.0 ## metres from the grass centre where the last tufts stand
const AHEAD := 8.0 ## metres the grass centre sits ahead of the camera, so the range covers what you see
const CENTER_RATE := 1.5 ## 1/s: how fast the centre eases after the camera (turning never jumps it)
const THIN := 2.0 ## how fast the meadow thins past FULL: the share standing is (1 - smoothstep)^THIN
const GROW := 0.1 ## share of the rank over which one tuft grows out of the ground (no pop)
const FAR_SCALE := 0.5 ## far tufts stand this much bigger, so the thinner far meadow still reads
## Rank caps a cell can be built with, smallest first: a cell holds the tufts ranked under its cap.
const TIERS: Array[float] = [0.02, 0.04, 0.07, 0.1, 0.14, 0.19, 0.26, 0.34, 0.44, 0.56, 0.7, 0.85, 1.0]
const TIER_MARGIN := 2.0 ## metres nearer than a cell's closest point its tier is chosen for
const DENSITY := 5.0 ## tufts per square metre on open meadow at full Graphics
const BUILD_MS := 1.5 ## milliseconds a frame may spend building cells once the first fill is done (one at least)
const WATER_CLEAR := 1.0 ## metres above the water before grass grows (shores stay silt)
const MAX_SLOPE := 0.45 ## 1 - normal.y: steeper ground is rock and earth
const ROAD_CLEAR := 1.0 ## metres beyond a kingdom road's edge
const ROAD_THIN := 2.5 ## metres past ROAD_CLEAR the trodden verge's grass grows back to full over
const TUFT_W := 0.55
const TUFT_H := 0.5
const FLOATS := 20 ## per instance in the MultiMesh buffer: 12 transform + 4 colour + 4 custom (rank)

const QUALITY_SCRIPT := "res://client/quality.gd"
const QUALITY_POLL := 0.5

## How much grass each ground kind grows, 0..1 (ground under a kingdom's biomes; Ashgrove uses heights).
const DUNE_DENSITY := 0.8 ## at the back of an island's beach
const BIOME_DENSITY := {"farmland": 1.0, "moor": 0.8, "forest": 0.45, "stone_hills": 0.35, "pine_hills": 0.3, "marsh": 0.95}

static var _mesh: ArrayMesh
static var _material: ShaderMaterial
static var _patch: FastNoiseLite


## The tufts of one cell, as a MultiMesh buffer (FLOATS per tuft: a 3x4 transform, a linear
## colour, then the tuft's rank and three zeros). Pure: depends only on the world, the cell,
## `density` (0..1, Graphics) and `cap` (keep only tufts ranked under it; the same tufts in the
## same order as with a higher cap, minus the rest).
static func cell(cx: int, cz: int, density: float = 1.0, cap: float = 1.0) -> PackedFloat32Array:
	return tufts_on(cx, cz, Ground.new(), density, cap)


## Lattice points per cell side (CELL / GRID, a whole number): cell (cx, cz)'s ground runs
## from lattice point (cx * STEPS, cz * STEPS) to ((cx + 1) * STEPS, (cz + 1) * STEPS).
const STEPS := int(CELL / GRID)
const WHOLE_CAP := 0.3 ## a cell built with a cap this big or bigger looks its whole ground up at once
## How far past the clump's own share a tuft's keep roll must be before it is turned down
## unread. growth() is at most 1, so the clump's share is the most a tuft can get; the margin
## only keeps 32-bit rounding in the ground's lerp from ever changing a tuft.
const CLUMP_MARGIN := 1.0e-5


## The ground under the grass on one GRID-metre lattice that every cell shares, read lazily:
## a point's height, and its growth and colour (with its normal from the four heights beside
## it), are worked out the first time a tuft asks for them, then kept. The same numbers
## each cell's own 11 x 11 samples gave before (32-bit, as they were kept), point for point,
## but neighbouring cells no longer read their shared edges twice, and a far cell, which keeps
## only the few tufts ranked under its small cap (TIERS), reads the ground under those few
## instead of all of it. About a fifth off the grass's first fill on a landing, which runs in the
## island's first frame (builder note 2026-12-16; `test_world_grass_ground` holds the old way
## as a frozen copy and checks every tuft against it). The field (`_Field`) keeps one, and
## forgets a far cell's ground with the cell.
class Ground:
	extends RefCounted
	const PER := Grass.STEPS * Grass.STEPS ## lattice points a cell owns (its west and north edges, not its east and south)
	# Each known cell owns a slot of PER entries in each array; NAN = not read yet.
	var hs := PackedFloat32Array() ## heights
	var ws := PackedFloat32Array() ## how much grass grows, 0..1
	var cols := PackedColorArray() ## the ground's colours
	var _slot := {} ## Vector2i cell -> its slot's first index
	var _free: Array[int] = [] ## slots of forgotten cells, reused first
	var read := 0 ## lattice points whose height was read (tests and timing)

	static func cell_of(p: Vector2i) -> Vector2i:
		return Vector2i((p.x - posmod(p.x, Grass.STEPS)) / Grass.STEPS, (p.y - posmod(p.y, Grass.STEPS)) / Grass.STEPS)

	## Where cell `c`'s slot starts in the arrays (it gets one the first time).
	func _slot_of(c: Vector2i) -> int:
		var o: int = _slot.get(c, -1)
		if o < 0:
			if _free.is_empty():
				o = hs.size()
				hs.resize(o + PER)
				ws.resize(o + PER)
				cols.resize(o + PER)
			else:
				o = _free.pop_back()
			for i in PER:
				hs[o + i] = NAN
				ws[o + i] = NAN
			_slot[c] = o
		return o

	## Where point `p` lives in the arrays (its cell gets a slot the first time).
	func _at(p: Vector2i) -> int:
		var c := cell_of(p)
		return _slot_of(c) + (p.y - c.y * Grass.STEPS) * Grass.STEPS + (p.x - c.x * Grass.STEPS)

	func height(p: Vector2i) -> float:
		return _height_at(_at(p), p)

	## The height of `p`, which lives at index `i`, read the first time.
	func _height_at(i: int, p: Vector2i) -> float:
		if is_nan(hs[i]):
			hs[i] = Terrain.height(p.x * Grass.GRID, p.y * Grass.GRID)
			read += 1
		return hs[i]

	## The index of `p` in `hs`, `ws` and `cols`, with its height, growth and colour read.
	## The colour is Color() where nothing grows by `growth()`, and the
	## ground's colour where it does (kept even when the colour test then says worn earth or sand).
	func filled(p: Vector2i) -> int:
		var i := _at(p)
		if not is_nan(ws[i]):
			return i
		var h := _height_at(i, p)
		if h < Terrain.water_level() + Grass.WATER_CLEAR:
			# Under the water or on the wet shore: `growth()` says none whatever the slope, so
			# the four heights beside it (only its normal needs them) aren't read for it.
			ws[i] = 0.0
			cols[i] = Color()
			return i
		var lx := posmod(p.x, Grass.STEPS)
		var ly := posmod(p.y, Grass.STEPS)
		var o := i - ly * Grass.STEPS - lx # this cell's slot
		# The four heights beside it: straight from this cell's slot when they are in it.
		var west := _near(o, lx - 1, ly, p + Vector2i(-1, 0))
		var east := _near(o, lx + 1, ly, p + Vector2i(1, 0))
		var north := _near(o, lx, ly - 1, p + Vector2i(0, -1))
		var south := _near(o, lx, ly + 1, p + Vector2i(0, 1))
		_grow(i, p, h, west, east, north, south)
		return i

	## Works out the growth and colour of `p` (at index `i`, height `h`) from the four heights
	## beside it, for its normal.
	func _grow(i: int, p: Vector2i, h: float, west: float, east: float, north: float, south: float) -> void:
		var nrm := Vector3(west - east, 2.0 * Grass.GRID, north - south).normalized()
		var x := p.x * Grass.GRID
		var z := p.y * Grass.GRID
		var w := Grass.growth(x, z, h, 1.0 - nrm.y)
		var col := Color()
		if w > 0.0:
			if Grass._dune >= 0.0:
				col = Grass.beach_colour(h, Grass._dune) # marram on the beach: biome and dunes already read
			else:
				col = Palette.ground_at(x, z, h, 1.0 - nrm.y, 0.0)
			if col.r > col.g * 1.12: # worn earth and sand: no turf
				w = 0.0
		ws[i] = w
		cols[i] = col

	## The height at `p`, which is (lx, ly) in the cell whose slot starts at `o` if both are
	## within 0..STEPS-1 (no lookup then), else in a neighbouring cell.
	func _near(o: int, lx: int, ly: int, p: Vector2i) -> float:
		if lx < 0 or ly < 0 or lx >= Grass.STEPS or ly >= Grass.STEPS:
			return height(p)
		return _height_at(o + ly * Grass.STEPS + lx, p)

	## filled() for all (STEPS + 1)^2 points of cell `c` at once, as a near cell needs (nearly
	## every point there is under a tuft): their indices, row by row from the cell's north-west
	## corner. The same numbers as point by point (each point's height, growth and colour
	## depend only on the point), with the cell and its east, south and south-east neighbours'
	## slots looked up once instead of once or twice a point and a neighbour, which was about a
	## fifth of a near cell's fill (builder note 2026-12-16).
	func whole(c: Vector2i) -> PackedInt32Array:
		var s := Grass.STEPS
		var n := s + 1
		var o00 := _slot_of(c)
		var o10 := _slot_of(c + Vector2i(1, 0))
		var o01 := _slot_of(c + Vector2i(0, 1))
		var o11 := _slot_of(c + Vector2i(1, 1))
		# Indices of local points 0..n (one past the cell's far edge, for the normals there),
		# (n + 1) a row; all of them live in those four slots.
		var m := n + 1
		var idx := PackedInt32Array()
		idx.resize(m * m)
		for ly in m:
			for lx in m:
				var o := (o00 if ly < s else o01) if lx < s else (o10 if ly < s else o11)
				idx[ly * m + lx] = o + (ly % s) * s + (lx % s)
		var bx := c.x * s
		var bz := c.y * s
		var wl := Terrain.water_level() + Grass.WATER_CLEAR
		var at := PackedInt32Array()
		at.resize(n * n)
		for ly in n:
			for lx in n:
				var k := ly * m + lx
				var i := idx[k]
				at[ly * n + lx] = i
				if not is_nan(ws[i]):
					continue
				var p := Vector2i(bx + lx, bz + ly)
				var h := _height_at(i, p)
				if h < wl:
					ws[i] = 0.0
					cols[i] = Color()
					continue
				# West and north of the cell's own edge are other cells: looked up as before.
				var west := height(p + Vector2i(-1, 0)) if lx == 0 else _height_at(idx[k - 1], p + Vector2i(-1, 0))
				var north := height(p + Vector2i(0, -1)) if ly == 0 else _height_at(idx[k - m], p + Vector2i(0, -1))
				var east := _height_at(idx[k + 1], p + Vector2i(1, 0))
				var south := _height_at(idx[k + m], p + Vector2i(0, 1))
				_grow(i, p, h, west, east, north, south)
		return at

	## Forgets the ground of every cell `keep` (Callable(Vector2i) -> bool) says no to.
	func forget(keep: Callable) -> void:
		for c in _slot.keys():
			if not keep.call(c):
				_free.append(_slot[c])
				_slot.erase(c)

	## Cells with ground kept.
	func cells() -> int:
		return _slot.size()


## A cell's tufts, standing on `ground` (a shared, lazy `Ground`): only the lattice points the
## kept tufts stand between are read. Pure like `cell()`: the same tufts whatever `ground`
## already holds. The field (`_Field`) builds every cell through it.
static func tufts_on(cx: int, cz: int, ground: Ground, density: float = 1.0, cap: float = 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if density <= 0.0 or cap <= 0.0:
		return out
	var n := STEPS + 1
	var x0 := cx * CELL
	var z0 := cz * CELL
	var base := Vector2i(cx * STEPS, cz * STEPS)
	# This cell's 9 x 9 points: where each lives in `ground`'s arrays, looked up (and the
	# ground there read) the first time a tuft needs it. A cell with a big cap needs nearly
	# all of them, so it looks them all up at once.
	var at: PackedInt32Array
	if cap >= WHOLE_CAP:
		at = ground.whole(Vector2i(cx, cz))
	else:
		at.resize(n * n)
		at.fill(-1)
	_ensure_patch()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cx, cz, int(WorldGen.config().seed) + SEED_OFFSET))
	var tries := int(DENSITY * CELL * CELL * density)
	for t in tries:
		var fx := rng.randf() * CELL
		var fz := rng.randf() * CELL
		var rot := rng.randf() * TAU
		var keep := rng.randf()
		var s := rng.randf_range(0.75, 1.15)
		var tone := rng.randf()
		var rank := rng.randf()
		if rank >= cap:
			continue
		var x := x0 + fx
		var z := z0 + fz
		var p := _patch.get_noise_2d(x, z) # meadows in clumps: thick patches, thin gaps
		var clump := clampf(0.55 + p * 0.9, 0.0, 1.0)
		# The ground grows at most a whole tuft (growth() is 0..1), so a tuft the clump alone
		# turns down is turned down whatever the ground says: don't read the ground for it.
		if keep >= clump + CLUMP_MARGIN:
			continue
		var gx := fx / GRID
		var gz := fz / GRID
		var i0 := mini(int(gx), n - 2)
		var j0 := mini(int(gz), n - 2)
		var u := gx - i0
		var v := gz - j0
		var k := j0 * n + i0
		if at[k] < 0:
			at[k] = ground.filled(base + Vector2i(i0, j0))
		if at[k + 1] < 0:
			at[k + 1] = ground.filled(base + Vector2i(i0 + 1, j0))
		if at[k + n] < 0:
			at[k + n] = ground.filled(base + Vector2i(i0, j0 + 1))
		if at[k + n + 1] < 0:
			at[k + n + 1] = ground.filled(base + Vector2i(i0 + 1, j0 + 1))
		var a00 := at[k]
		var a10 := at[k + 1]
		var a01 := at[k + n]
		var a11 := at[k + n + 1]
		var w := lerpf(lerpf(ground.ws[a00], ground.ws[a10], u), lerpf(ground.ws[a01], ground.ws[a11], u), v)
		if w <= 0.0:
			continue
		w *= clump
		if keep >= w:
			continue
		var y := lerpf(lerpf(ground.hs[a00], ground.hs[a10], u), lerpf(ground.hs[a01], ground.hs[a11], u), v)
		var c: Color = ground.cols[at[k + int(v + 0.5) * n + int(u + 0.5)]]
		if c == Color():
			c = ground.cols[a00]
		# Blades read a little lighter and yellower than the ground they grow from, or the turf
		# disappears into it; some tufts are straw.
		c = c.lightened(0.04 + 0.06 * tone).lerp(Palette.DRY_GRASS, 0.15 + 0.3 * tone * tone)
		var lin := c.srgb_to_linear()
		var tall := s * lerpf(0.8, 1.35, clampf(0.5 + p, 0.0, 1.0))
		var b := Basis(Vector3.UP, rot).scaled(Vector3(s, tall, s))
		out.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, y - 0.03, b.x.z, b.y.z, b.z.z, z,
			lin.r, lin.g, lin.b, 1.0, rank, 0.0, 0.0, 0.0])
	return out


## The share of tufts that stand `d` metres from the grass centre: all of them out to FULL,
## easing to none at RANGE, most of the thinning in the first half (far tufts are fewer but
## stand bigger, FAR_SCALE, so the far meadow still reads as grass for half the tufts). The shader's `visible` is the same curve.
static func visible_fraction(d: float) -> float:
	return pow(1.0 - smoothstep(FULL, RANGE, d), THIN)


## The rank cap a cell needs when its nearest point is `d` metres from the grass centre: the
## smallest tier over what could stand TIER_MARGIN metres nearer, so it is rebuilt before any
## tuft it lacks could show; 0 where nothing could.
static func tier_cap(d: float) -> float:
	var need := visible_fraction(d - TIER_MARGIN)
	if need <= 0.0:
		return 0.0 # nothing stands that far out: the cell stays empty
	for t in TIERS:
		if t >= need:
			return t
	return 1.0


## Distance from a point to the nearest point of a cell, in the ground plane.
static func cell_distance(c: Vector2i, center: Vector3) -> float:
	var px := clampf(center.x, c.x * CELL, (c.x + 1) * CELL)
	var pz := clampf(center.z, c.y * CELL, (c.y + 1) * CELL)
	return Vector2(px - center.x, pz - center.z).length()


## The dune weight (`Palette.dune_weight`) the last growth() read on an island's beach where
## marram grows, or -1 when its answer came from anywhere else. `Ground` colours such a point
## from it (`beach_colour`) instead of asking `Palette.ground_at`, which would look the biome and
## the dune weight up again. Main thread only, like the field.
static var _dune := -1.0


## How much grass grows at a ground point, 0..1 (before the patch noise and the colour test).
static func growth(x: float, z: float, h: float, slope: float) -> float:
	_dune = -1.0
	if h < Terrain.water_level() + WATER_CLEAR or slope > MAX_SLOPE:
		return 0.0
	var steep := 1.0 - smoothstep(MAX_SLOPE * 0.5, MAX_SLOPE, slope)
	if WorldGen.is_kingdom():
		var b := WorldGen.biome_for(x, z, h)
		if b == "shore" and WorldGen.is_island():
			# Marram on the back of the beach, thickening toward the turf (Palette.DUNE_GRASS),
			# but not where a set piece keeps the sand bare (a wreck's scour). The bare check
			# only where a dune would grow (the lower beach has none either way).
			var dw := Palette.dune_weight(x, z, h)
			if dw <= 0.0 or steep <= 0.0 or RuinLayout.is_bare(x, z):
				return 0.0
			_dune = dw
			return DUNE_DENSITY * dw * steep
		if not BIOME_DENSITY.has(b):
			return 0.0
		var road := WorldGen.road_distance(x, z) - WorldGen.ROAD_HALF_WIDTH
		if road < ROAD_CLEAR:
			return 0.0
		if RuinLayout.is_bare(x, z):
			return 0.0 # a town's streets, market place and floors
		# The worn verge: walked on and grazed by every passing beast, the grass by a road comes
		# back thin and then full, so the track's edge is a soft fringe, not a hard wall of tufts.
		var verge := smoothstep(ROAD_CLEAR, ROAD_CLEAR + ROAD_THIN, road)
		return float(BIOME_DENSITY[b]) * steep * verge
	if h > FloraParts.FOREST_MAX:
		return 0.0
	var forest := smoothstep(FloraParts.FOREST_MIN - 1.0, FloraParts.FOREST_MIN + 1.0, h)
	return lerpf(1.0, 0.45, forest) * steep


## `Palette.ground_at(x, z, h, slope, 0.0)` for a point of an island's beach where growth()
## grew marram: what that gives on a "shore" point, read from its height `h` and its dune
## weight `dw` (both already read). The same colour, bit for bit (`test_world_grass_ground`
## holds it to `Palette.ground_at` on every such point round two landings); about a third of a
## beach landing's grass colours, which were half the near cells' work (builder note 2026-12-16).
## Kept here, not in `Palette`, because `palette.gd` is in the island file's key (a change there
## rolls every player's cached island once).
static func beach_colour(h: float, dw: float) -> Color:
	var wl := Terrain.water_level()
	var c := Palette.SAND.lerp(Palette.WET_SAND, 1.0 - smoothstep(wl + 0.15, wl + 0.65, h))
	return c.lerp(Palette.DUNE_GRASS, Palette.DUNE_BACK * dw)


## The cells within RANGE (plus a cell's reach) of a point, nearest first.
static func cells_near(center: Vector3) -> Array[Vector2i]:
	var reach := RANGE + CELL * 0.75
	var c0 := Vector2i(floori(center.x / CELL), floori(center.z / CELL))
	var r := int(ceil(reach / CELL))
	var found: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := c0 + Vector2i(dx, dz)
			var mid := Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)
			var d := mid.distance_to(Vector2(center.x, center.z))
			if d <= reach:
				found.append([d, c])
	found.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array[Vector2i] = []
	for f in found:
		out.append(f[1])
	return out


## The client's `Quality.flora_density()`, or 1.0 without the client code.
static func quality_density() -> float:
	return Flora.quality_density()


## The Grass node WorldBuilder adds.
static func build() -> Node3D:
	var g := _Field.new()
	g.name = "Grass"
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Tufts"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true # x: the tuft's rank
	mm.mesh = mesh()
	mmi.multimesh = mm
	mmi.material_override = material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.ignore_occlusion_culling = true
	# The MultiMesh moves with the camera; a big fixed box keeps Godot from culling it.
	mmi.custom_aabb = AABB(Vector3(-1.0e5, -1.0e3, -1.0e5), Vector3(2.0e5, 2.0e3, 2.0e5))
	g.add_child(mmi)
	g.tufts = mmi
	return g


## One tuft: two crossed cards, UV v = 1 at the root, 0 at the tips. Normals point up, so a
## tuft is lit like the ground it stands on (no dark backfaces when the sun is behind it).
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in 2:
		var a := PI * 0.5 * k + 0.4
		var d := Vector3(cos(a), 0.0, sin(a)) * TUFT_W * 0.5
		var lo0 := -d
		var lo1 := d
		var hi0 := -d + Vector3(0, TUFT_H, 0)
		var hi1 := d + Vector3(0, TUFT_H, 0)
		var u := 0.5 * k # each card shows half of the blade sheet, so the two cards differ
		for q in [[lo0, Vector2(u, 1)], [hi0, Vector2(u, 0)], [hi1, Vector2(u + 0.5, 0)],
				[lo0, Vector2(u, 1)], [hi1, Vector2(u + 0.5, 0)], [lo1, Vector2(u + 0.5, 1)]]:
			st.set_uv(q[1])
			st.add_vertex(q[0])
	_mesh = st.commit()
	return _mesh


## The blade sheet: RGBA, alpha cut. Brightness only (the colour comes from the ground): dark
## roots, lighter tips, about 28 blades of different heights and leans across 64 x 32 texels.
## Its mipmaps keep the blades' coverage (`coverage_mips`): averaged mips thin the alpha below
## the cut, so tufts a few dozen metres out vanished in the mip chain instead of thinning out.
static func blade_image() -> Image:
	var w := 64
	var h := 32
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	# Image.create starts all zero: fully transparent.
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	for b in 28:
		var x0 := rng.randf_range(2.0, w - 3.0)
		var lean := rng.randf_range(-0.45, 0.45)
		var top := rng.randi_range(h / 3, h - 1)
		var tip := rng.randf_range(0.8, 0.95)
		for k in top:
			var t := float(k) / top
			var x := int(x0 + lean * k * (0.6 + 0.4 * t))
			var y := h - 1 - k
			if x < 0 or x >= w:
				continue
			var v := lerpf(0.5, tip, t)
			im.set_pixel(x, y, Color(v, v, v, 1.0))
			if t < 0.45 and x + 1 < w: # blades are two texels wide at the root
				im.set_pixel(x + 1, y, Color(v * 0.85, v * 0.85, v * 0.85, 1.0))
	return coverage_mips(im)


## An RGBA8 image with mipmaps where each smaller level's texel is opaque if any texel under it
## is (its brightness the average of the opaque ones): thin alpha-cut shapes stay solid at a
## distance instead of averaging away below the cut.
static func coverage_mips(base: Image) -> Image:
	var w := base.get_width()
	var h := base.get_height()
	var data := base.get_data()
	var all := PackedByteArray(data)
	var level := data
	while w > 1 or h > 1:
		var nw := maxi(1, w / 2)
		var nh := maxi(1, h / 2)
		var next := PackedByteArray()
		next.resize(nw * nh * 4)
		for y in nh:
			for x in nw:
				var sum := Vector3.ZERO
				var count := 0
				for dy in 2:
					for dx in 2:
						var sx := mini(x * 2 + dx, w - 1)
						var sy := mini(y * 2 + dy, h - 1)
						var o := (sy * w + sx) * 4
						if level[o + 3] > 0:
							sum += Vector3(level[o], level[o + 1], level[o + 2])
							count += 1
				var q := (y * nw + x) * 4
				if count > 0:
					sum /= count
					next[q] = int(sum.x)
					next[q + 1] = int(sum.y)
					next[q + 2] = int(sum.z)
					next[q + 3] = 255
		all.append_array(next)
		level = next
		w = nw
		h = nh
	return Image.create_from_data(base.get_width(), base.get_height(), true, Image.FORMAT_RGBA8, all)


## Grass's own material (one more in the frame, art bible section 7): Emberlight's banded light
## and night drain, plus wind sway, alpha-cut blades and the edge fade.
static func material() -> ShaderMaterial:
	if _material != null:
		return _material
	Emberlight.ensure_globals()
	var sh := Shader.new()
	sh.code = source()
	_material = ShaderMaterial.new()
	_material.shader = sh
	_material.set_shader_parameter("blades", ImageTexture.create_from_image(blade_image()))
	_material.set_shader_parameter("full_end", FULL)
	_material.set_shader_parameter("range_end", RANGE)
	_material.set_shader_parameter("thin", THIN)
	_material.set_shader_parameter("grow_band", GROW)
	_material.set_shader_parameter("far_scale", FAR_SCALE)
	return _material


static func source(srgb_out: bool = Emberlight.srgb_output()) -> String:
	var shade := Palette.SHADE.srgb_to_linear()
	return (Emberlight.compat_define(srgb_out) + SHADER.replace("$COMPAT_GLSL", Emberlight.COMPAT_GLSL)
		.replace("$SHADE", "vec3(%.4f, %.4f, %.4f)" % [shade.r, shade.g, shade.b])
		.replace("$COMPAT_ALBEDO", "%.3f" % Emberlight.COMPAT_ALBEDO))


const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform float ember_night;

uniform sampler2D blades : filter_nearest_mipmap, hint_default_white;
uniform vec3 center = vec3(0.0); // the grass centre (Grass sets it every frame)
uniform float full_end = 12.0;
uniform float range_end = 52.0;
uniform float thin = 2.0;
uniform float grow_band = 0.1;
uniform float far_scale = 0.5;
uniform float sway = 0.07; // metres the tips move in the wind
uniform float shade_strength = 0.30;
uniform float warmth = 0.10;
uniform float night_desat = 0.55;
uniform float night_shade = 1.4;

$COMPAT_GLSL
varying float tip;
varying float distant;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(origin.xz - center.xz);
	// Grass.visible_fraction: the share of tufts that stand here. A tuft grows out of the
	// ground as that share passes its rank, so the meadow thins out with distance, no edge.
	float far = smoothstep(full_end, range_end, d);
	float grow = clamp((pow(1.0 - far, thin) - INSTANCE_CUSTOM.x) / grow_band, 0.0, 1.0);
	VERTEX *= vec3(mix(0.4, 1.0, grow), grow, mix(0.4, 1.0, grow)) * (1.0 + far_scale * far);
	distant = far;
	tip = 1.0 - UV.y;
	float phase = TIME * 1.3 + origin.x * 0.37 + origin.z * 0.23;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + origin.x * 0.05);
	vec3 w = vec3(sin(phase), 0.0, sin(phase * 0.8 + 1.3) * 0.6) * sway * gust * tip * tip;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * w);
	NORMAL = (inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec4 b = texture(blades, UV);
	if (b.a < 0.4) {
		discard;
	}
	// Far blades lose their dark roots and take the ground's own tone, so the thinning meadow
	// melts into the painted turf instead of reading as a dark band.
	ALBEDO = COLOR.rgb * mix(b.r * 1.15, 0.92, distant * 0.8);
	float green = smoothstep(-0.02, 0.10, ALBEDO.g - ALBEDO.r);
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.299, 0.587, 0.114))), ember_night * night_desat * green);
	ROUGHNESS = 1.0;
#ifdef COMPAT_SRGB
	ALBEDO = compat_encode(ALBEDO * $COMPAT_ALBEDO);
#endif
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ramp = smoothstep(-0.08, 0.3, ndl) * 0.5 + smoothstep(0.25, 0.75, ndl) * 0.5;
	float lit = ramp * ATTENUATION;
	vec3 key = LIGHT_COLOR * mix(vec3(1.0), vec3(1.0, 0.86, 0.66), warmth);
	DIFFUSE_LIGHT += key * lit / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		float strength = dot(LIGHT_COLOR, vec3(0.299, 0.587, 0.114));
		DIFFUSE_LIGHT += $SHADE * (1.0 - lit) * (shade_strength + night_shade * ember_night) * strength / PI;
	}
}
"""


static func _ensure_patch() -> void:
	if _patch != null and _patch.seed == int(WorldGen.config().seed) + SEED_OFFSET:
		return
	_patch = FastNoiseLite.new()
	_patch.seed = int(WorldGen.config().seed) + SEED_OFFSET
	_patch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_patch.frequency = 0.07


## The node that follows the camera: eases the grass centre after it, keeps the cells in range
## generated (a couple a frame) at the tier their distance needs, and joins them into the one
## MultiMesh.
class _Field:
	extends Node3D
	var tufts: MultiMeshInstance3D
	var ground := Grass.Ground.new() ## the ground under the cells, read lazily and shared
	var cache := {} ## Vector2i -> PackedFloat32Array, the cell's tufts at its built cap
	var caps := {} ## Vector2i -> float, the cap each cached cell was built with
	var shown: Array[Vector2i] = []
	var dirty := false
	var density := -1.0
	var poll := 0.0
	var filled := false
	var center := Vector3.ZERO
	var has_center := false

	func _process(delta: float) -> void:
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam == null:
			return
		poll -= delta
		if poll <= 0.0 or density < 0.0:
			poll = Grass.QUALITY_POLL
			var d := Grass.quality_density()
			if not is_equal_approx(d, density):
				density = d
				cache.clear()
				caps.clear()
				shown.clear()
				filled = false
		var fwd := -cam.global_transform.basis.z
		var flat := Vector3(fwd.x, 0.0, fwd.z)
		flat = flat.normalized() if flat.length() > 0.01 else Vector3.ZERO
		var target := cam.global_position + flat * Grass.AHEAD
		# Ease after the camera, so turning round slides the centre across instead of jumping it
		# (cells then arrive at the thin far edge); a teleport or a respawn snaps it.
		if not has_center or center.distance_to(target) > Grass.RANGE:
			center = target
			has_center = true
		else:
			center = center.lerp(target, 1.0 - exp(-Grass.CENTER_RATE * delta))
		(tufts.material_override as ShaderMaterial).set_shader_parameter("center", center)
		var want := Grass.cells_near(center)
		var built := 0
		var t0 := Time.get_ticks_usec()
		for c in want:
			var cap := Grass.tier_cap(Grass.cell_distance(c, center))
			if cache.has(c) and caps[c] >= cap:
				continue
			if cap <= 0.0: # out past where anything stands: no need to sample its ground
				cache[c] = PackedFloat32Array()
				caps[c] = 0.0
				continue
			if filled and built > 0 and Time.get_ticks_usec() - t0 > Grass.BUILD_MS * 1000.0:
				break # nearest first: the nearer cells are in, the rest wait a frame
			cache[c] = Grass.tufts_on(c.x, c.y, ground, density, cap)
			caps[c] = cap
			dirty = true
			built += 1
		filled = true
		var ready: Array[Vector2i] = []
		for c in want:
			if cache.has(c):
				ready.append(c)
		ready.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
		if ready == shown and not dirty:
			return
		shown = ready
		dirty = false
		var buf := PackedFloat32Array()
		for c in ready:
			buf.append_array(cache[c])
		# Forget cells well out of range (turning around brings the near ones straight back).
		var forget := Grass.RANGE + Grass.CELL * 2.5
		var here := Vector2(center.x, center.z)
		var near := func(c: Vector2i) -> bool:
			return Vector2((c.x + 0.5) * Grass.CELL, (c.y + 0.5) * Grass.CELL).distance_to(here) <= forget
		for c in cache.keys():
			if not near.call(c):
				cache.erase(c)
				caps.erase(c)
		ground.forget(near)
		var mm := tufts.multimesh
		mm.instance_count = 0
		mm.instance_count = buf.size() / Grass.FLOATS
		if mm.instance_count > 0:
			mm.buffer = buf
