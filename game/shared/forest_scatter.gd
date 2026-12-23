class_name ForestScatter
## Deterministic placement of trees and rocks. Same seed, same forest, on every machine.
## Shared (moved from game/procgen/props.gd, which still forwards as `Props`): the server needs
## where every trunk stands, because trunks stop bodies and arrows (`MoveSolids.tree_solids`).
## No art here: what a tree looks like is WorldBuilder.scatter_parts.


const NODE_CLEARANCE := 3.0 ## no decorative tree or rock this close to a resource node


## Returns an Array of {pos: Vector3, scale: float, kind: "ash"|"pine"|"rock", rot: float}.
## On a generated kingdom (WorldGen gen_version 1) the forest follows the kingdom's biomes
## instead (`_scatter_kingdom`); Ashgrove keeps this exact code path, tree for tree.
## Worked out once per world and count, then cached (the world builder, flora and the camera's
## solids all ask; on a 3 km island each ask cost about 1.7 s). Treat the result as read-only.
static func scatter(count: int = 1800) -> Array:
	var key := [WorldGen.config(), count]
	if _cache_key != key:
		_cache_key = key
		_cache = _scatter_kingdom(count) if WorldGen.is_kingdom() else _scatter_ashgrove(count)
	return _cache.duplicate()


static var _cache: Array = []
static var _cache_key: Array = []


