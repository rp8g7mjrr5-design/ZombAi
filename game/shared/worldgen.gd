class_name WorldGen
## The world config and the kingdom generator (Phase 1, "A kingdom from a seed").
##
## A world is named by three numbers: `seed`, `size_m` (edge length in metres) and
## `gen_version`. Server and client run the same pure functions on them, so a server sends
## the config and never terrain.
##
## - `gen_version` 0 is Ashgrove, the hand-tuned 512 m valley the live world runs on. It
##   ignores `seed` and `size_m` and is bit-identical to the terrain before this file existed
##   (Terrain.height keeps its own code path for it). It stays the default.
## - `gen_version` 2 is the island (`IslandGen`, owner 2026-11-26): sea all round, 1.5 to 4 km
##   (3 km by default), beach landings instead of a spawn plot, and locations rolled from a
##   pool with their own layout seeds. It reuses this file's helpers through the same `_L`.
## - `gen_version` 3 is the same island with biomes and real relief (owner 2026-11-28): pine
##   hills, marsh by the rivers and lakes, flat meadows by the sea, taller crags at the heart.
##   Version 2 stays bit-for-bit what it was, so a live version 2 world never shifts under its
##   campfires; a wiping island moves to 3 at its next wipe.
## - `gen_version` 1 is a generated stretch of the fallen kingdom, about 1 to 1.5 km across:
##   a rim of hills (or hills and a coast), a river to the sea or a lake, lakes, forest, moor,
##   wild farmland and stone hills, the king's roads between graded ruin sites, and a flat
##   spawn plot. It also hands out plain placement data (node spots per kind, ruin sites with
##   grades and kinds, roads, rivers, lakes, the spawn point) for gameplay to place things.
##
## Plain data and pure functions only: no visual classes (the server reads this file).
## Everything comes from the seed through seeded RandomNumberGenerator and FastNoiseLite, in a
## fixed order, so the same config always gives the same world. Changing what version 1 makes
## for a seed changes live worlds once one runs on it: from then on, new looks go in a new
## `gen_version` and old versions stay frozen.

const ASHGROVE := 0
const KINGDOM := 1
const ISLAND := 2 ## the island (IslandGen), owner 2026-11-26
## The island with biomes and real hills (IslandGen, owner 2026-11-28: "The map feels really
## flat ... We need to have different types of biomes"): pine hills, marsh, flatter meadows,
## taller highlands. A live island moves onto it at its next wipe (WorldWipe.roll).
const ISLAND_HILLS := 3
## Version 3's land with small finds between the places (IslandGen.FINDS, owner thread
## 2026-12-08: "keep going", after every location got its set piece): a traveller's last camp,
## a lone grave, a cairn with something tucked behind it. Live from the 7 January wipe; until
## that wipe rolls an island on it, v4 is still open for the other v4 items (deer on the hills,
## dune relief), and freezes the moment it goes live.
const ISLAND_FINDS := 4
const LATEST := ISLAND_FINDS

const ASHGROVE_SIZE := 512.0
const KINGDOM_SIZE_MIN := 800.0
const KINGDOM_SIZE_MAX := 1600.0
const KINGDOM_SIZE_DEFAULT := 1200.0
## Host settings later (vision, "Size"): small, medium, large.
const SIZES := {"small": 1000.0, "medium": 1200.0, "large": 1500.0}

const KINGDOM_WATER := 0.0 ## sea, lake and river surface on a generated world
const SNOW_LINE := 38.0 ## nothing grows above this; old snow on the rim's peaks

const RIM_START := 0.80 ## fraction of the half size where the rim hills begin to rise
const RIM_HEIGHT := 30.0
const SEA_DEPTH := -9.0
const RIVER_HALF_WIDTH := 5.0
const RIVER_BED := -1.4 ## below the water, so a river reads as water all the way
const LAKE_BED := -3.0
const ROAD_HALF_WIDTH := 3.5
const ROAD_SOFT := 12.0 ## the land's bumps fade out within this many metres of a road
const SPAWN_FLAT := 22.0 ## metres of dead-flat plot around spawn
const SPAWN_BLEND := 70.0 ## metres over which the plot blends back into the land
const SPAWN_CLEAR := 12.0 ## no nodes this close to spawn (same as Ashgrove)
const NODE_SPACING := 6.0 ## no two node spots closer than this (ResourceNodes.MIN_SPACING)
## Metres of grass a tree keeps between its foot and the sand (owner, 2026-11-27: "trees
## shouldn't be on the beach"). One terrain cell (TerrainMesh.CELL) plus a little, so a trunk
## never stands in the strip where the sand colour blends into the grass.
const SAND_CLEAR := 5.0
const SAND_HIGH := 6.0 ## ground this high is never beside sand (cliff tops by the sea are fine)
const SAND_TOP := 2.2 ## the highest ground either generator paints as sand (IslandGen.biome_for)
const OFF_SAND_STEP := 2.5 ## metres per step when an island tree node is walked off the sand
const OFF_SAND_REACH := 40 ## steps (so up to 100 m: a landing's beach can be 70 m deep; about 15 s on foot)
const PAD_CELL := 64.0 ## metres per cell of an island's pad lookup grid
const SITE_CELL := 64.0 ## metres per cell of the location lookup grid used while node spots are placed
const SITE_CLEAR := 6.0 ## metres past a location's radius where no resource node grows
const RASTER_CELL := 4.0 ## metres per cell of the baked river and road distance fields
const RIVER_CAP := 140.0 ## river distances past this are stored as this
const ROAD_CAP := 40.0 ## road distances past this are stored as this

## Ruin kinds by grade (vision, "The map"). Kinds that need water (toll bridge, drowned
## village) wait for a later version that can place them on the river.
const RUIN_KINDS := {
	1: ["burned_farmstead", "roadside_shrine", "woodcutters_hut"],
	2: ["abandoned_village", "watchtower"],
	3: ["old_mine", "walled_abbey"],
	4: ["fallen_castle"],
}
## The flat pad each kind stands on, in metres.
const RUIN_RADIUS := {
	"burned_farmstead": 22.0, "roadside_shrine": 9.0, "woodcutters_hut": 12.0,
	"abandoned_village": 42.0, "watchtower": 14.0,
	"old_mine": 26.0, "walled_abbey": 38.0,
	"fallen_castle": 60.0,
}
## Every world has at least one of these (the first two set pieces, Phase 1).
const RUIN_MUST_HAVE := ["burned_farmstead", "abandoned_village"]
## Ruins per grade on a 1200 m world; scaled by area, never under 1.
const RUIN_COUNTS := {1: 5, 2: 3, 3: 2, 4: 1}
## Distance from spawn by grade, as a fraction of the half size: higher grades lie further
## out, the castle on the far side of the land (vision: "toward the centre or the far side").
const RUIN_BANDS := {1: [0.15, 0.6], 2: [0.45, 0.9], 3: [0.75, 1.2]}
const RUIN_GAP := 0.14 ## fraction of the half size between two ruins' edges

