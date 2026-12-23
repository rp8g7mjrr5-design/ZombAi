class_name FloraSpots
## Flora's roll (moved from game/procgen/flora_parts.gd, which still forwards as `FloraParts`):
## where every birch, boulder, flower patch, palm, reed clump and lily bed grows, as pure data.
## Shared because the server needs where every boulder and birch stands: they stop bodies and
## arrows (`MoveSolids.flora_solids`). No art here: what a spot looks like is FloraParts.parts.
## Nothing is saved from flora, so changing it never touches player data.

const SEED_OFFSET := 401
const NODE_CLEARANCE := 3.0 ## same as Props: never stand on a resource node
const SPAWN_CLEAR := 11.0 ## outside the lantern ring (9 m) so the meadow stays open
const TREE_CLEARANCE := 2.2 ## don't grow into a decorative tree or rock
const SHORE_PROBE := 9.0 ## a birch needs open water within this many metres
const FOREST_MIN := 6.0 ## pine-forest heights (matches Props and Palette.ground)
const FOREST_MAX := 13.0
const BIRCHES := 260
const BOULDERS := 150
const FLOWER_PATCHES := 220
## Island palms (owner, 2026-11-27: "Trees shouldn't be on the beach. Palm trees maybe"). The
## coast is walked by bearing from the island's centre, one look every PALM_STEP metres of
## coast; a seeded noise along the coast decides where the groves are, so palms stand in
## loose clumps with long open stretches of bare sand between.
const PALM_STEP := 7.0 ## metres of coast between looks
const PALM_GROVE_NOISE := 0.0 ## coast noise above this is a grove
const PALM_CHANCE := 0.55 ## chance a look inside a grove grows a palm
const PALM_LANDING_CLEAR := 6.0 ## metres past BeachGen.CLEAR kept open round a landing
## A palm's trunk (FloraParts draws it from palm_trunk, MoveSolids stands its foot from the
## same pieces): PALM_SEGMENTS pieces, each leaning a little further out to sea along local +X.
const PALM_SEGMENTS := 6
const PALM_SEG_LEN := 1.05 ## metres per trunk piece, times scale
const PALM_FOOT := 0.46 ## the flared foot piece's width, times scale
const PALM_TRUNK := 0.36 ## the pieces above it, times scale (tapering 5% a piece)
const PALM_SOLID_PIECES := 2 ## the pieces a body or an arrow can meet: about 2 m, a head's height
## The marsh (island v3 only; world backlog "Basics 3: marsh dressing"). The marsh is a few per
## cent of an island, so it is walked as a grid of MARSH_CELL squares: one look at each cell's
## middle, and only a marshy cell gets MARSH_TRIES spots tried inside it. That finds the marsh
## in a tenth of the time random tries over the whole island would.
const MARSH_CELL := 20.0 ## metres per side of a marsh look
const MARSH_TRIES := 6 ## spots tried in each marshy cell
const MARSH_CELL_MIN := 0.2 ## a cell's middle must be at least this marshy (edges are tried too)
const MARSH_MIN := 0.35 ## a reed or lily spot's own marsh weight (the same as the biome's)
const REED_GROUND := Vector2(-0.45, 0.9) ## reeds root from shallow water up to this far above it
const LILY_DEPTH := Vector2(0.45, 1.7) ## lily pads float where the pool is this deep
const REED_SLOPE := 0.8
const BLOOM_COUNT := 5 ## FloraParts.BLOOMS.size(): which colour a patch wears is rolled here

static var _spots: Array = []
static var _built_for: Dictionary = {} ## the WorldGen config `_spots` was built for

## On a generated kingdom, flora follows biomes instead of Ashgrove's height bands, and the
## counts grow with the land (Ashgrove's density, capped).
const KINGDOM_MAX_SCALE := 6.0
const KINGDOM_TRIES := 20 ## tries per spot on a kingdom (Ashgrove: 60), so a big world grows in about a second


