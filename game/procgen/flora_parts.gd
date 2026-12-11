class_name FloraParts
## Flora's parts: what every birch, boulder, flower patch, palm, reed clump and lily bed is drawn
## from, as pure data. Where they grow is the shared roll `FloraSpots` (moved there so the server
## knows where boulders and birches stand: MoveSolids.flora_solids); this file forwards it, so
## Flora, WorldSolids, WorldCache and the tests keep working. Split out of Flora so the island
## cache's key (WorldCache.sources) hashes only the code that rolls the flora, not the code that
## draws it: Flora's build reaches Chunks and Emberlight, and through them half the renderer,
## so every visual change used to throw away every player's island file. Never reach drawing
## code from here (test_client_world_cache.gd checks what the rolls reach).
## Nothing is saved from flora, so changing it never touches player data.

const SEED_OFFSET := FloraSpots.SEED_OFFSET
const NODE_CLEARANCE := FloraSpots.NODE_CLEARANCE
const SPAWN_CLEAR := FloraSpots.SPAWN_CLEAR
const TREE_CLEARANCE := FloraSpots.TREE_CLEARANCE
const SHORE_PROBE := FloraSpots.SHORE_PROBE
const FOREST_MIN := FloraSpots.FOREST_MIN
const FOREST_MAX := FloraSpots.FOREST_MAX
const BIRCHES := FloraSpots.BIRCHES
const BOULDERS := FloraSpots.BOULDERS
const FLOWER_PATCHES := FloraSpots.FLOWER_PATCHES
const MARSH_MIN := FloraSpots.MARSH_MIN
const KINGDOM_MAX_SCALE := FloraSpots.KINGDOM_MAX_SCALE
const KINGDOM_TRIES := FloraSpots.KINGDOM_TRIES
const FLOWERS_PER_PATCH := 12
const PALM_SEGMENTS := 6 ## trunk pieces: each leans a little more than the last, so the trunk curves
const PALM_FRONDS := 11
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


## See FloraSpots.spots: every flora spot, cached; treat it as read-only.
static func spots() -> Array:
	return FloraSpots.spots()


static func generate() -> Array:
	return FloraSpots.generate()


static func is_solid(kind: String) -> bool:
	return FloraSpots.is_solid(kind)


static func scale_for_world() -> float:
	return FloraSpots.scale_for_world()


static func count(kind: String) -> int:
	return FloraSpots.count(kind)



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