const BIOMES := ["forest", "moor", "farmland", "stone_hills", "pine_hills", "marsh"] ## the last two: island v3 only
## Which node kinds a biome grows, and how many spots per km² it aims for.
const BIOME_NODES := {
	"forest": {"ash": 0.45, "pine": 0.40, "stone": 0.10, "scrub": 0.05},
	"farmland": {"ash": 0.50, "pine": 0.10, "stone": 0.36, "scrub": 0.04},
	"moor": {"ash": 0.10, "pine": 0.33, "stone": 0.55, "scrub": 0.02},
	"stone_hills": {"ash": 0.02, "pine": 0.25, "stone": 0.73, "scrub": 0.0},
	## Island v3 (owner 2026-11-28): pines on the hills with stone on their tops; the marsh
	## grows plant fibre (reeds and sedge) and a few alders.
	"pine_hills": {"ash": 0.06, "pine": 0.70, "stone": 0.20, "scrub": 0.04},
	"marsh": {"ash": 0.30, "pine": 0.0, "stone": 0.10, "scrub": 0.60},
}
const BIOME_DENSITY := {"forest": 1500.0, "farmland": 650.0, "moor": 700.0, "stone_hills": 900.0, "pine_hills": 1300.0, "marsh": 600.0}
const NODE_KINDS := ["ash", "pine", "stone", "scrub"]
## The ring around spawn: two of every kind and a scrub patch (ResourceNodes.STARTER_KINDS).
const STARTER_KINDS := ["ash", "pine", "stone", "ash", "pine", "stone", "scrub"]
const STARTER_MIN := 16.0
const STARTER_MAX := 34.0

static var _seed: int = WorldDefaults.WORLD_SEED
static var _size: float = ASHGROVE_SIZE
static var _gen: int = ASHGROVE
static var _L: Dictionary = {} ## the kingdom's layout, built on first use
static var _building := false
static var _name := "" ## world_name(), worked out on first use
static var _site_cells := {} ## while node spots are placed: which locations reach each SITE_CELL cell (_index_sites)
static var _spot_h := PackedFloat64Array() ## while node spots are placed: each spot's height(), in list order (_add_spot)
static var _keep_spot_h := false ## true only inside _place_nodes, so _add_spot keeps _spot_h


# ---------------------------------------------------------------------------------------
# The config

## Sets the world every other call describes. Clamps a kingdom's size into range; Ashgrove
## is always 512 m on the fixed WORLD_SEED. Cheap: the layout is built on first use.
static func configure(seed: int, size_m: float, gen_version: int) -> void:
	var gen := clampi(gen_version, ASHGROVE, LATEST)
	_gen = gen
	if gen == ASHGROVE:
		_seed = WorldDefaults.WORLD_SEED
		_size = ASHGROVE_SIZE
	elif gen >= ISLAND:
		_seed = seed
		_size = clampf(size_m, IslandGen.SIZE_MIN, IslandGen.SIZE_MAX)
	else:
		_seed = seed
		_size = clampf(size_m, KINGDOM_SIZE_MIN, KINGDOM_SIZE_MAX)
	var kept: Variant = WorldKeep.fetch("layout", config())
	_L = kept if kept is Dictionary else {} # a layout fills in lazily (nodes...), so it is kept by reference
	_name = ""


## Back to the default: today's Ashgrove.
static func reset() -> void:
	configure(WorldDefaults.WORLD_SEED, ASHGROVE_SIZE, ASHGROVE)


static func config() -> Dictionary:
	return {"seed": _seed, "size_m": _size, "gen_version": _gen}


## Applies a config Dictionary as config() returns it (and as the login reply will carry it).
## Missing or bad fields fall back to Ashgrove.
static func apply(cfg: Dictionary) -> void:
	configure(int(cfg.get("seed", WorldDefaults.WORLD_SEED)), float(cfg.get("size_m", ASHGROVE_SIZE)),
		int(cfg.get("gen_version", ASHGROVE)))


## Parses "seed:gen:size" (the client's `--world=` dev flag and the server's environment).
## "1234:1" means size 1200; "" or junk gives Ashgrove's config.
static func parse(spec: String) -> Dictionary:
	var out := {"seed": WorldDefaults.WORLD_SEED, "size_m": ASHGROVE_SIZE, "gen_version": ASHGROVE}
	var parts := spec.strip_edges().split(":")
	if parts.size() < 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return out
	var gen := clampi(int(parts[1]), ASHGROVE, LATEST)
	if gen == ASHGROVE:
		return out
	var island := gen >= ISLAND
	var sizes: Dictionary = IslandGen.SIZES if island else SIZES
	var size: float = IslandGen.SIZE_DEFAULT if island else KINGDOM_SIZE_DEFAULT
	if parts.size() >= 3:
		if parts[2].is_valid_float():
			size = float(parts[2])
		elif sizes.has(parts[2]):
			size = sizes[parts[2]]
	if island:
		size = clampf(size, IslandGen.SIZE_MIN, IslandGen.SIZE_MAX)
	else:
		size = clampf(size, KINGDOM_SIZE_MIN, KINGDOM_SIZE_MAX)
	return {"seed": int(parts[0]), "size_m": size, "gen_version": gen}


static func gen_version() -> int:
	return _gen


## True on every generated world (version 1 and up): the callers that ask mean "not Ashgrove".
static func is_kingdom() -> bool:
	return _gen >= KINGDOM


static func is_island() -> bool:
	return _gen >= ISLAND


static func size_m() -> float:
	return _size


## The playable world is a square from -half_size() to +half_size() metres.
static func half_size() -> float:
	return _size * 0.5


## The world's name, the first thing the HUD reads out (client backlog, follow-up from #246).
## Ashgrove is Ashgrove. A generated world is named from its seed, an old English sort of
## place name (an island gets a sea-side ending: "Saltholm", "Wrenness"), so server and
## client agree with nothing sent, and every wipe's new island has a name of its own.
## Pure: it reads only the config, never the layout, so it costs nothing and never shifts
## a world's land. Changing the lists renames worlds, so add new endings in a new list.
const NAME_HEADS := ["Brack", "Cran", "Dun", "Ell", "Fen", "Gull", "Hare", "Holt", "Kel", "Lin",
	"Mar", "Orr", "Rook", "Salt", "Sker", "Stan", "Thorn", "Wad", "Wren", "Yar"]
const NAME_ISLAND_TAILS := ["holm", "ey", "ness", "sey", "wick", "by", "stack", "mouth"]
const NAME_KINGDOM_TAILS := ["ford", "stead", "ley", "dale", "wick", "by", "ham", "thorpe"]


static func world_name() -> String:
	if _name == "": # the HUD asks every frame: name the world once per configure()
		_name = name_for(config())
	return _name


static func name_for(cfg: Dictionary) -> String:
	var gen := int(cfg.get("gen_version", ASHGROVE))
	if gen <= ASHGROVE:
		return "Ashgrove"
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.get("seed", 0)) * 4099 + 71
	var head: String = NAME_HEADS[rng.randi_range(0, NAME_HEADS.size() - 1)]
	var tails: Array = NAME_ISLAND_TAILS if gen >= ISLAND else NAME_KINGDOM_TAILS
	var tail: String = tails[rng.randi_range(0, tails.size() - 1)]
	if head.right(1) == tail.left(1): # "Hare" + "ey": one e, not two
		tail = tail.substr(1)
	return head + tail


# ---------------------------------------------------------------------------------------
# The land (gen_version 1; Terrain.height calls this when is_kingdom())

static func water_level() -> float:
	return KINGDOM_WATER


## Ground height in metres on the kingdom. Terrain.height is the public entry point.
static func height(x: float, z: float) -> float:
	_ensure()
	if _gen >= ISLAND:
		return IslandGen.ground(_L, x, z) # the land and the pads in one call (v3 and up)
	return _pads(x, z, _land(x, z))


## The biome at (x, z): "water", "shore", "snow", or one of BIOMES. The spawn plot reads as
## "farmland" (an old field gone to meadow).
static func biome_at(x: float, z: float) -> String:
	return biome_for(x, z, height(x, z))


