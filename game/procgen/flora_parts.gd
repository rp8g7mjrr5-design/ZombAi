class_name FloraParts
## Flora's roll (see Flora): where every birch, boulder, flower patch, palm, reed clump and lily
## bed grows, and the parts each is drawn from, as pure data. Split out of Flora so the island
## cache's key (WorldCache.sources) hashes only the code that rolls the flora, not the code that
## draws it: Flora's build reaches Chunks and Emberlight, and through them half the renderer,
## so every visual change used to throw away every player's island file. Never reach drawing
## code from here (test_client_world_cache.gd checks what the rolls reach).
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
const FLOWERS_PER_PATCH := 12
## Island palms (owner, 2026-11-27: "Trees shouldn't be on the beach. Palm trees maybe"). The
## coast is walked by bearing from the island's centre, one look every PALM_STEP metres of
## coast; a seeded noise along the coast decides where the groves are, so palms stand in
## loose clumps with long open stretches of bare sand between.
const PALM_STEP := 7.0 ## metres of coast between looks
const PALM_GROVE_NOISE := 0.0 ## coast noise above this is a grove
const PALM_CHANCE := 0.55 ## chance a look inside a grove grows a palm
const PALM_LANDING_CLEAR := 6.0 ## metres past BeachGen.CLEAR kept open round a landing
const PALM_SEGMENTS := 6 ## trunk pieces: each leans a little more than the last, so the trunk curves
const PALM_FRONDS := 11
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
const REED_BLADES := 13 ## blades in a clump, give or take two
const LILY_PADS := 6 ## pads in a bed, give or take two

const BARK := Color(0.90, 0.88, 0.82) ## birch bark: chalk white, a little warm
const BARK_MARK := Color(0.20, 0.18, 0.17)
const BIRCH_LEAF := Color(0.68, 0.76, 0.36) ## fresh yellow-green, so the shore reads apart from ash orange and pine green
const MOSS := Color(0.36, 0.52, 0.22)
const STEM := Color(0.30, 0.48, 0.22)
## Wildflower colours. Each patch picks one, with a few odd ones mixed in.
const BLOOMS := [Color(0.97, 0.86, 0.38), Color(0.66, 0.50, 0.86), Color(0.96, 0.95, 0.90), Color(0.92, 0.42, 0.30), Color(0.55, 0.70, 0.95)]

const LAYERS := ["BirchBark", "BirchMarks", "BirchCrowns", "MossRocks", "Moss", "FlowerStems", "FlowerBlooms",
	"PalmTrunks", "PalmRings", "PalmFronds", "PalmNuts", "ReedBlades", "ReedHeads", "LilyPads", "LilyBlooms"]