## Every flora spot: Array of {kind: "birch"|"boulder"|"flowers"|"palm"|"reeds"|"lilies", pos: Vector3
## (on the ground; a lily bed's is on the water, its pool bed below),
## rot: float, scale: float, tone: float (0..1, small colour variation), bloom: int (flowers)}.
## Built once and cached; treat it as read-only.
static func spots() -> Array:
	if _spots.is_empty() or _built_for != WorldGen.config():
		_built_for = WorldGen.config()
		_spots = generate()
	return _spots


static func generate() -> Array:
	var blockers := _Grid.new(TREE_CLEARANCE)
	for it in ForestScatter.scatter():
		blockers.add(it.pos)
	var out: Array = []
	var k := WorldGen.is_kingdom()
	var n := scale_for_world()
	# Shores grow with the edge of the water, not the area, so birches scale by its square root.
	_scatter(out, "birch", int(BIRCHES * sqrt(n)), SEED_OFFSET, blockers, _shore_band, _is_shore, Callable(), ISLAND_BIRCH)
	if k:
		# On a v3+ island about half the land is a field no ground can turn into a wood or the
		# stony hills (WorldGen.surely_field): those tries skip the ground's three reads.
		_scatter(out, "boulder", int(BOULDERS * n), SEED_OFFSET + 1, blockers, _is_kingdom_forest_ground, _gentle(1.4), _not_surely_field, ISLAND_BOULDER)
	else:
		_scatter(out, "boulder", int(BOULDERS * n), SEED_OFFSET + 1, blockers, _forest_band, _is_forest_floor)
	var mask := FastNoiseLite.new() # where flower meadows are; patches cluster where it is high
	mask.seed = _world_seed() + SEED_OFFSET + 3
	mask.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mask.frequency = 0.018
	# The meadow mask is the cheapest look, so it goes first, before the ground is read: most of
	# the land is no meadow. On a v3+ island a spot the hills and moisture make a wood can't be
	# a field at any height (WorldGen.wood_or_field), so it skips the read too.
	var meadow_spot := func(x: float, z: float) -> bool:
		return mask.get_noise_2d(x, z) > 0.15 and WorldGen.wood_or_field(x, z) != "wood"
	var meadow := func(x: float, z: float, y: float) -> bool:
		return _is_kingdom_field(x, z, y) if k else _grass_band(x, z, y)
	_scatter(out, "flowers", int(FLOWER_PATCHES * n), SEED_OFFSET + 2, blockers, meadow,
		_gentle(0.5) if k else _is_grassland, meadow_spot, ISLAND_FLOWERS, mask)
	if WorldGen.is_island():
		_place_palms(out, blockers) # appended last, so every other spot is where it was
	if WorldGen.gen_version() >= WorldGen.ISLAND_HILLS:
		_place_marsh(out, blockers) # after the palms: v2 islands and kingdoms never change
	return out


## Kinds the camera and WorldSolids treat as solid: not the wildflowers, reeds or lily pads,
## which you walk straight through.
static func is_solid(kind: String) -> bool:
	return kind != "flowers" and kind != "reeds" and kind != "lilies"


## How many times Ashgrove's flora this world gets: 1 on Ashgrove, its area (capped) on a kingdom.
static func scale_for_world() -> float:
	if not WorldGen.is_kingdom():
		return 1.0
	return minf(pow(WorldGen.size_m() / WorldGen.ASHGROVE_SIZE, 2.0), KINGDOM_MAX_SCALE)


## The world's seed: WorldDefaults.WORLD_SEED on Ashgrove (so its flora is unchanged).
static func _world_seed() -> int:
	return int(WorldGen.config().seed)