## biome_at() for a point whose height you already have (map painting, placement passes).
static func biome_for(x: float, z: float, h: float) -> String:
	_ensure()
	if _gen >= ISLAND:
		return IslandGen.biome_for(_L, x, z, h)
	if h < KINGDOM_WATER - 0.2:
		return "water"
	if h < KINGDOM_WATER + 1.0:
		return "shore"
	if h > SNOW_LINE:
		return "snow"
	if _flat_dist(x, z, _L.spawn) < SPAWN_FLAT + 20.0:
		return "farmland"
	var u := _uplift(x, z)
	if u > 0.72 or h > SNOW_LINE - 8.0:
		return "stone_hills"
	var m: float = _L.moist.get_noise_2d(x, z)
	if m > 0.08:
		return "forest"
	if m < -0.22:
		return "moor"
	return "farmland"


## How much of a marsh (x, z) is, 0..1: only island version 3 has marshes, so 0 everywhere
## else. Answers under the marsh's pools too (where biome_at says "water").
static func marsh_at(x: float, z: float) -> float:
	if _gen < ISLAND_HILLS:
		return 0.0
	_ensure()
	return IslandGen.marsh_at(_L, x, z)


## True when beach sand or water lies within `r` metres of (x, z) on a generated world: where
## no tree belongs (palms are the beach's own trees, Flora). Always false on Ashgrove, whose
## shores are hand-tuned and stay as they are. Cheap on high ground.
static func near_sand(x: float, z: float, r: float = SAND_CLEAR) -> bool:
	if _gen == ASHGROVE:
		return false
	_ensure()
	return _near_sand_lazy(x, z, height(x, z), r)


## near_sand() for a spot whose own height `h` you already read, reading the two slope heights
## only when they can change the answer. Ground at or under SAND_TOP is never let off by
## near_sand_at's slope skip (h minus a positive drop can't be over SAND_TOP), so there the
## answer is the sand ring alone, and a spot on the sand itself costs one biome read instead of
## two more height reads. The same answer as near_sand_at, every time.
static func _near_sand_lazy(x: float, z: float, h: float, r: float = SAND_CLEAR) -> bool:
	if h > SAND_HIGH:
		return false
	if h <= SAND_TOP:
		return _sand_within(x, z, h, r)
	return near_sand_at(x, z, h, height(x + 1.0, z), height(x, z + 1.0), r)


## near_sand() for a spot whose ground you already read: h = height(x, z), hx = height(x + 1, z)
## and hz = height(x, z + 1), as a scatter reads them for its slope. The same answer as
## near_sand(x, z, r), without reading those three heights again (scatters ask it thousands
## of times while a world is built).
static func near_sand_at(x: float, z: float, h: float, hx: float, hz: float, r: float = SAND_CLEAR) -> bool:
	if _gen == ASHGROVE:
		return false
	_ensure()
	if h > SAND_HIGH:
		return false
	# Sand and water are all below SAND_TOP: skip the ring when the ground can't fall that far
	# within r at its local slope (with room for the slope to steepen).
	var g := Vector2(hx - h, hz - h).length()
	if h - (g * 1.5 + 0.3) * r > SAND_TOP:
		return false
	return _sand_within(x, z, h, r)


## Sand or water at (x, z) itself (whose height is `h`) or on the ring near_sand_at reads
## round it at `r`: near_sand_at past its two quick outs.
static func _sand_within(x: float, z: float, h: float, r: float) -> bool:
	if _sandy(x, z, h):
		return true
	# On version 3+ islands most ring points are proved dry from a floor under the land, without
	# reading their height (IslandGen.surely_dry): the same answer, fewer noise reads. Inland of
	# the sand the disc's coast, bays, rivers, lakes and pads are bounded once for all 16
	# (IslandGen.ring_bounds); then often the whole disc is proved dry from its centre's noises,
	# else each point from its own swell, detail and fen.
	var floor_ok := _gen >= ISLAND_HILLS
	var b := PackedFloat64Array()
	if floor_ok:
		b = IslandGen.ring_bounds(_L, x, z, r)
		if IslandGen.surely_dry_disc(_L, x, z, r, b):
			return false
	# Any one point by the sand answers true, so on an island the ring starts with the outer ring's
	# point facing the sea and works round both ways from it, then the inner ring the same way, so
	# a ring by the sand stops sooner. The same 16 points, so the same answer.
	var turn := 0.0
	if _gen >= ISLAND:
		turn = (Vector2(x, z) - (_L.center as Vector2)).angle()
	for ring: float in [1.0, 0.5]:
		var n: int = 6 if ring < 1.0 else 10
		var k0 := posmod(int(round(turn / TAU * n - 0.5 * ring)), n)
		for j in n:
			var i := posmod(k0 + ((j + 1) >> 1 if j % 2 == 1 else -(j >> 1)), n)
			var q: Vector2 = Vector2(x, z) + Vector2.from_angle(TAU * (float(i) + 0.5 * ring) / n) * r * ring
			if IslandGen.surely_dry_in(_L, b, q.x, q.y) or floor_ok and IslandGen.surely_dry(_L, q.x, q.y):
				continue
			if open_sea(q.x, q.y) or _sandy(q.x, q.y, height(q.x, q.y)):
				return true
	return false


## True only where version 3+ island ground at (x, z) is certainly higher than `h` metres
## (IslandGen.surely_dry with `h` as its bar), found from a floor under the land without reading
## its height. False everywhere else and on every other world, so a false says nothing; a true is
## always right. For scatters that only want low ground (a birch by its lake) and probes that
## only look for water.
static func surely_above(x: float, z: float, h: float) -> bool:
	if _gen < ISLAND_HILLS:
		return false
	_ensure()
	return IslandGen.surely_dry(_L, x, z, h)


## True only where a version 3+ island's biome at (x, z) is certainly never forest, pine hills,
## stone hills or snow, whatever the ground's height (IslandGen.surely_field), found without
## reading the ground. False everywhere else and on every other world, so a false says nothing.
## For scatters that keep a try only in a wood or on the stony hills (FloraSpots' boulders).
static func surely_field(x: float, z: float) -> bool:
	if _gen < ISLAND_HILLS:
		return false
	_ensure()
	return IslandGen.surely_field(_L, x, z)


## "wood" where a version 3+ island's biome at (x, z) is certainly never farmland or moor, "field"
## where it is certainly never forest or pine hills, whatever the ground's height there
## (IslandGen.wood_or_field), found without reading the ground; "" on every other world, which
## promises nothing. For scatters that keep a try only in a wood or only in a field.
static func wood_or_field(x: float, z: float) -> String:
	if _gen < ISLAND_HILLS:
		return ""
	_ensure()
	return IslandGen.wood_or_field(_L, x, z)

## Fills what the scatters' looks build lazily on first read, so worker threads only read
## (TryRuns.warm): today the island's coast floor, which the beach ring's disc bound keeps.
static func warm_reads() -> void:
	_ensure()
	if _gen >= ISLAND_HILLS and _L.has("coast_n"):
		IslandGen._coast_floor_of(_L)


## True only where an island's ground is certainly open sea, found without reading the
## ground: past the coast's sea fade (IslandGen.OPEN_SEA_SHAPE) the land is the sea floor, which
## lakes and rivers only ever lower, so unless a flat pad reaches the spot its height is under
## the water and its biome is "water". False everywhere else, and on every other world, so a
## false says nothing; a true is always right. Scatters ask it first: on a 3 km island two in
## five of their tries land in the sea.
static func open_sea(x: float, z: float) -> bool:
	if _gen < ISLAND:
		return false
	_ensure()
	if not _L.has("pad_grid") or IslandGen.shape(_L, x, z) < IslandGen.OPEN_SEA_SHAPE:
		return false
	return not _L.pad_grid.has(Vector2i(int(floor(x / PAD_CELL)), int(floor(z / PAD_CELL))))