## Layers the Graphics quality thins (art bible section 7, client's `Quality.flora_density()`).
## Only the wildflowers: they are most of flora's triangles (12 stems and 12 blooms a patch)
## and have no camera solid. Birches and boulders stay whole on every level, because they are
## landmarks and `WorldSolids` keeps the camera out of them, so hiding one would leave an
## invisible wall.
const THINNED := ["FlowerStems", "FlowerBlooms"]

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
	for it in Props.scatter():
		blockers.add(it.pos)
	var out: Array = []
	var k := WorldGen.is_kingdom()
	var n := scale_for_world()
	# Shores grow with the edge of the water, not the area, so birches scale by its square root.
	_scatter(out, "birch", int(BIRCHES * sqrt(n)), SEED_OFFSET, blockers, _shore_band, _is_shore)
	if k:
		_scatter(out, "boulder", int(BOULDERS * n), SEED_OFFSET + 1, blockers, _is_kingdom_forest_ground, _gentle(1.4))
	else:
		_scatter(out, "boulder", int(BOULDERS * n), SEED_OFFSET + 1, blockers, _forest_band, _is_forest_floor)
	var mask := FastNoiseLite.new() # where flower meadows are; patches cluster where it is high
	mask.seed = _world_seed() + SEED_OFFSET + 3
	mask.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mask.frequency = 0.018
	# The meadow mask is the cheapest look, so it goes first: most of the land is no meadow.
	var meadow := func(x: float, z: float, y: float) -> bool:
		if mask.get_noise_2d(x, z) <= 0.15:
			return false
		return _is_kingdom_field(x, z, y) if k else _grass_band(x, z, y)
	_scatter(out, "flowers", int(FLOWER_PATCHES * n), SEED_OFFSET + 2, blockers, meadow,
		_gentle(0.5) if k else _is_grassland)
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
## (so it may assume it). The looks run cheapest and most-often-failing first: on a 3 km
## island two in five tries land in the sea, and the old order asked the road and every ruin
## before it found out. The order never changes which spots grow, only how fast (same RNG
## draws, same tests; `test_world_flora_speed.gd` holds it to the old order).
static func _scatter(out: Array, kind: String, count: int, seed_offset: int, blockers: _Grid, ground: Callable, fits: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + seed_offset
	var h := WorldGen.half_size() - 4.0
	var sp := WorldGen.spawn_point()
	var k := WorldGen.is_kingdom()
	var pads := Props.ruin_pads(WorldGen.ruin_sites())
	var placed := 0
	var tries := 0
	var max_tries := count * (KINGDOM_TRIES if k else 60)
	while placed < count and tries < max_tries:
		tries += 1
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		var rot := rng.randf() * TAU
		var s := rng.randf_range(0.75, 1.3)
		var tone := rng.randf()
		var bloom := rng.randi_range(0, BLOOMS.size() - 1)
		if Vector2(x - sp.x, z - sp.z).length() < SPAWN_CLEAR:
			continue
		if WorldGen.open_sea(x, z):
			continue # no flora grows in the open sea (every `ground` says no to water)
		var y := Terrain.height(x, z)
		if not ground.call(x, z, y):
			continue
		if k and (WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + 1.0 or Props.on_pad(x, z, pads)):
			continue # the king's roads and the ruins' pads stay clear
		var hx := Terrain.height(x + 1.0, z)
		var hz := Terrain.height(x, z + 1.0)
		var slope := absf(hx - y) + absf(hz - y)
		if not fits.call(x, z, y, slope):
			continue
		var p := Vector3(x, y, z)
		if not ResourceNodes.near(p, NODE_CLEARANCE).is_empty() or blockers.hit(p):
			continue
		if k and WorldGen.near_sand_at(x, z, y, hx, hz):
			continue # birches, boulders and flowers keep off the beach (palms grow there)
		blockers.add(p) # flora doesn't stack on flora either
		out.append({"kind": kind, "pos": p, "rot": rot, "scale": s, "tone": tone, "bloom": bloom})
		placed += 1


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
	for i in 8:
		var a := TAU * i / 8.0
		if Terrain.height(x + cos(a) * probe, z + sin(a) * probe) < Terrain.water_level():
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
	var pads := Props.ruin_pads(WorldGen.ruin_sites())
	for gx in n:
		for gz in n:
			var x0 := -h + gx * MARSH_CELL
			var z0 := -h + gz * MARSH_CELL
			if WorldGen.marsh_at(x0 + MARSH_CELL * 0.5, z0 + MARSH_CELL * 0.5) < MARSH_CELL_MIN:
				continue # most cells: one cheap look and no rng drawn
			for t in MARSH_TRIES:
				var x := x0 + rng.randf() * MARSH_CELL
				var z := z0 + rng.randf() * MARSH_CELL
				var rot := rng.randf() * TAU
				var s := rng.randf_range(0.8, 1.25)
				var tone := rng.randf()
				if WorldGen.marsh_at(x, z) < MARSH_MIN:
					continue
				var y := Terrain.height(x, z)
				var kind := ""
				if y >= wl + REED_GROUND.x and y <= wl + REED_GROUND.y:
					kind = "reeds"
				elif y <= wl - LILY_DEPTH.x and y >= wl - LILY_DEPTH.y:
					kind = "lilies"
				else:
					continue
				if Vector2(x - sp.x, z - sp.z).length() < SPAWN_CLEAR:
					continue
				if WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + 1.0 or Props.on_pad(x, z, pads):
					continue
				if kind == "reeds":
					var slope := absf(Terrain.height(x + 1.0, z) - y) + absf(Terrain.height(x, z + 1.0) - y)
					if slope > REED_SLOPE:
						continue
				var p := Vector3(x, y if kind == "reeds" else wl, z)
				if not ResourceNodes.near(p, NODE_CLEARANCE).is_empty() or blockers.hit(p):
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
	return Props._on_ruin(q.x, q.y, WorldGen.ruin_sites())


static func _is_forest_floor(_x: float, _z: float, y: float, slope: float) -> bool:
	return y > FOREST_MIN and y < FOREST_MAX and slope < 1.4


static func _is_grassland(_x: float, _z: float, y: float, slope: float) -> bool:
	return y > Terrain.water_level() + 1.5 and y < FOREST_MIN - 0.5 and slope < 0.5


## A kingdom's mossy boulders: under its forests and on the stone hills (slope < 1.4).
static func _is_kingdom_forest_ground(x: float, z: float, y: float) -> bool:
	var b := WorldGen.biome_for(x, z, y)
	return b == "forest" or b == "stone_hills" or b == "pine_hills"


## A kingdom's wildflowers: the old fields and the moor (slope < 0.5).
static func _is_kingdom_field(x: float, z: float, y: float) -> bool:
	var b := WorldGen.biome_for(x, z, y)
	return b == "farmland" or b == "moor"


## Every part of one spot in world space: Array of {layer, xform, color}.
static func parts(spot: Dictionary) -> Array:
	var out: Array = []
	var origin: Vector3 = spot.pos
	var s: float = spot.scale
	var turn := Basis(Vector3.UP, spot.rot)
	var put := func(layer: String, local_pos: Vector3, size: Vector3, color: Color, tilt: Basis = Basis.IDENTITY) -> void:
		out.append({"layer": layer, "xform": Transform3D(turn * tilt * Basis.from_scale(size), origin + turn * local_pos), "color": color})
	var vary := _vary(spot)
	match spot.kind:
		"birch":
			var trunk_h := 4.2 * s
			var lean := Basis(Vector3.RIGHT, vary[0] * 0.10) # birches lean a little toward the light
			put.call("BirchBark", lean * Vector3(0, trunk_h * 0.5 - 0.1, 0), Vector3(0.20, trunk_h, 0.20) * Vector3(s, 1, s), BARK.darkened(spot.tone * 0.08), lean)
			for m in 3: # dark bark marks, the thing that makes a birch a birch
				var mh: float = trunk_h * (0.22 + m * 0.2 + vary[m + 1] * 0.04)
				put.call("BirchMarks", lean * Vector3(0, mh, 0), Vector3(0.215 * s, 0.07, 0.215 * s), BARK_MARK, lean)
			var leaf := BIRCH_LEAF.lerp(Color(0.86, 0.80, 0.40), spot.tone * 0.5)
			put.call("BirchCrowns", lean * Vector3(0, trunk_h * 0.86, 0), Vector3(1.5, 2.4, 1.5) * s, leaf, lean)
			put.call("BirchCrowns", lean * Vector3(0.35 * s, trunk_h * 1.02, -0.2 * s), Vector3(1.0, 1.6, 1.0) * s, leaf.lightened(0.06), lean)
		"boulder":
			var squash := Vector3(1.9, 1.2, 1.6) * s
			put.call("MossRocks", Vector3(0, 0.35 * s, 0), squash, Palette.ROCK.darkened(0.08 + spot.tone * 0.12))
			put.call("Moss", Vector3(0.05 * s, 0.82 * s, 0), Vector3(1.55, 0.45, 1.3) * s, MOSS.lerp(Palette.FOREST, spot.tone * 0.5))
			if spot.tone > 0.5: # some boulders have a smaller companion
				put.call("MossRocks", Vector3(1.3 * s, 0.15 * s, 0.5 * s), Vector3(0.8, 0.6, 0.7) * s, Palette.ROCK.darkened(0.12))
				put.call("Moss", Vector3(1.3 * s, 0.4 * s, 0.5 * s), Vector3(0.62, 0.22, 0.55) * s, MOSS)
		"palm":
			_palm_parts(spot, vary, put)
		"reeds":
			_reed_parts(spot, vary, put)
		"lilies":
			_lily_parts(spot, vary, put)
		"flowers":
			var base: Color = BLOOMS[spot.bloom]
			for i in FLOWERS_PER_PATCH:
				var a: float = TAU * i / FLOWERS_PER_PATCH + vary[i % 4] * 0.8
				var r: float = (0.3 + 0.9 * fposmod(vary[(i + 1) % 4] * (i + 1) * 1.7, 1.0)) * s
				var off := Vector3(cos(a) * r, 0.0, sin(a) * r)
				var wp := origin + turn * off
				var ground := Terrain.height(wp.x, wp.z) - origin.y # each flower stands on its own patch of ground
				var stem_h: float = 0.32 + 0.18 * fposmod(vary[i % 4] * (i + 3), 1.0)
				put.call("FlowerStems", off + Vector3(0, ground + stem_h * 0.5, 0), Vector3(0.035, stem_h, 0.035), STEM)
				var c: Color = base if i % 5 != 3 else BLOOMS[(spot.bloom + 2) % BLOOMS.size()] # a couple of odd flowers per patch
				put.call("FlowerBlooms", off + Vector3(0, ground + stem_h, 0), Vector3(0.21, 0.13, 0.21), c)
	return out


## A beach palm: a ringed trunk that curves out to sea (each piece leans a little more), a
## crown of long drooping fronds with a couple of sun-burned old ones hanging lowest, and a
## cluster of nuts under them. Its lean is along local +X; `rot` points that seaward.
static func _palm_parts(spot: Dictionary, vary: Array, put: Callable) -> void:
	var s: float = spot.scale
	var seg_len := 1.05 * s
	var lean: float = 0.08 + 0.05 * vary[0] # radians at the foot
	var bend: float = 0.075 + 0.03 * vary[1] # more per piece, so the trunk curves
	var at := Vector3(0.0, -0.15, 0.0)
	var tilt := Basis.IDENTITY
	for i in PALM_SEGMENTS:
		tilt = Basis(Vector3.BACK, -(lean + bend * i))
		var w := (0.46 if i == 0 else 0.36) * (1.0 - 0.05 * i) * s # a flared foot, then a slow taper
		var up := tilt * Vector3.UP
		put.call("PalmTrunks", at + up * seg_len * 0.5, Vector3(w, seg_len * 1.04, w), _palm_bark(spot.tone), tilt)
		at += up * seg_len
		put.call("PalmRings", at - up * 0.04, Vector3(w * 0.86, 0.09, w * 0.86), Palette.PALM_RING, tilt)
	var top := at
	var frond := Palette.PALM_FROND.lerp(Palette.PALM_FROND_DRY, 0.15 + spot.tone * 0.15)
	for f in PALM_FRONDS:
		var dry := f >= PALM_FRONDS - 2
		var yaw: float = TAU * float(f) / PALM_FRONDS + vary[(f + 2) % 4] * 0.25 + float(f % 2) * 0.2
		var lift: float = (-0.55 if dry else (0.35 if f % 3 == 0 else 0.05)) + vary[f % 4] * 0.12
		var length := (2.4 if dry else 3.0 + 0.4 * float(f % 2)) * s
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -lift)
		var col := Palette.PALM_FROND_DRY.darkened(0.05) if dry else frond.lightened(0.04 * float(f % 3))
		put.call("PalmFronds", top + Vector3(0, 0.05, 0), Vector3(0.95 * s, length, length), col, b)
	for n in 3:
		var a: float = TAU * n / 3.0 + vary[3]
		put.call("PalmNuts", top + Vector3(cos(a) * 0.17 * s, -0.22 * s, sin(a) * 0.17 * s), Vector3(0.2, 0.22, 0.2) * s, Palette.PALM_NUT)