static func _scatter_ashgrove(count: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldDefaults.WORLD_SEED + 7
	var out: Array = []
	var h := WorldDefaults.WORLD_HALF_SIZE - 4.0
	var tries := 0
	while out.size() < count and tries < count * 6:
		tries += 1
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		var y := Terrain.height(x, z)
		if Vector2(x, z).length() < 10.0:
			continue # keep the spawn meadow clear
		if y < Terrain.water_level() + 1.0 or y > 15.0:
			continue
		var slope := absf(Terrain.height(x + 1.0, z) - y) + absf(Terrain.height(x, z + 1.0) - y)
		var r := rng.randf()
		var kind := "rock"
		if slope < 0.8:
			if y > 6.0:
				kind = "pine" if r < 0.8 else "rock"
			else:
				kind = "ash" if r < 0.7 else ("pine" if r < 0.85 else "rock")
		if not ResourceNodes.near(Vector3(x, 0.0, z), NODE_CLEARANCE).is_empty():
			continue # all draws for this spot are done, so skipping never shifts the rest of the forest
		out.append({"pos": Vector3(x, y - 0.1, z), "scale": rng.randf_range(0.7, 1.4), "kind": kind, "rot": rng.randf() * TAU})
	return out


# ---------------------------------------------------------------------------------------
# A generated kingdom (WorldGen gen_version 1)

const KINGDOM_SPAWN_CLEAR := 24.0 ## the spawn plot's flat stays open meadow (WorldGen.SPAWN_FLAT 22 m)
const KINGDOM_ROAD_CLEAR := 2.5 ## metres past the road's edge kept free, so the king's roads read as roads
const KINGDOM_RUIN_CLEAR := 4.0 ## metres past a ruin's pad kept free for the ruin kit
const KINGDOM_DENSITY := 0.55 ## share of Ashgrove's trees per square metre (most land is open)
const KINGDOM_MAX := 9000 ## a hard cap on the decorative forest, whatever the size
## How likely a spot is kept, per biome: forests are thick, fields and moor mostly open.
const KINGDOM_KEEP := {"forest": 1.0, "stone_hills": 0.32, "moor": 0.16, "farmland": 0.10, "pine_hills": 1.0, "marsh": 0.14}
## The most KINGDOM_KEEP keeps of any biome but the two woods (forest, pine_hills): a try whose
## keep roll is at or over this grows only in a wood (test_world_forest_rolls checks it).
const KINGDOM_OPEN_KEEP := 0.32
## The most KINGDOM_KEEP keeps of any biome WorldGen.surely_field allows (farmland, moor, marsh;
## water and shore keep nothing): a try whose keep roll is at or over this never grows on such a
## field (test_world_boulder_skip checks it).
const KINGDOM_FIELD_KEEP := 0.16


## How many decorative trees and rocks a world gets for `count` on Ashgrove: the same on
## Ashgrove, scaled by area (and capped) on a kingdom.
static func count_for_world(count: int = 1800) -> int:
	if not WorldGen.is_kingdom():
		return count
	var area := pow(WorldGen.size_m() / WorldGen.ASHGROVE_SIZE, 2.0)
	return mini(int(count * area * KINGDOM_DENSITY), KINGDOM_MAX)


## The kingdom's forest: thick in forest, a few wind-bent pines and boulders on the stone
## hills, lone trees on moor and old fields; never on water, snow, the spawn plot, the king's
## roads or a ruin's pad. Seeded from the world seed, so every machine grows the same one.
static func _scatter_kingdom(count: int) -> Array:
	var target := count_for_world(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) + 7
	var out: Array = []
	var h := WorldGen.half_size() - 4.0
	var sp := WorldGen.spawn_point()
	var pads := ruin_pads(WorldGen.clear_sites())
	var max_tries := target * 10
	var tries := 0
	TryRuns.warm()
	# An island's tries read its layout straight (`_island_try`): the same looks in fewer calls.
	var look := _island_try if WorldGen.is_island() else _kingdom_try
	# The tries run side by side on the worker threads (TryRuns), a batch at a time: every try's
	# rolls drawn here in the old order, its looks worked anywhere, then kept in order until the
	# forest is full, so it stops on the same try as one thread walking them (same trees).
	var rolls := PackedFloat64Array()
	while out.size() < target and tries < max_tries:
		var n := TryRuns.batch(target - out.size(), out.size(), tries, max_tries - tries)
		rolls.resize(n * ROLLS)
		for i in n:
			rolls[i * ROLLS] = rng.randf_range(-h, h)
			rolls[i * ROLLS + 1] = rng.randf_range(-h, h)
			rolls[i * ROLLS + 2] = rng.randf()
			rolls[i * ROLLS + 3] = rng.randf()
			rolls[i * ROLLS + 4] = rng.randf_range(0.7, 1.4)
			rolls[i * ROLLS + 5] = rng.randf() * TAU
		var found := TryRuns.each(n, look.bind(rolls, sp, pads))
		for it: Variant in found:
			tries += 1
			if it != null:
				out.append(it)
				if out.size() >= target:
					break
	return out


const ROLLS := 6 ## rolls a kingdom try draws: x, z, keep, kind, scale, turn


## The kingdom forest's try `i` (its rolls at `rolls[i * ROLLS]`): the tree or rock it grows, or
## null when a look turns it down. Only reads, so tries run on any thread in any order.
static func _kingdom_try(i: int, rolls: PackedFloat64Array, sp: Vector3, pads: PackedFloat64Array) -> Variant:
	var x := rolls[i * ROLLS]
	var z := rolls[i * ROLLS + 1]
	var keep := rolls[i * ROLLS + 2]
	var r := rolls[i * ROLLS + 3]
	if Vector2(x - sp.x, z - sp.z).length() < KINGDOM_SPAWN_CLEAR:
		return null
	if WorldGen.open_sea(x, z):
		return null # open sea, known without reading the ground (two in five tries on an island)
	if keep >= KINGDOM_OPEN_KEEP:
		if WorldGen.wood_or_field(x, z) == "field":
			return null # kept only in a wood, and no wood grows here: known without reading the ground
	elif keep >= KINGDOM_FIELD_KEEP and WorldGen.surely_field(x, z):
		return null # kept only in a wood or on the stony hills, and neither is here at any height
	var y := Terrain.height(x, z)
	var biome := WorldGen.biome_for(x, z, y)
	if keep >= float(KINGDOM_KEEP.get(biome, 0.0)):
		return null # water, shore, snow, or an open stretch of field and moor
	# Cheapest looks first (the road, then the ruin pads, then the beach ring, which reads
	# the ground up to 17 times); the order never changes which spots are kept.
	if WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + KINGDOM_ROAD_CLEAR:
		return null
	if on_pad(x, z, pads):
		return null
	# The slope's two reads also serve the beach ring's own slope test (near_sand_at).
	var hx := Terrain.height(x + 1.0, z)
	var hz := Terrain.height(x, z + 1.0)
	if WorldGen.near_sand_at(x, z, y, hx, hz):
		return null # no forest tree or rock at the beach's edge (owner, 2026-11-27); palms grow there (Flora)
	var slope := absf(hx - y) + absf(hz - y)
	var kind := "rock"
	if slope < (1.4 if biome == "pine_hills" else 0.8): # pines hold the steep sides of the pine hills
		match biome:
			"forest":
				kind = ("pine" if r < 0.8 else "ash") if y > 16.0 else ("ash" if r < 0.6 else ("pine" if r < 0.9 else "rock"))
			"stone_hills":
				kind = "pine" if r < 0.45 else "rock"
			"moor":
				kind = "rock" if r < 0.55 else "pine"
			"pine_hills":
				kind = "pine" if r < 0.88 else "rock"
			"marsh":
				kind = "snag" if r < 0.55 else "ash" # drowned dead trees and a few alders
			_:
				kind = "ash" if r < 0.75 else "rock"
	if not ResourceNodes.near(Vector3(x, 0.0, z), NODE_CLEARANCE).is_empty():
		return null
	return {"pos": Vector3(x, y - 0.1, z), "scale": rolls[i * ROLLS + 4], "kind": kind, "rot": rolls[i * ROLLS + 5]}


## `_kingdom_try` on an island, in fewer GDScript calls (every call costs about twice as much on
## the worker threads, devlog world 2026-12-18): it reads WorldGen's layout straight through
## IslandGen (`ground`, `biome_for`, `shape`, `wood_or_field`, `surely_field`), samples the road
## raster inline, takes near_sand_at's two quick outs inline and asks `ResourceNodes.any_near`.
## The same looks in the same order, so the same answer for every try
## (test_world_forest_calls holds it to `_kingdom_try`).
static func _island_try(i: int, rolls: PackedFloat64Array, sp: Vector3, pads: PackedFloat64Array) -> Variant:
	var x := rolls[i * ROLLS]
	var z := rolls[i * ROLLS + 1]
	var keep := rolls[i * ROLLS + 2]
	var r := rolls[i * ROLLS + 3]
	if Vector2(x - sp.x, z - sp.z).length() < KINGDOM_SPAWN_CLEAR:
		return null
	var L: Dictionary = WorldGen._L
	if L.has("pad_grid") and IslandGen.shape(L, x, z) >= IslandGen.OPEN_SEA_SHAPE \
			and not L.pad_grid.has(Vector2i(int(floor(x / WorldGen.PAD_CELL)), int(floor(z / WorldGen.PAD_CELL)))):
		return null # WorldGen.open_sea inline
	if keep >= KINGDOM_OPEN_KEEP:
		if IslandGen.wood_or_field(L, x, z) == "field":
			return null
	elif keep >= KINGDOM_FIELD_KEEP and IslandGen.surely_field(L, x, z):
		return null
	var y := IslandGen.ground(L, x, z)
	var biome := IslandGen.biome_for(L, x, z, y)
	if keep >= float(KINGDOM_KEEP.get(biome, 0.0)):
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
	if rd < WorldGen.ROAD_HALF_WIDTH + KINGDOM_ROAD_CLEAR:
		return null
	if on_pad(x, z, pads):
		return null
	var hx := IslandGen.ground(L, x + 1.0, z)
	var hz := IslandGen.ground(L, x, z + 1.0)
	# WorldGen.near_sand_at, its two quick outs inline
	if y <= WorldGen.SAND_HIGH and y - (Vector2(hx - y, hz - y).length() * 1.5 + 0.3) * WorldGen.SAND_CLEAR <= WorldGen.SAND_TOP \
			and WorldGen._sand_within(x, z, y, WorldGen.SAND_CLEAR):
		return null
	var slope := absf(hx - y) + absf(hz - y)
	var kind := "rock"
	if slope < (1.4 if biome == "pine_hills" else 0.8):
		match biome:
			"forest":
				kind = ("pine" if r < 0.8 else "ash") if y > 16.0 else ("ash" if r < 0.6 else ("pine" if r < 0.9 else "rock"))
			"stone_hills":
				kind = "pine" if r < 0.45 else "rock"
			"moor":
				kind = "rock" if r < 0.55 else "pine"
			"pine_hills":
				kind = "pine" if r < 0.88 else "rock"
			"marsh":
				kind = "snag" if r < 0.55 else "ash"
			_:
				kind = "ash" if r < 0.75 else "rock"
	if ResourceNodes.any_near(Vector3(x, 0.0, z), NODE_CLEARANCE):
		return null
	return {"pos": Vector3(x, y - 0.1, z), "scale": rolls[i * ROLLS + 4], "kind": kind, "rot": rolls[i * ROLLS + 5]}


static func _on_ruin(x: float, z: float, ruins: Array) -> bool:
	for site in ruins:
		var c: Vector3 = site.pos
		if Vector2(x - c.x, z - c.z).length() < float(site.radius) + KINGDOM_RUIN_CLEAR:
			return true
	return false


## The ruins' pads as flat numbers (x, z, kept radius, three per ruin) for `on_pad`, which
## answers like `_on_ruin` without reading a Dictionary per ruin: scatters ask it tens of
## thousands of times while a world is built.
static func ruin_pads(ruins: Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for site in ruins:
		var c: Vector3 = site.pos
		out.append(c.x)
		out.append(c.z)
		out.append(float(site.radius) + KINGDOM_RUIN_CLEAR)
	return out


## True when (x, z) is on a ruin's pad: the same answer as `_on_ruin` on the same ruins.
static func on_pad(x: float, z: float, pads: PackedFloat64Array) -> bool:
	var i := 0
	var n := pads.size()
	while i < n:
		var dx := x - pads[i]
		var dz := z - pads[i + 1]
		var r := pads[i + 2]
		if dx * dx + dz * dz < r * r:
			return true
		i += 3
	return false