static func _sandy(x: float, z: float, h: float) -> bool:
	if h >= SAND_TOP:
		return false # every generator's sand and water lie below SAND_TOP, so no biome to ask
	var b := biome_for(x, z, h)
	return b == "shore" or b == "water"


## 0 at the edge of an island's beach sand, rising to 1 a short band inland (IslandGen.sand_margin);
## 1 on other worlds.
static func sand_margin(x: float, z: float, h: float) -> float:
	if _gen < ISLAND:
		return 1.0
	_ensure()
	return IslandGen.sand_margin(_L, x, z, h)


## How far up an island's beach (x, z) is, 0 at the sea side to 1 at the back of the sand
## (IslandGen.beach_depth); 0 on other worlds.
static func beach_depth(x: float, z: float) -> float:
	if _gen < ISLAND:
		return 0.0
	_ensure()
	return IslandGen.beach_depth(_L, x, z)


## 0 at an island's shore, 1 at its heart (IslandGen.inland). 1 on other worlds, which have no
## sea all round.
static func inland(x: float, z: float) -> float:
	if _gen < ISLAND:
		return 1.0
	_ensure()
	return IslandGen.inland(_L, x, z)


## Where the sea beach is along bearing `a` (radians) from an island's centre:
## {pos: Vector2 (the middle of the beach band), sea: Vector2 (unit, seaward)}, or {} on a
## world with no sea all round. Cheap (outline maths only), for dressing the coast.
static func coast_at(a: float) -> Dictionary:
	if _gen < ISLAND:
		return {}
	_ensure()
	var L := _L
	var c: Vector2 = L.center
	var dir := Vector2.from_angle(a)
	var r: float = L.radius * 0.6
	var half: float = L.half
	var radius: float = L.radius
	var coast_n: FastNoiseLite = L.coast_n
	var bays: FastNoiseLite = L.bays
	while r < half * 1.4:
		var p := c + dir * r
		# IslandGen.shape(L, p.x, p.y) inline (the same sums: the coast is walked a hundred steps
		# a look, thousands of looks an island, so the calls cost more than the sums).
		var q := p - c
		var qa := q.angle()
		var qr: float = radius * (1.0 + 0.26 * coast_n.get_noise_2d(cos(qa) * 1.4, sin(qa) * 1.4)) + half * 0.08 * bays.get_noise_2d(p.x, p.y)
		if maxf(q.length() / maxf(qr, 1.0), maxf(absf(p.x), absf(p.y)) / half / 0.95) >= 0.96:
			return {"pos": p, "sea": dir}
		r += 4.0
	return {}


## The spawn point, on the ground in the middle of the spawn plot.
static func spawn_point() -> Vector3:
	if _gen == ASHGROVE:
		return WorldDefaults.SPAWN_POINT
	_ensure()
	var s: Vector2 = _L.spawn
	return Vector3(s.x, height(s.x, s.y), s.y)


## Ruin sites: [{id, kind, grade (1 to 4), pos: Vector3, radius}], castle first, then by
## grade. Empty on Ashgrove.
static func ruin_sites() -> Array:
	if _gen == ASHGROVE:
		return []
	_ensure()
	return _L.ruins


## Everything the scenery keeps off as it keeps off a ruin's pad: the ruin sites, and version 4's
## clearings between them ({pos: Vector3, radius}: the stair from a bailey up to its motte).
## The sites themselves before version 4.
static func clear_sites() -> Array:
	var sites := ruin_sites()
	return sites + (_L.clearings as Array) if not sites.is_empty() and _L.has("clearings") else sites


## The king's roads: Array of PackedVector2Array polylines (x, z), each linking two sites
## (spawn or ruins). Every ruin is reachable from spawn along them. Empty on Ashgrove.
static func roads() -> Array:
	if _gen == ASHGROVE:
		return []
	_ensure()
	return _L.roads


## Version 4's bridges where roads cross rivers: [{a, b: Vector2 ends on the banks, ha, hb}]
## (IslandGen._place_bridges). Empty before version 4.
static func bridges() -> Array:
	if _gen < ISLAND_FINDS:
		return []
	_ensure()
	return _L.get("bridges", [])


## Rivers as polylines from source to mouth. Empty on Ashgrove.
static func rivers() -> Array:
	if _gen == ASHGROVE:
		return []
	_ensure()
	if _gen >= ISLAND:
		return _L.rivers
	return [_L.river]


## Where new characters wash up: beach spots round an island's coast (Vector2 x, z), the first
## being spawn_point(). A version 1 kingdom has one: its spawn plot. Empty on Ashgrove.
static func landings() -> Array:
	if _gen == ASHGROVE:
		return []
	_ensure()
	if _gen >= ISLAND:
		return _L.landings
	return [_L.spawn]


## A landing picked by `key` (an account's name hash, a respawn roll), on the ground. Spreads
## a crowd over every beach. Ashgrove and version 1 always give spawn_point().
static func landing_for(key: int) -> Vector3:
	var all := landings()
	if all.size() <= 1:
		return spawn_point()
	var p: Vector2 = all[absi(key) % all.size()]
	return Vector3(p.x, height(p.x, p.y), p.y)


## "king" or "track" for each of roads(), in the same order. Version 1's are all king's roads.
static func road_kinds() -> Array:
	if _gen == ASHGROVE:
		return []
	_ensure()
	if _gen >= ISLAND:
		return _L.road_kinds
	var out: Array = []
	for r in _L.roads:
		out.append("king")
	return out


## Lakes: [{center: Vector2, radius}]. Empty on Ashgrove.
static func lakes() -> Array:
	if _gen == ASHGROVE:
		return []
	_ensure()
	return _L.lakes


## "coast" (hills on three sides, the sea on one) or "highland" (hills all round).
static func rim() -> String:
	if _gen == ASHGROVE:
		return "valley"
	_ensure()
	return _L.rim


## Where resource nodes go: an ordered Array of {kind, pos: Vector3, rot, scale, starter}.
## Stable for a config, so gameplay can use the index as the node id. Starter ring first.
## Empty on Ashgrove (ResourceNodes keeps its own list there).
static func node_spots() -> Array:
	if _gen == ASHGROVE:
		return []
	_ensure()
	if not _L.has("nodes"):
		_L.nodes = _place_nodes()
	return _L.nodes


## Everything gameplay needs to populate a world, in one Dictionary.
static func placement() -> Dictionary:
	return {
		"config": config(), "spawn": spawn_point(), "ruins": ruin_sites(), "roads": roads(),
		"rivers": rivers(), "lakes": lakes(), "nodes": node_spots(), "rim": rim(),
		"landings": landings(), "road_kinds": road_kinds(),
	}


## Distance in metres from (x, z) to the nearest king's road (capped at ROAD_CAP).
static func road_distance(x: float, z: float) -> float:
	_ensure()
	return _sample(_L.road_d, x, z)


## Distance in metres from (x, z) to the river's centre line (capped at RIVER_CAP).
static func river_distance(x: float, z: float) -> float:
	_ensure()
	return _sample(_L.river_d, x, z)


# ---------------------------------------------------------------------------------------
# Layout: built once per config, in a fixed order (rim, spawn, lakes, river, ruins, roads)

static func _ensure() -> void:
	if not _L.is_empty() or _building:
		return
	_building = true
	_build_layout()
	_building = false
	WorldKeep.store("layout", config(), _L)


## The layout as plain data (no objects), for the client's island file (WorldCache): what
## `_build_layout` made, each noise as its settings. Generator v4's places made the layout
## about 1.3 s of every landing on a 3 km island (v3: 0.17 s), so a return landing reads it
## back with `set_layout` instead. Only what the build made goes in: what fills in lazily
## afterwards (the node spots, LAZY_KEYS) rides in the file under its own key.
static func layout_snapshot() -> Dictionary:
	_ensure()
	var out := {}
	for k in _L:
		if LAZY_KEYS.has(k):
			continue
		var v: Variant = _L[k]
		if v is FastNoiseLite:
			out[k] = {NOISE_TAG: _noise_settings(v)}
		elif v is Object:
			return {} # nothing else in a layout is an object today; never write one we can't read back
		else:
			out[k] = v
	return out