## A clump of reeds: thin tapering blades standing out of one root, each leaning a little away
## from the middle, green ones mixed with last year's straw, and on most clumps a dark seed
## head or two partway up the tallest blades. Its root is on the ground or the pool's bed, so
## in the shallows the water hides the foot.
static func _reed_parts(spot: Dictionary, vary: Array, put: Callable) -> void:
	var s: float = spot.scale
	var tone: float = spot.tone
	var blades := REED_BLADES - 2 + int(tone * 5.0)
	var heads := 0 if tone < 0.3 else (1 if tone < 0.75 else 2)
	for i in blades:
		var u: float = fposmod(vary[i % 4] * 3.7 + i * 0.618, 1.0) # a stable 0..1 per blade
		var a: float = TAU * float(i) / blades + vary[(i + 1) % 4] * 0.6
		var r := (0.06 + 0.55 * u) * s
		var tall := (1.25 + 0.85 * fposmod(u * 7.3 + 0.2, 1.0)) * s
		var lean := 0.05 + 0.16 * u # the outer blades lean out most
		var out_dir := Vector3(cos(a), 0.0, sin(a))
		var tilt := Basis(Vector3.UP.cross(out_dir).normalized(), lean)
		var up := tilt * Vector3.UP
		var foot := out_dir * r + Vector3(0, -0.12, 0)
		var dry := fposmod(u * 5.1 + tone, 1.0)
		var col := Palette.REED.lerp(Palette.REED_DRY, 0.85 if dry > 0.7 else dry * 0.35)
		put.call("ReedBlades", foot + up * tall * 0.5, Vector3(0.09 * s, tall, 0.09 * s), col, tilt)
		if i < heads: # a seed head on the first blade or two
			put.call("ReedHeads", foot + up * tall * 0.72, Vector3(0.08 * s, 0.24 * s, 0.08 * s), Palette.REED_HEAD, tilt)