## Scatter `count` spots of `kind`. `ground(x, z, y)` is the cheap test of the spot's own
## height and biome; `fits(x, z, y, slope)` the full one, asked only once `ground` passed
## (so it may assume it). `spot(x, z)`, if given, is a look that needs no ground at all, asked
## before the height is read. The looks run cheapest and most-often-failing first: on a 3 km
## island two in five tries land in the sea, and the old order asked the road and every ruin
## before it found out. The order never changes which spots grow, only how fast (same RNG
## draws, same tests; `test_world_flora_speed.gd` and `test_world_forest_rolls.gd` hold it).
static func _scatter(out: Array, kind: String, count: int, seed_offset: int, blockers: _Grid, ground: Callable, fits: Callable, spot := Callable(), island := -1, mask: FastNoiseLite = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + seed_offset
	var h := WorldGen.half_size() - 4.0
	var sp := WorldGen.spawn_point()
	var k := WorldGen.is_kingdom()
	var pads := ForestScatter.ruin_pads(WorldGen.clear_sites())
	var placed := 0
	var tries := 0
	var max_tries := count * (KINGDOM_TRIES if k else 60)
	TryRuns.warm()
	# On an island the kind's looks are written out in `_island_try`: the same answers in fewer calls.
	var isl := island >= 0 and WorldGen.is_island()
	# The looks run side by side on the worker threads (TryRuns), a batch of tries at a time:
	# every try's rolls drawn here in the old order, then the tries whose looks passed are kept in
	# order, and only that walk asks the blockers (a spot keeps off the spots placed before it).
	var rolls := PackedFloat64Array()
	while placed < count and tries < max_tries:
		var n := TryRuns.batch(count - placed, placed, tries, max_tries - tries)
		rolls.resize(n * ROLLS)
		for i in n:
			rolls[i * ROLLS] = rng.randf_range(-h, h)
			rolls[i * ROLLS + 1] = rng.randf_range(-h, h)
			rolls[i * ROLLS + 2] = rng.randf() * TAU
			rolls[i * ROLLS + 3] = rng.randf_range(0.75, 1.3)
			rolls[i * ROLLS + 4] = rng.randf()
			rolls[i * ROLLS + 5] = rng.randi_range(0, BLOOM_COUNT - 1)
		var look := _island_try.bind(rolls, sp, pads, island, mask) if isl else _try.bind(rolls, sp, k, pads, ground, fits, spot)
		var found := TryRuns.each(n, look)
		for i in n:
			tries += 1
			if found[i] == null:
				continue
			var p: Vector3 = found[i]
			if blockers.hit(p):
				continue
			blockers.add(p) # flora doesn't stack on flora either
			out.append({"kind": kind, "pos": p, "rot": rolls[i * ROLLS + 2], "scale": rolls[i * ROLLS + 3], "tone": rolls[i * ROLLS + 4], "bloom": int(rolls[i * ROLLS + 5])})
			placed += 1
			if placed >= count:
				break


const ROLLS := 6 ## rolls a flora try draws: x, z, turn, scale, tone, bloom


## Flora try `i` of `_scatter` (its rolls at `rolls[i * ROLLS]`): where it would grow, or null when
## a look turns it down. Everything but the blockers, which depend on the tries before it; only
## reads, so tries run on any thread in any order. The looks run cheapest and most-often-failing
## first: on a 3 km island two in five tries land in the sea, and the old order asked the road and
## every ruin before it found out. The order never changes which spots grow, only how fast.
static func _try(i: int, rolls: PackedFloat64Array, sp: Vector3, k: bool, pads: PackedFloat64Array, ground: Callable, fits: Callable, spot: Callable) -> Variant:
	var x := rolls[i * ROLLS]
	var z := rolls[i * ROLLS + 1]
	if Vector2(x - sp.x, z - sp.z).length() < SPAWN_CLEAR:
		return null
	if WorldGen.open_sea(x, z):
		return null # no flora grows in the open sea (every `ground` says no to water)
	if spot.is_valid() and not spot.call(x, z):
		return null
	var y := Terrain.height(x, z)
	if not ground.call(x, z, y):
		return null
	if k and (WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + 1.0 or ForestScatter.on_pad(x, z, pads)):
		return null # the king's roads and the ruins' pads stay clear
	var hx := Terrain.height(x + 1.0, z)
	var hz := Terrain.height(x, z + 1.0)
	var slope := absf(hx - y) + absf(hz - y)
	if not fits.call(x, z, y, slope):
		return null
	var p := Vector3(x, y, z)
	if not ResourceNodes.near(p, NODE_CLEARANCE).is_empty():
		return null
	if k and WorldGen.near_sand_at(x, z, y, hx, hz):
		return null # birches, boulders and flowers keep off the beach (palms grow there)
	return p


## Which kind's looks `_island_try` runs (the scatters `generate` asks on a kingdom).
const ISLAND_BIRCH := 0 ## _shore_band, then _is_shore
const ISLAND_BOULDER := 1 ## _not_surely_field, _is_kingdom_forest_ground, then _gentle(1.4)
const ISLAND_FLOWERS := 2 ## the meadow mask and wood_or_field, _is_kingdom_field, then _gentle(0.5)


## `_try` on an island for one of the kingdom's three scatters (`mode`: ISLAND_BIRCH, _BOULDER or
## _FLOWERS; `mask` is the flowers' meadow noise), in fewer GDScript calls: every call costs about
## twice as much on the worker threads (devlog world, 2026-12-18). The kind's `spot`, `ground`
## and `fits` looks are written out, and it reads WorldGen's layout straight through IslandGen
## (`ground`, `biome_for`, `shape`, `wood_or_field`, `surely_field`, `surely_dry`), samples the
## road raster inline, takes near_sand_at's two quick outs inline and asks
## `ResourceNodes.any_near`. The same looks in the same order, so the same answer for every try
## (test_world_flora_calls holds it to `_try`).
static func _island_try(i: int, rolls: PackedFloat64Array, sp: Vector3, pads: PackedFloat64Array, mode: int, mask: FastNoiseLite) -> Variant:
	var x := rolls[i * ROLLS]
	var z := rolls[i * ROLLS + 1]
	if Vector2(x - sp.x, z - sp.z).length() < SPAWN_CLEAR:
		return null
	var L: Dictionary = WorldGen._L
	if L.has("pad_grid") and IslandGen.shape(L, x, z) >= IslandGen.OPEN_SEA_SHAPE \
			and not L.pad_grid.has(Vector2i(int(floor(x / WorldGen.PAD_CELL)), int(floor(z / WorldGen.PAD_CELL)))):
		return null # WorldGen.open_sea inline
	if mode == ISLAND_BOULDER:
		if IslandGen.surely_field(L, x, z):
			return null
	elif mode == ISLAND_FLOWERS:
		if not (mask.get_noise_2d(x, z) > 0.15 and IslandGen.wood_or_field(L, x, z) != "wood"):
			return null
	var y := IslandGen.ground(L, x, z)
	var wl := WorldGen.KINGDOM_WATER
	if mode == ISLAND_BIRCH:
		if not (y >= wl + 0.6 and y <= wl + 5.0):
			return null
	else:
		var b := IslandGen.biome_for(L, x, z, y)
		if mode == ISLAND_BOULDER:
			if not (b == "forest" or b == "stone_hills" or b == "pine_hills"):
				return null
		elif not (b == "farmland" or b == "moor"):
			return null
	# WorldGen.road_distance inline (WorldGen._sample on the road raster)
	var dim: int = L.dim
	var half: float = L.half
	var road: PackedFloat32Array = L.road_d
	var fx := clampf((x + half) / WorldGen.RASTER_CELL, 0.0, dim - 1.001)
	var fz := clampf((z + half) / WorldGen.RASTER_CELL, 0.0, dim - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var k := iz * dim + ix
	var rd := lerpf(lerpf(road[k], road[k + 1], tx), lerpf(road[k + dim], road[k + dim + 1], tx), fz - iz)
	if rd < WorldGen.ROAD_HALF_WIDTH + 1.0 or ForestScatter.on_pad(x, z, pads):
		return null
	var hx := IslandGen.ground(L, x + 1.0, z)
	var hz := IslandGen.ground(L, x, z + 1.0)
	var slope := absf(hx - y) + absf(hz - y)
	if mode == ISLAND_BIRCH:
		# _is_shore inline: the ground band again, then open water within the probe
		if y < wl + 0.6 or y > wl + 5.0 or slope > 0.9:
			return null
		var probe := SHORE_PROBE + WorldGen.SAND_CLEAR
		var floor_ok := WorldGen._gen >= WorldGen.ISLAND_HILLS # WorldGen.surely_above's own gate
		var wet := false
		for j in 8:
			var a := TAU * j / 8.0
			var px := x + cos(a) * probe
			var pz := z + sin(a) * probe
			if floor_ok and IslandGen.surely_dry(L, px, pz, wl):
				continue
			if IslandGen.ground(L, px, pz) < wl:
				wet = true
				break
		if not wet:
			return null
	elif slope >= (1.4 if mode == ISLAND_BOULDER else 0.5):
		return null
	var p := Vector3(x, y, z)
	if ResourceNodes.any_near(p, NODE_CLEARANCE):
		return null
	# WorldGen.near_sand_at, its two quick outs inline
	if y <= WorldGen.SAND_HIGH and y - (Vector2(hx - y, hz - y).length() * 1.5 + 0.3) * WorldGen.SAND_CLEAR <= WorldGen.SAND_TOP \
			and WorldGen._sand_within(x, z, y, WorldGen.SAND_CLEAR):
		return null
	return p


## A birch's height band: dry ground a little above the water.
static func _shore_band(_x: float, _z: float, y: float) -> bool:
	return y >= Terrain.water_level() + 0.6 and y <= Terrain.water_level() + 5.0


## Ashgrove's pine-forest heights (boulders).
static func _forest_band(_x: float, _z: float, y: float) -> bool:
	return y > FOREST_MIN and y < FOREST_MAX


## Ashgrove's meadow heights (flowers).
static func _grass_band(_x: float, _z: float, y: float) -> bool:
	return y > Terrain.water_level() + 1.5 and y < FOREST_MIN - 0.5


## Gentle enough ground, whatever the biome (the biome was asked in `ground`).
static func _gentle(max_slope: float) -> Callable:
	return func(_x: float, _z: float, _y: float, slope: float) -> bool: return slope < max_slope


## On dry ground just above a lake, with open water close by. On a generated world the birch
## also keeps WorldGen.SAND_CLEAR off the sand, so it looks that much further for its water.
static func _is_shore(x: float, z: float, y: float, slope: float) -> bool:
	if y < Terrain.water_level() + 0.6 or y > Terrain.water_level() + 5.0 or slope > 0.9:
		return false
	var probe := SHORE_PROBE + (WorldGen.SAND_CLEAR if WorldGen.is_kingdom() else 0.0)
	var wl := Terrain.water_level()
	for i in 8:
		var a := TAU * i / 8.0
		var px := x + cos(a) * probe
		var pz := z + sin(a) * probe
		# Most probes on a v3+ island are proved above the water from a floor under the land,
		# without reading it (WorldGen.surely_above): only those skip the read, so the answer is
		# the same (test_world_shore_probe holds it to the old probe).
		if WorldGen.surely_above(px, pz, wl):
			continue
		if Terrain.height(px, pz) < wl:
			return true
	return false


## An island's beach palms: walk the coast by bearing, and in the groves the coast noise marks,
## stand a palm on the dry sand between the wet band and the grass, leaning out to sea. Never
## on a landing's lantern ring, a beach landmark, a resource node, a road or a river mouth.
static func _place_palms(out: Array, blockers: _Grid) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + SEED_OFFSET + 5
	var grove := FastNoiseLite.new()
	grove.seed = _world_seed() + SEED_OFFSET + 6
	grove.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grove.frequency = 0.012
	var wl := Terrain.water_level()
	var lands := WorldGen.landings()
	var marks := BeachGen.landmarks()
	var rays := int(TAU * WorldGen.size_m() * 0.36 / PALM_STEP) # the coast runs about 0.36 x size from the centre
	for i in rays:
		var a := TAU * float(i) / rays
		var chance := rng.randf()
		var up := rng.randf_range(-4.0, 16.0)
		var along := rng.randf_range(-2.5, 2.5)
		var rot := rng.randf_range(-0.6, 0.6)
		var s := rng.randf_range(0.8, 1.2)
		var tone := rng.randf()
		var c := WorldGen.coast_at(a)
		if c.is_empty():
			continue
		var p: Vector2 = c.pos
		if grove.get_noise_2d(p.x, p.y) < PALM_GROVE_NOISE or chance > PALM_CHANCE:
			continue
		var sea: Vector2 = c.sea
		var q := p - sea * up + Vector2(-sea.y, sea.x) * along
		var y := Terrain.height(q.x, q.y)
		if y < wl + 0.75 or y > wl + 3.0:
			continue # in the wet band, or up off the beach
		if WorldGen.biome_at(q.x, q.y) != "shore":
			continue
		var slope := absf(Terrain.height(q.x + 1.0, q.y) - y) + absf(Terrain.height(q.x, q.y + 1.0) - y)
		if slope > 0.6:
			continue
		if _near_beach_things(q, lands, marks):
			continue
		var pos := Vector3(q.x, y, q.y)
		if not ResourceNodes.near(pos, NODE_CLEARANCE).is_empty() or blockers.hit(pos):
			continue
		blockers.add(pos)
		# rot turns the palm so it leans seaward (its lean is along local +X), give or take.
		out.append({"kind": "palm", "pos": pos, "rot": -sea.angle() + rot, "scale": s, "tone": tone, "bloom": 0})


## A v3 island's marsh dressing: reed clumps on the wet ground and in the shallows, lily beds
## floating on the deeper pools. Clear of the spawn, nodes, roads, ruin pads and other flora.
static func _place_marsh(out: Array, blockers: _Grid) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + SEED_OFFSET + 7
	var wl := Terrain.water_level()
	var h := WorldGen.half_size() - 4.0
	var n := int(2.0 * h / MARSH_CELL)
	var sp := WorldGen.spawn_point()
	var pads := ForestScatter.ruin_pads(WorldGen.clear_sites())
	# Only v3+ islands have marshes: their looks read the layout straight through IslandGen
	# (marsh_at, ground) and ResourceNodes.any_near, in fewer calls; the same answers.
	var L: Dictionary = WorldGen._L
	var fen: FastNoiseLite = L.fen
	for gx in n:
		for gz in n:
			var x0 := -h + gx * MARSH_CELL
			var z0 := -h + gz * MARSH_CELL
			var cx := x0 + MARSH_CELL * 0.5
			var cz := z0 + MARSH_CELL * 0.5
			if fen.get_noise_2d(cx, cz) <= 0.08 or IslandGen.marsh_at(L, cx, cz) < MARSH_CELL_MIN:
				continue # most cells: one cheap look (marsh_at's own fen gate, inline) and no rng drawn
			for t in MARSH_TRIES:
				var x := x0 + rng.randf() * MARSH_CELL
				var z := z0 + rng.randf() * MARSH_CELL
				var rot := rng.randf() * TAU
				var s := rng.randf_range(0.8, 1.25)
				var tone := rng.randf()
				if fen.get_noise_2d(x, z) <= 0.08 or IslandGen.marsh_at(L, x, z) < MARSH_MIN:
					continue
				var y := IslandGen.ground(L, x, z)
				var kind := ""
				if y >= wl + REED_GROUND.x and y <= wl + REED_GROUND.y:
					kind = "reeds"
				elif y <= wl - LILY_DEPTH.x and y >= wl - LILY_DEPTH.y:
					kind = "lilies"
				else:
					continue
				if Vector2(x - sp.x, z - sp.z).length() < SPAWN_CLEAR:
					continue
				if WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + 1.0 or ForestScatter.on_pad(x, z, pads):
					continue
				if kind == "reeds":
					var slope := absf(IslandGen.ground(L, x + 1.0, z) - y) + absf(IslandGen.ground(L, x, z + 1.0) - y)
					if slope > REED_SLOPE:
						continue
				var p := Vector3(x, y if kind == "reeds" else wl, z)
				if ResourceNodes.any_near(p, NODE_CLEARANCE) or blockers.hit(p):
					continue
				blockers.add(p)
				out.append({"kind": kind, "pos": p, "rot": rot, "scale": s, "tone": tone, "bloom": 0})


static func _near_beach_things(q: Vector2, lands: Array, marks: Array) -> bool:
	for l in lands:
		if q.distance_to(l) < BeachGen.CLEAR + PALM_LANDING_CLEAR:
			return true
	for m in marks:
		var r: float = BeachGen.LANDMARKS[m.kind].r + 3.0
		if m.kind == "old_pier":
			r += BeachGen.PIER_LENGTH * 0.5
		if q.distance_to(Vector2(m.pos.x, m.pos.z)) < r:
			return true
	if WorldGen.road_distance(q.x, q.y) < WorldGen.ROAD_HALF_WIDTH + 1.5:
		return true
	if WorldGen.river_distance(q.x, q.y) < WorldGen.RIVER_HALF_WIDTH + 3.0:
		return true
	return ForestScatter._on_ruin(q.x, q.y, WorldGen.ruin_sites())


static func _is_forest_floor(_x: float, _z: float, y: float, slope: float) -> bool:
	return y > FOREST_MIN and y < FOREST_MAX and slope < 1.4


static func _is_grassland(_x: float, _z: float, y: float, slope: float) -> bool:
	return y > Terrain.water_level() + 1.5 and y < FOREST_MIN - 0.5 and slope < 0.5


## A kingdom's mossy boulders: under its forests and on the stone hills (slope < 1.4).
static func _is_kingdom_forest_ground(x: float, z: float, y: float) -> bool:
	var b := WorldGen.biome_for(x, z, y)
	return b == "forest" or b == "stone_hills" or b == "pine_hills"


## A boulder's look before the ground: no to a spot that is surely a field (never forest, pine
## or stone hills, so `_is_kingdom_forest_ground` would say no to it at any height).
static func _not_surely_field(x: float, z: float) -> bool:
	return not WorldGen.surely_field(x, z)


## A kingdom's wildflowers: the old fields and the moor (slope < 0.5).
static func _is_kingdom_field(x: float, z: float, y: float) -> bool:
	var b := WorldGen.biome_for(x, z, y)
	return b == "farmland" or b == "moor"

static func count(kind: String) -> int:
	return spots().filter(func(s): return s.kind == kind).size()


## A tiny flat spatial hash for "is anything within `radius` of here".


class _Grid:
	var radius: float
	var cells := {}

	func _init(r: float) -> void:
		radius = r

	func _key(x: float, z: float) -> Vector2i:
		return Vector2i(floori(x / radius), floori(z / radius))

	func add(p: Vector3) -> void:
		var k := _key(p.x, p.z)
		if not cells.has(k):
			cells[k] = []
		cells[k].append(Vector2(p.x, p.z))

	func hit(p: Vector3) -> bool:
		var k := _key(p.x, p.z)
		var q := Vector2(p.x, p.z)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for o in cells.get(k + Vector2i(dx, dz), []):
					if (o as Vector2).distance_to(q) < radius:
						return true
		return false


## Four stable numbers in -1..1 from a spot's position (the small differences between two
## palms, birches or reed clumps). Pure, so the server reads a palm's lean the way it is drawn.
static func vary(spot: Dictionary) -> Array:
	var p: Vector3 = spot.pos
	var hsh := hash(Vector2i(int(p.x * 10.0), int(p.z * 10.0)))
	var out: Array = []
	for i in 4:
		out.append(((hsh >> (i * 8)) & 0xff) / 127.5 - 1.0)
	return out


## A palm's trunk pieces in the spot's own frame (before its turn): Array of {mid: Vector3 (the
## piece's middle), foot, top: Vector3 (its ends on the axis), w: float (its width), tilt: Basis}.
## The trunk leans out along local +X and each piece leans a little more, so it curves to sea.
static func palm_trunk(spot: Dictionary) -> Array:
	var v := vary(spot)
	var s: float = spot.scale
	var seg_len := PALM_SEG_LEN * s
	var lean: float = 0.08 + 0.05 * v[0] # radians at the foot
	var bend: float = 0.075 + 0.03 * v[1] # more per piece, so the trunk curves
	var at := Vector3(0.0, -0.15, 0.0)
	var out: Array = []
	for i in PALM_SEGMENTS:
		var tilt := Basis(Vector3.BACK, -(lean + bend * i))
		var w := (PALM_FOOT if i == 0 else PALM_TRUNK) * (1.0 - 0.05 * i) * s # a flared foot, then a slow taper
		var up := tilt * Vector3.UP
		out.append({"mid": at + up * seg_len * 0.5, "foot": at, "top": at + up * seg_len, "w": w, "tilt": tilt})
		at += up * seg_len
	return out