## True once this world's layout is built (or read back).
static func has_layout() -> bool:
	return not _L.is_empty()


## Puts a `layout_snapshot` back as this world's layout, if none is built yet. False (nothing
## changed) when the data isn't a layout for the world in force now. The caller makes sure it
## is this world's and this code's (WorldCache keys its file by both).
static func set_layout(data: Variant) -> bool:
	if not _L.is_empty() or not data is Dictionary:
		return false
	var d: Dictionary = data
	if d.is_empty() or d.get("v") != _gen or not d.get("half") is float or not is_equal_approx(float(d.half), half_size()):
		return false
	var L := {}
	for k in d:
		var v: Variant = d[k]
		if LAZY_KEYS.has(k):
			return false
		if v is Dictionary and (v as Dictionary).has(NOISE_TAG):
			v = _noise_from(v[NOISE_TAG])
			if v == null:
				return false
		L[k] = v
	_L = L
	WorldKeep.store("layout", config(), _L)
	return true


const NOISE_TAG := "__noise" ## marks a noise's settings in a layout snapshot
const LAZY_KEYS := ["nodes"] ## filled into a layout on first use, not by _build_layout


## Every stored setting of a noise (seed, frequency, octaves, and the rest at their values).
static func _noise_settings(n: FastNoiseLite) -> Dictionary:
	var out := {}
	for p in n.get_property_list():
		var name: String = p.name
		if p.usage & PROPERTY_USAGE_STORAGE and not name.begins_with("resource_") and name != "script":
			out[name] = n.get(name)
	return out


static func _noise_from(settings: Variant) -> FastNoiseLite:
	if not settings is Dictionary:
		return null
	var n := FastNoiseLite.new()
	for name in settings:
		var v: Variant = settings[name]
		if v is Object:
			return null
		n.set(name, v)
	return n