## A bed of lily pads on a marsh pool: flat round pads of a few sizes spread round the spot,
## each turned its own way, floating a hair above the water, and on a few beds one pale lily.
## The spot is on the water (its y is the water's surface).
static func _lily_parts(spot: Dictionary, vary: Array, put: Callable) -> void:
	var s: float = spot.scale
	var tone: float = spot.tone
	var count := LILY_PADS - 2 + int(tone * 5.0)
	for i in count:
		var u: float = fposmod(vary[i % 4] * 5.3 + i * 0.618, 1.0)
		var a: float = TAU * float(i) / count + vary[(i + 2) % 4] * 0.9
		var r := (0.2 + 1.2 * u) * s if i > 0 else 0.0
		var d := (0.38 + 0.36 * fposmod(u * 3.1 + 0.4, 1.0)) * s
		var off := Vector3(cos(a) * r, 0.02 + 0.004 * i, sin(a) * r) # never two pads at one height
		var col := Palette.LILY_PAD.lerp(Palette.REED, 0.25 * fposmod(u * 9.7, 1.0))
		put.call("LilyPads", off, Vector3(d, 0.02, d), col, Basis(Vector3.UP, u * TAU))
	if tone > 0.65:
		put.call("LilyBlooms", Vector3(0.0, 0.07, 0.0), Vector3(0.17, 0.09, 0.17) * s, Palette.LILY_BLOOM)