static func _noise(seed_off: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = _seed + seed_off
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	if octaves > 1:
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = octaves
	else:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return n


static func _build_layout() -> void:
	var L := {}
	_L = L
	var half := half_size()
	L.half = half
	L.detail = _noise(1, 0.006, 4)
	L.ridge = _noise(2, 0.0025, 1)
	L.uplift = _noise(3, 0.0016, 2)
	L.moist = _noise(4, 0.0032, 2)
	L.wobble = _noise(5, 0.004, 2)
	var dim := int(ceil(_size / RASTER_CELL)) + 1
	L.dim = dim
	L.river_d = _blank_raster(dim, RIVER_CAP)
	L.road_d = _blank_raster(dim, ROAD_CAP)
	L.lakes = []
	L.pads = [] ## [{c: Vector2, r: float, blend: float, h: float}]
	L.river = PackedVector2Array()
	L.roads = []
	L.ruins = []
	L.spawn = Vector2.ZERO
	L.v = _gen
	if _gen >= ISLAND:
		IslandGen.build(L, _seed, _size)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7919 + 17
	# 1. The rim: a coast on one side (most worlds) or hills all round.
	L.rim = "coast" if rng.randf() < 0.6 else "highland"
	var coast_ang := rng.randf() * TAU
	L.coast_dir = Vector2.from_angle(coast_ang) if L.rim == "coast" else Vector2.ZERO
	# 2. Spawn: inland on one side, a quarter turn from the coast, on calm, dry ground.
	var spawn_ang := coast_ang + (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5) + rng.randf_range(-0.4, 0.4)
	L.spawn = _pick_spawn(rng, spawn_ang, half)
	L.spawn_ang = (L.spawn as Vector2).angle()
	var sp: Vector2 = L.spawn
	L.pads.append({"c": sp, "r": SPAWN_FLAT, "blend": SPAWN_BLEND, "h": maxf(_land(sp.x, sp.y), KINGDOM_WATER + 2.0)})
	# 3. Lakes, away from spawn, in low ground.
	_place_lakes(rng, half)
	# 4. The river: from a spring in the rim hills to the sea or the biggest lake.
	_place_river(rng, half)
	# 5. Ruins: the castle on the far side first, then grades 3, 2, 1.
	_place_ruins(rng, half)
	# 6. The king's roads between spawn and every ruin.
	_place_roads(rng, half)


static func _pick_spawn(rng: RandomNumberGenerator, ang: float, half: float) -> Vector2:
	var best := Vector2.from_angle(ang) * half * 0.6
	var best_score := INF
	for i in 24:
		var a := ang + rng.randf_range(-0.9, 0.9)
		var r := half * rng.randf_range(0.5, 0.64)
		var p := Vector2.from_angle(a) * r
		var h := _land(p.x, p.y)
		if h < KINGDOM_WATER + 2.0 or h > 16.0 or _sea(p.x, p.y) > 0.0:
			continue
		var rough := 0.0
		for k in 8:
			var q := p + Vector2.from_angle(TAU * k / 8.0) * 40.0
			rough += absf(_land(q.x, q.y) - h)
		if rough < best_score:
			best_score = rough
			best = p
	return best


static func _place_lakes(rng: RandomNumberGenerator, half: float) -> void:
	var L := _L
	var sp: Vector2 = L.spawn
	var want := rng.randi_range(1, 2) if L.rim == "coast" else rng.randi_range(2, 3)
	var tries := 0
	while L.lakes.size() < want and tries < 200:
		tries += 1
		var big: bool = L.lakes.is_empty() and L.rim == "highland"
		var r := rng.randf_range(48.0, 70.0) if big else rng.randf_range(22.0, 42.0)
		var p := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * half * (0.45 if big else 0.7)
		if p.distance_to(sp) < 150.0 + r or _sea(p.x, p.y) > 0.0:
			continue
		if _land(p.x, p.y) > KINGDOM_WATER + 12.0:
			continue
		var ok := true
		for l in L.lakes:
			if p.distance_to(l.center) < l.radius + r + 60.0:
				ok = false
		if ok:
			L.lakes.append({"center": p, "radius": r})


static func _place_river(rng: RandomNumberGenerator, half: float) -> void:
	var L := _L
	var sp: Vector2 = L.spawn
	var src: Vector2
	var mouth: Vector2
	if L.rim == "coast":
		var ca: float = (L.coast_dir as Vector2).angle()
		src = Vector2.from_angle(ca + PI + rng.randf_range(-0.8, 0.8)) * half * 0.78
		mouth = Vector2.from_angle(ca + rng.randf_range(-0.35, 0.35)) * half * 0.82
	else:
		var lake: Dictionary = L.lakes[0]
		mouth = lake.center
		src = Vector2.from_angle(mouth.angle() + PI + rng.randf_range(-0.9, 0.9)) * half * 0.78
		if src.distance_to(sp) < half * 0.5:
			src = Vector2.from_angle(sp.angle() + PI * 0.6) * half * 0.78
	var length := src.distance_to(mouth)
	var n := maxi(8, int(length / 40.0))
	var dir := (mouth - src) / length
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array()
	var phase := rng.randf() * 1000.0
	for i in n + 1:
		var t := float(i) / n
		var p := src.lerp(mouth, t)
		var off: float = L.wobble.get_noise_2d(phase + t * 900.0, 0.0) * 1.6 * 70.0 * sin(PI * t)
		p += side * off
		# Keep the river off the spawn plot.
		var away := p - sp
		var keep := SPAWN_FLAT + SPAWN_BLEND + RIVER_HALF_WIDTH + 10.0 # clear of the plot's blend
		if away.length() < keep:
			p = sp + away.normalized() * keep
		pts.append(p)
	L.river = pts
	_stamp(L.river_d, pts, RIVER_CAP)


static func _place_ruins(rng: RandomNumberGenerator, half: float) -> void:
	var L := _L
	var sp: Vector2 = L.spawn
	var area := (_size * _size) / (KINGDOM_SIZE_DEFAULT * KINGDOM_SIZE_DEFAULT)
	var plan: Array = [] # [grade, kind]
	for g in [4, 3, 2, 1]:
		var count := maxi(1, int(round(RUIN_COUNTS[g] * area)))
		var pool: Array = RUIN_KINDS[g]
		for i in count:
			var kind: String = pool[i % pool.size()] if i < pool.size() else pool[rng.randi() % pool.size()]
			plan.append([g, kind])
	var id := 0
	for entry in plan:
		var g: int = entry[0]
		var kind: String = entry[1]
		var r: float = RUIN_RADIUS[kind]
		var site := {}
		for attempt in 400:
			var p: Vector2
			if g == 4:
				var spread := 0.7 + attempt / 400.0 * 0.9 # widen if the far side is all water
				var a: float = L.spawn_ang + PI + rng.randf_range(-spread, spread)
				p = Vector2.from_angle(a) * half * rng.randf_range(0.3, 0.6)
			else:
				var band: Array = RUIN_BANDS[g]
				var slack := 1.0 + attempt / 200.0 * 0.25 # widen a little if it's hard
				var d := half * rng.randf_range(band[0] / slack, band[1] * slack)
				p = sp + Vector2.from_angle(rng.randf() * TAU) * d
			if _site_ok(p, r, half):
				site = {"id": id, "kind": kind, "grade": g, "pos": p, "radius": r}
				break
		if site.is_empty():
			continue
		var c: Vector2 = site.pos
		var ph := _land(c.x, c.y)
		# The blend stops short of water, so a pad never fills a river or a lake.
		var blend := clampf(_water_gap(c) - r - 2.0, 6.0, r * 0.8 + 14.0)
		L.pads.append({"c": c, "r": r, "blend": blend, "h": ph})
		site.pos = Vector3(c.x, ph, c.y)
		L.ruins.append(site)
		id += 1


static func _site_ok(p: Vector2, r: float, half: float) -> bool:
	var L := _L
	if maxf(absf(p.x), absf(p.y)) > half * RIM_START - r - 20.0:
		return false
	if _sea(p.x, p.y) > 0.0:
		return false
	var h := _land(p.x, p.y)
	if h < KINGDOM_WATER + 1.5 or h > SNOW_LINE - 10.0:
		return false
	# Room for the pad and at least a short blend before the river or a lake.
	if _water_gap(p) < r + 8.0:
		return false
	for pad in L.pads:
		if p.distance_to(pad.c) < pad.r + r + half * RUIN_GAP:
			return false
	# Not on a cliff: the pad's edge may not sit far above or below its centre.
	for k in 6:
		var q := p + Vector2.from_angle(TAU * k / 6.0) * r
		if absf(_land(q.x, q.y) - h) > 6.0 + r * 0.12:
			return false
	return true


## Metres from p to the nearest river bank or lake shore (capped by RIVER_CAP).
static func _water_gap(p: Vector2) -> float:
	var gap := _sample(_L.river_d, p.x, p.y) - RIVER_HALF_WIDTH - 4.0
	for l in _L.lakes:
		gap = minf(gap, p.distance_to(l.center) - l.radius * 1.15 - 6.0)
	return gap


## Roads: a minimum spanning tree over spawn and the ruins (nearest links first), plus the
## shortest extra link that closes a loop, so a band has two ways home from somewhere.
static func _place_roads(rng: RandomNumberGenerator, half: float) -> void:
	var L := _L
	var sites: Array = [L.spawn]
	for s in L.ruins:
		sites.append(Vector2(s.pos.x, s.pos.z))
	var n := sites.size()
	var linked := {0: true}
	var edges: Array = []
	while linked.size() < n:
		var best := [-1, -1, INF]
		for a in linked.keys():
			for b in n:
				if linked.has(b):
					continue
				var d: float = (sites[a] as Vector2).distance_to(sites[b])
				if d < best[2]:
					best = [a, b, d]
		linked[best[1]] = true
		edges.append([best[0], best[1]])
	var extra := [-1, -1, INF]
	for a in n:
		for b in range(a + 1, n):
			var used := false
			for e in edges:
				if (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a):
					used = true
			var d: float = (sites[a] as Vector2).distance_to(sites[b])
			if not used and d < extra[2] and d < half * 0.9:
				extra = [a, b, d]
	if extra[0] >= 0:
		edges.append([extra[0], extra[1]])
	for e in edges:
		var line := _road_line(rng, sites[e[0]], sites[e[1]])
		L.roads.append(line)
		_stamp(L.road_d, line, ROAD_CAP)


static func _road_line(rng: RandomNumberGenerator, a: Vector2, b: Vector2) -> PackedVector2Array:
	var L := _L
	var length := a.distance_to(b)
	var n := maxi(2, int(length / 24.0))
	var dir := (b - a) / maxf(length, 0.001)
	var side := Vector2(-dir.y, dir.x)
	var phase := rng.randf() * 1000.0
	var pts := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t)
		var off: float = L.wobble.get_noise_2d(0.0, phase + t * length * 0.5) * 1.4 * minf(40.0, length * 0.08) * sin(PI * t)
		p += side * off
		for l in L.lakes:
			var away: Vector2 = p - l.center
			var keep: float = l.radius * 1.2 + 12.0
			if away.length() < keep:
				p = l.center + away.normalized() * keep
		pts.append(p)
	return pts


# ---------------------------------------------------------------------------------------
# Height field pieces

## 0..1: low farmland and meadows near 0, stone hills near 1.
static func _uplift(x: float, z: float) -> float:
	return clampf((_L.uplift as FastNoiseLite).get_noise_2d(x, z) * 0.85 + 0.5, 0.0, 1.0)


## 0..1: how far into the sea (x, z) lies (0 on land). Always 0 on a highland world.
static func _sea(x: float, z: float) -> float:
	var L := _L
	if L.rim != "coast":
		return 0.0
	var t: float = (L.coast_dir as Vector2).dot(Vector2(x, z)) / L.half + (L.wobble as FastNoiseLite).get_noise_2d(x * 0.7, z * 0.7) * 0.06
	return smoothstep(0.55, 0.8, t)


## The land before the flat pads: hills, rim, sea, lakes, river, softened along roads.
static func _land(x: float, z: float) -> float:
	var L := _L
	var half: float = L.half
	var u := _uplift(x, z)
	var detail: float = (L.detail as FastNoiseLite).get_noise_2d(x, z) * (3.0 + 6.0 * u)
	var r := 1.0 - absf((L.ridge as FastNoiseLite).get_noise_2d(x, z))
	var ridge := r * r * r * 24.0 * smoothstep(0.5, 0.85, u)
	var road_k := 1.0 - smoothstep(ROAD_HALF_WIDTH, ROAD_SOFT, _sample(L.road_d, x, z))
	var h := 3.0 + 6.0 * u + (detail + ridge) * (1.0 - 0.85 * road_k)
	# The rim: a rounded square, wobbled, rising to hills.
	var ax := absf(x) / half
	var az := absf(z) / half
	var m := pow(ax * ax * ax * ax + az * az * az * az, 0.25) + (L.wobble as FastNoiseLite).get_noise_2d(x, z) * 0.04
	var e := smoothstep(RIM_START, 0.98, m)
	var sea := _sea(x, z)
	h += e * e * RIM_HEIGHT * (1.0 - sea)
	h = lerpf(h, SEA_DEPTH, sea)
	for l in L.lakes:
		var d: float = Vector2(x, z).distance_to(l.center)
		var rr: float = l.radius * (1.0 + (L.wobble as FastNoiseLite).get_noise_2d(x * 2.0, z * 2.0) * 0.15)
		var k := 1.0 - smoothstep(rr * 0.55, rr * 1.15 + 6.0, d)
		if k > 0.0:
			h = lerpf(h, LAKE_BED, k)
	var rd := _sample(L.river_d, x, z)
	if rd < RIVER_CAP:
		var bank := clampf(10.0 + 0.5 * maxf(h - KINGDOM_WATER, 0.0), 10.0, 40.0)
		var k := 1.0 - smoothstep(RIVER_HALF_WIDTH, RIVER_HALF_WIDTH + bank, rd)
		h = lerpf(h, minf(h, RIVER_BED), k)
	return h


## Flattens the spawn plot and the ruin pads (each to the height its centre had).
static func _pads(x: float, z: float, h: float) -> float:
	if _L.has("pad_grid"): # an island: only the pads that reach this cell, in the same order
		var cell: Vector2i = Vector2i(int(floor(x / PAD_CELL)), int(floor(z / PAD_CELL)))
		for i in _L.pad_grid.get(cell, []):
			var pad: Dictionary = _L.pads[i]
			var d: float = Vector2(x, z).distance_to(pad.c)
			var k := 1.0 - smoothstep(pad.r, pad.r + pad.blend, d)
			if k > 0.0:
				h = lerpf(h, pad.h, k)
		return h
	for pad in _L.pads:
		var d: float = Vector2(x, z).distance_to(pad.c)
		var k := 1.0 - smoothstep(pad.r, pad.r + pad.blend, d)
		if k > 0.0:
			h = lerpf(h, pad.h, k)
	return h


static func _flat_dist(x: float, z: float, p: Vector2) -> float:
	return Vector2(x, z).distance_to(p)


# ---------------------------------------------------------------------------------------
# Distance rasters (river and roads), stamped segment by segment

static func _blank_raster(dim: int, cap: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(dim * dim)
	a.fill(cap)
	return a


static func _stamp(raster: PackedFloat32Array, line: PackedVector2Array, cap: float) -> void:
	var dim: int = _L.dim
	var half: float = _L.half
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var x0 := clampi(int(floor((minf(a.x, b.x) - cap + half) / RASTER_CELL)), 0, dim - 1)
		var x1 := clampi(int(ceil((maxf(a.x, b.x) + cap + half) / RASTER_CELL)), 0, dim - 1)
		var z0 := clampi(int(floor((minf(a.y, b.y) - cap + half) / RASTER_CELL)), 0, dim - 1)
		var z1 := clampi(int(ceil((maxf(a.y, b.y) + cap + half) / RASTER_CELL)), 0, dim - 1)
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 0.0001)
		for gz in range(z0, z1 + 1):
			var pz := gz * RASTER_CELL - half
			for gx in range(x0, x1 + 1):
				var p := Vector2(gx * RASTER_CELL - half, pz)
				var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
				var d := p.distance_to(a + ab * t)
				var idx := gz * dim + gx
				if d < raster[idx]:
					raster[idx] = d