## The trunk's bark: PALM_BARK, a little lighter or darker per tree.
static func _palm_bark(tone: float) -> Color:
	return Palette.PALM_BARK.darkened(0.12 * tone) if tone > 0.5 else Palette.PALM_BARK.lightened(0.06 * tone)


## Four stable numbers in -1..1 for a spot, from its position, so the look never draws from
## the placement rng.
static func _vary(spot: Dictionary) -> Array:
	var p: Vector3 = spot.pos
	var hsh := hash(Vector2i(int(p.x * 10.0), int(p.z * 10.0)))
	var out: Array = []
	for i in 4:
		out.append(((hsh >> (i * 8)) & 0xff) / 127.5 - 1.0)
	return out


## {layer: Array of [Transform3D, Color]} for every spot.
static func layout(all_spots: Array) -> Dictionary:
	var layers := {}
	for l in LAYERS:
		layers[l] = []
	for spot in all_spots:
		for p in parts(spot):
			layers[p.layer].append([p.xform, p.color])
	return layers


## A stable number in 0..1 for a spot, from its position: on a flora density `d`, the spots
## whose rank is below `d` are drawn. Every part of a patch shares its rank, so a patch is
## drawn or hidden whole (never a stem without its bloom), and the same patches stay on Low
## every launch.
static func rank(spot: Dictionary) -> float:
	var p: Vector3 = spot.pos
	return float(hash(Vector3i(int(p.x * 10.0), int(p.z * 10.0), SEED_OFFSET)) & 0xffff) / 65536.0


## How many of `ranks` (sorted, lowest first) are drawn at density `d`: those below `d`.
static func shown_count(ranks: PackedFloat32Array, d: float) -> int:
	if d >= 1.0:
		return ranks.size()
	return ranks.bsearch(d)


## {layer: Array of [Transform3D, Color, rank]} for the THINNED layers, lowest rank first, so
## each chunk's MultiMesh holds its patches in rank order and density is one
## `visible_instance_count` (no rebuild, no new draw calls).
static var _ranked: Dictionary = {}
static var _ranked_for: Dictionary = {} ## the WorldGen config `_ranked` was laid out for


## `ranked_layout(spots())` for the world in force, kept until the world changes. WorldCache
## keeps it in the island's file: laying out every wildflower (a ground height for each) was
## the biggest part of the flora's build. Read it, never change it.
static func world_ranked() -> Dictionary:
	if _ranked.is_empty() or _ranked_for != WorldGen.config():
		_ranked = ranked_layout(spots())
		_ranked_for = WorldGen.config()
	return _ranked


## Puts a ranked layout rolled earlier (WorldCache's file) in place for the world in force now.
static func set_world_ranked(r: Dictionary) -> void:
	_ranked = r
	_ranked_for = WorldGen.config()


static func ranked_layout(all_spots: Array) -> Dictionary:
	var layers := {}
	for l in THINNED:
		layers[l] = []
	var ordered := all_spots.filter(func(sp): return sp.kind == "flowers")
	var ranks := {}
	for sp in ordered:
		ranks[sp] = rank(sp)
	ordered.sort_custom(func(a, b): return ranks[a] < ranks[b])
	for sp in ordered:
		for p in parts(sp):
			if layers.has(p.layer):
				layers[p.layer].append([p.xform, p.color, ranks[sp]])
	return layers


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