static func _sample(raster: PackedFloat32Array, x: float, z: float) -> float:
	var dim: int = _L.dim
	var half: float = _L.half
	var fx := clampf((x + half) / RASTER_CELL, 0.0, dim - 1.001)
	var fz := clampf((z + half) / RASTER_CELL, 0.0, dim - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * dim + ix
	var top := lerpf(raster[i], raster[i + 1], tx)
	var bot := lerpf(raster[i + dim], raster[i + dim + 1], tx)
	return lerpf(top, bot, tz)


# ---------------------------------------------------------------------------------------
# Resource node spots

static func _place_nodes() -> Array:
	_site_cells = _index_sites()
	_spot_h = PackedFloat64Array()
	_keep_spot_h = true
	var out := _place_nodes_in()
	_keep_spot_h = false
	_spot_h = PackedFloat64Array()
	_site_cells = {}
	return out


static func _place_nodes_in() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 31 + 101
	var out: Array = []
	var grid := {}
	var sp: Vector2 = _L.spawn
	if _gen >= ISLAND:
		_place_landing_rings(out, grid, rng)
	else:
		# The starter ring, on the spawn plot's edge.
		for i in STARTER_KINDS.size():
			for attempt in 30:
				var a := TAU * float(i) / STARTER_KINDS.size() + rng.randf_range(-0.25, 0.25)
				var p := sp + Vector2.from_angle(a) * rng.randf_range(STARTER_MIN, STARTER_MAX)
				if _crowded(grid, p):
					continue
				_add_spot(out, grid, STARTER_KINDS[i], p, rng, true)
				break
	# The wild: a jittered grid; each biome grows its own mix at its own density.
	var half := half_size()
	var step := 12.0
	var cells := int(_size / step)
	# The highest keep chance any biome has, worked out by the same sum as the test below: a
	# roll over it is skipped in every biome, so most cells (about four in five) are decided
	# without reading the ground. The rolls are all drawn first, so the rng, the spots and the
	# node ids stay exactly what they were (test_world_node_place_speed holds them).
	var most := 0.0
	for b in BIOME_DENSITY:
		most = maxf(most, BIOME_DENSITY[b] * step * step / 1000000.0)
	for gz in cells:
		for gx in cells:
			var p := Vector2(-half + (gx + rng.randf()) * step, -half + (gz + rng.randf()) * step)
			var roll := rng.randf()
			var pick := rng.randf()
			if roll > most or open_sea(p.x, p.y):
				continue # kept in no biome, or certainly open sea ("water" grows no nodes)
			var h := height(p.x, p.y)
			var biome := biome_for(p.x, p.y, h)
			if not BIOME_DENSITY.has(biome):
				continue
			# spots per cell = density per km² * cell area
			if roll > BIOME_DENSITY[biome] * step * step / 1000000.0:
				continue
			if not _spot_ok(p, sp, h):
				continue
			var kind := _pick_kind(BIOME_NODES[biome], pick)
			if kind == "" or _crowded(grid, p):
				continue
			_add_spot(out, grid, kind, p, rng, false, h)
	if _gen >= ISLAND:
		_trees_off_sand(out, grid)
	return out


## An island's tree nodes walked off the beach (owner, 2026-11-27): every ash or pine spot
## within SAND_CLEAR of sand moves to the nearest dry, free ground at most 100 m away, keeping
## its place in the list, its kind and its looks. Spots are only ever moved, never added or
## dropped, so node ids stay what they were. Stones and scrub may stay on the sand (rocks and
## beach grass belong there). Draws nothing from the placement rng.
## Inside _place_nodes each spot's height is already known (`_spot_h`, kept at full precision;
## the spot's pos.y is rounded), so the first look for sand reads no ground on high spots and
## only the sand ring on low ones (_near_sand_lazy): the same answer as near_sand.
static func _trees_off_sand(out: Array, grid: Dictionary) -> void:
	var known := _keep_spot_h and _spot_h.size() == out.size()
	for i in out.size():
		var s: Dictionary = out[i]
		if s.kind != "ash" and s.kind != "pine":
			continue
		var p := Vector2(s.pos.x, s.pos.z)
		var near := _near_sand_lazy(p.x, p.y, _spot_h[i]) if known else near_sand(p.x, p.y)
		if not near:
			continue
		var to := _off_sand_spot(p, grid)
		if to == Vector2.INF:
			continue
		_ungrid(grid, p)
		var c := Vector2i(int(floor(to.x / NODE_SPACING)), int(floor(to.y / NODE_SPACING)))
		if not grid.has(c):
			grid[c] = []
		grid[c].append(to)
		s.pos = Vector3(to.x, height(to.x, to.y), to.y)


## The nearest spot to `p` (rings of OFF_SAND_STEP, 16 bearings each) that is clear of the
## sand, other nodes, roads, rivers, locations and the snow; Vector2.INF if none within reach.
static func _off_sand_spot(p: Vector2, grid: Dictionary) -> Vector2:
	var half := half_size() - 8.0
	for step in range(1, OFF_SAND_REACH + 1):
		for i in 16:
			var q := p + Vector2.from_angle(TAU * float(i) / 16.0) * OFF_SAND_STEP * step
			if maxf(absf(q.x), absf(q.y)) > half:
				continue
			# Every check is pure, so the cheap lookups go first and the ground (three height
			# reads and the sand ring) is read only where they pass: the same spot is found.
			if _sample(_L.road_d, q.x, q.y) < ROAD_HALF_WIDTH + 2.5 or _sample(_L.river_d, q.x, q.y) < RIVER_HALF_WIDTH + 4.0:
				continue
			if _on_site(q) or _crowded_but(grid, q, p):
				continue
			var h := height(q.x, q.y)
			if h < KINGDOM_WATER + 1.0 or h > SNOW_LINE:
				continue
			if _near_sand_lazy(q.x, q.y, h):
				continue
			return q
	return Vector2.INF


## `_crowded`, ignoring the spot at `self_p` (the one being moved).
static func _crowded_but(grid: Dictionary, p: Vector2, self_p: Vector2) -> bool:
	var c := Vector2i(int(floor(p.x / NODE_SPACING)), int(floor(p.y / NODE_SPACING)))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for q in grid.get(c + Vector2i(dx, dz), []):
				if q != self_p and p.distance_to(q) < NODE_SPACING:
					return true
	return false


static func _ungrid(grid: Dictionary, p: Vector2) -> void:
	var c := Vector2i(int(floor(p.x / NODE_SPACING)), int(floor(p.y / NODE_SPACING)))
	var cell: Array = grid.get(c, [])
	cell.erase(p)


## `h` is the ground's height at p when the caller has already read it (NAN: read it here).
static func _spot_ok(p: Vector2, sp: Vector2, h: float = NAN) -> bool:
	var half := half_size()
	if maxf(absf(p.x), absf(p.y)) > half - 8.0:
		return false
	if _gen >= ISLAND:
		for q in _L.landings:
			if p.distance_to(q) < SPAWN_CLEAR + STARTER_MAX:
				return false
	elif p.distance_to(sp) < SPAWN_CLEAR + STARTER_MAX:
		return false
	if _sample(_L.road_d, p.x, p.y) < ROAD_HALF_WIDTH + 2.5:
		return false
	if _sample(_L.river_d, p.x, p.y) < RIVER_HALF_WIDTH + 4.0:
		return false
	if _on_site(p):
		return false
	if is_nan(h):
		h = height(p.x, p.y)
	return h > KINGDOM_WATER + 1.0 and h < SNOW_LINE


static func _pick_kind(weights: Dictionary, roll: float) -> String:
	var acc := 0.0
	for k in NODE_KINDS:
		acc += float(weights.get(k, 0.0))
		if roll < acc:
			return k
	return ""


static func _crowded(grid: Dictionary, p: Vector2) -> bool:
	var c := Vector2i(int(floor(p.x / NODE_SPACING)), int(floor(p.y / NODE_SPACING)))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for q in grid.get(c + Vector2i(dx, dz), []):
				if p.distance_to(q) < NODE_SPACING:
					return true
	return false


## `h` is height(p) when the caller has already read it (the same number, so it is not read again).
static func _add_spot(out: Array, grid: Dictionary, kind: String, p: Vector2, rng: RandomNumberGenerator, starter: bool, h := NAN) -> void:
	var c := Vector2i(int(floor(p.x / NODE_SPACING)), int(floor(p.y / NODE_SPACING)))
	if not grid.has(c):
		grid[c] = []
	grid[c].append(p)
	if is_nan(h):
		h = height(p.x, p.y)
	if _keep_spot_h:
		_spot_h.append(h)
	out.append({
		"kind": kind, "pos": Vector3(p.x, h, p.y),
		"rot": rng.randf() * TAU, "scale": rng.randf_range(0.85, 1.2), "starter": starter,
	})


## An island's starter rings: two of each basic kind and a scrub patch just inland of every landing,
## so whoever washes up can start gathering at once.
static func _place_landing_rings(out: Array, grid: Dictionary, rng: RandomNumberGenerator) -> void:
	for q in _L.landings:
		var lp: Vector2 = q
		var inward := ((_L.center as Vector2) - lp).angle()
		for i in STARTER_KINDS.size():
			for attempt in 30:
				var a := inward + (float(i) / (STARTER_KINDS.size() - 1) - 0.5) * PI * 1.1 + rng.randf_range(-0.2, 0.2)
				var p := lp + Vector2.from_angle(a) * rng.randf_range(STARTER_MIN, STARTER_MAX + attempt)
				var h := height(p.x, p.y)
				if h < KINGDOM_WATER + 1.0 or h > SNOW_LINE or _crowded(grid, p):
					continue
				_add_spot(out, grid, STARTER_KINDS[i], p, rng, true, h)
				break


## True when `p` is within a location's radius plus SITE_CLEAR, where no node grows. Generator v4
## has about four times v3's locations (123 on the live seed), and looking at every one for each
## candidate made the node spots about 0.45 s slower to place; while they are placed it reads only
## the locations listed for p's cell (`_site_cells`), with the same sum, so the answer is the same.
static func _on_site(p: Vector2) -> bool:
	var sites: Array = clear_sites() if _site_cells.is_empty() else []
	if not _site_cells.is_empty():
		sites = _site_cells.get(Vector2i(int(floor(p.x / SITE_CELL)), int(floor(p.y / SITE_CELL))), [])
	for s in sites:
		if p.distance_to(Vector2(s.pos.x, s.pos.z)) < s.radius + SITE_CLEAR:
			return true
	return false


## Every location listed under each SITE_CELL cell its cleared disc touches (padded a metre, so
## a spot on a cell's edge never misses one). A grid of plain lists, never stored in the layout.
static func _index_sites() -> Dictionary:
	var grid := {}
	for s in clear_sites():
		var reach: float = s.radius + SITE_CLEAR + 1.0
		var x: float = s.pos.x
		var z: float = s.pos.z
		for cz in range(int(floor((z - reach) / SITE_CELL)), int(floor((z + reach) / SITE_CELL)) + 1):
			for cx in range(int(floor((x - reach) / SITE_CELL)), int(floor((x + reach) / SITE_CELL)) + 1):
				var key := Vector2i(cx, cz)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(s)
	return grid


## A lookup grid of which pads reach each PAD_CELL cell (pad indices in order), so height()
## reads two or three pads instead of every one. Built once the layout's pads are final.
static func _index_pads(L: Dictionary) -> void:
	var grid := {}
	for i in L.pads.size():
		var pad: Dictionary = L.pads[i]
		var reach: float = pad.r + pad.blend
		var c: Vector2 = pad.c
		for cz in range(int(floor((c.y - reach) / PAD_CELL)), int(floor((c.y + reach) / PAD_CELL)) + 1):
			for cx in range(int(floor((c.x - reach) / PAD_CELL)), int(floor((c.x + reach) / PAD_CELL)) + 1):
				var key := Vector2i(cx, cz)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(i)
	L.pad_grid = grid
