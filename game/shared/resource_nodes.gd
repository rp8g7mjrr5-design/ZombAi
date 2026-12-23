class_name ResourceNodes
## Where the gatherable things in Ashgrove are: ash trees, pines, stone outcrops and patches
## of scrub (plant fibre; they were glowing ember-sap seeps until the grounded-tools pass,
## owner direction 2026-11-26, and stand at the very same spots). This is the one list of resource nodes. The server will own each node's
## state (depleted or not) and the world stream draws a node prop at each position, so both
## read the same list from here and always agree.
##
## Pure and deterministic: the list depends only on WorldDefaults.WORLD_SEED and Terrain, so
## every machine builds it identically and nothing is stored in the database.
##
## A node's `id` is its index in the list and is PERMANENT once gathering ships (later
## systems will refer to nodes by id). Never reorder or re-roll the list. To add nodes, add
## a new placement pass that appends after the existing ones. tests/unit/test_gameplay_
## resource_nodes.gd pins a fingerprint of the list so an accidental change is caught.

const PLACEMENT_SEED_OFFSET := 101 ## rng seed = WORLD_SEED + this (Props uses + 7)

## What each kind of node gives. `respawn` is real seconds until a depleted node is back.
## `night_only` nodes can only be gathered at night (used by the gathering system, see
## WorldClock.is_night). Amounts and timers are first guesses, tuned once gathering exists.
const KINDS := {
	"ash": {"label": "Ash", "item": "ash_wood", "amount": 2, "respawn": 180.0, "night_only": false},
	"pine": {"label": "Pine", "item": "pine_wood", "amount": 2, "respawn": 180.0, "night_only": false},
	"stone": {"label": "Stone outcrop", "item": "stone", "amount": 2, "respawn": 240.0, "night_only": false, "needs_tool": true},
	"scrub": {"label": "Scrub", "item": "plant_fibre", "amount": 2, "respawn": 240.0, "night_only": false,
		"also": {"berries": 1}},
}
## `also`: items a gather pays on top of `item` (scrub gives a handful of wild berries with its
## fibre: the first food, owner's survival plan 2026-11-27). Not raised by tools.
const KIND_ORDER := ["ash", "pine", "stone", "scrub"]

## The starting beaches' pickings (BeachGen, owner 2026-11-26: "things to collect" on the beach
## you wash up on). All by hand, a little at a time, so the first minute pays out: driftwood off
## the tideline, loose stones you can carry (no rock is broken, so no pickaxe), kelp for fibre
## and planks from a smashed crate. Islands only, appended after every older pass.
const BEACH_KINDS := {
	"driftwood": {"label": "Driftwood", "item": "ash_wood", "amount": 2, "respawn": 300.0, "night_only": false},
	"beach_stones": {"label": "Loose stones", "item": "stone", "amount": 1, "respawn": 300.0, "night_only": false},
	"kelp": {"label": "Kelp", "item": "plant_fibre", "amount": 2, "respawn": 240.0, "night_only": false},
	"wreck_crate": {"label": "Washed-up crate", "item": "pine_wood", "amount": 2, "respawn": 420.0, "night_only": false},
}
const BEACH_ORDER := ["driftwood", "beach_stones", "kelp", "wreck_crate"]

## The old orchards' windfalls (generator v4): apples lying in the grass under a few of the
## live trees, picked up by hand in a moment. Food you find rather than kill or cook, so a
## grade-1 orchard pays the walk even when its crate is empty. Appended after the quarry seams.
const ORCHARD_KINDS := {
	"windfall": {"label": "Windfall apples", "item": "apples", "amount": 2, "respawn": 300.0, "night_only": false},
}
const WINDFALLS_PER_ORCHARD := 4 ## at most; every other live tree, from the first
const WINDFALL_OFFSET := 1.3 ## metres from the trunk, out under the crown

## Stone needs a pickaxe (`needs_tool`, owner direction 2026-11-26: "wooden pick and axe
## first, then stone"): bare hands can't break rock, so your first craft is a wooden pickaxe.
##
## Tier 2: richer nodes a short walk past the meadow that only open to a stone tool (there
## are no levels, owner direction 2026-11-26). A tier-2 node keeps its `kind` (so world draws
## it as the old ash or the rich seam, NodeProps keys its look on kind + "tier") and these
## values replace the kind's own (KINDS) for it. `needs_tool`: you need one of
## Gathering.TOOLS[kind] of at least `min_tool_tier` (Gathering.TOOL_TIER: 1 wood, 2 stone),
## so a stone axe for the old ash and a stone pickaxe for the seam. They give the plain
## material, more of it per blow (the ember heartwood and veinstone they gave are retired).
## `seconds_scale` stretches the gather bar (GatherChannel) a little: a bigger tree, a harder
## rock. `charges` replaces Gathering.CHARGES.
const TIER2 := {
	"ash": {"label": "Old ash", "item": "ash_wood", "amount": 5, "respawn": 300.0,
		"night_only": false, "needs_tool": true, "min_tool_tier": 2, "charges": 4, "seconds_scale": 1.2},
	"stone": {"label": "Rich stone seam", "item": "stone", "amount": 5, "respawn": 360.0,
		"night_only": false, "needs_tool": true, "min_tool_tier": 2, "charges": 4, "seconds_scale": 1.2},
}
## The tier-2 ring: alternating old ashes and rich seams around the meadow, past the starter
## ring and the first wild nodes, so the first goal after your first axe or pickaxe is a
## short walk away and other players working toward it pass each other on the way.
const TIER2_SEED_OFFSET := 211 ## its own rng, so the passes before it never change
const TIER2_RING := ["ash", "stone", "ash", "stone", "ash", "stone", "ash", "stone"]
const TIER2_MIN_RADIUS := 48.0
const TIER2_MAX_RADIUS := 80.0
const TIER2_SPACING := 8.0 ## world asked for room: the old ash is 3 m in radius

## How many of each kind the wild placement pass aims for (it stops early if the terrain
## runs out of suitable spots, which the tests check doesn't happen).
const TARGETS := {"ash": 140, "pine": 110, "stone": 110, "scrub": 30}

const GATHER_RANGE := 3.0 ## metres from a player to a node's centre to gather it
const MIN_SPACING := 6.0 ## no two nodes closer than this
const SPAWN_CLEAR_RADIUS := 12.0 ## the very centre of Spawn Meadow stays empty
const STARTER_MIN_RADIUS := 16.0 ## the starter ring sits on the meadow's edge
const STARTER_MAX_RADIUS := 34.0
const EDGE_MARGIN := 6.0 ## keep nodes this far inside the world border
const MAX_HEIGHT := 22.0 ## nothing grows on the snowy peaks
const CELL := 32.0 ## spatial index cell size in metres

## The starter ring around Spawn Meadow: two of every kind (one patch of scrub) so a new
## player finds everything near spawn and gathers alongside other new players.
const STARTER_KINDS := ["ash", "pine", "stone", "ash", "pine", "stone", "scrub"]

static var _nodes: Array = []
static var _grid: Dictionary = {}
## The WorldGen config the cached list was built for: a new config rebuilds it.
static var _built_for: Dictionary = {}


## Every node, as an Array of {id: int, kind: String, pos: Vector3, rot: float, scale: float,
## tier: int (1, or 2 for the richer, tool-gated ones)}.
## Built once and cached; treat it as read-only.
static func all() -> Array:
	if _nodes.is_empty() or _built_for != WorldGen.config():
		_built_for = WorldGen.config()
		_nodes = generate()
		_grid = _index(_nodes)
	return _nodes


## Drops the cached list (the next all() builds it for the current WorldGen config). all()
## also notices a changed config on its own; this is for tests that want a clean start.
static func reset() -> void:
	_nodes = []
	_grid = {}
	_built_for = {}


static func count() -> int:
	return all().size()


## The node with this id, or an empty Dictionary for an unknown id (ids come from clients
## later, so never trust them).
static func get_by_id(id: int) -> Dictionary:
	var list := all()
	if id < 0 or id >= list.size():
		return {}
	return list[id]


## The kind's own values. For one node, use info(): a tier-2 node has its own.
static func kind_info(kind: String) -> Dictionary:
	return KINDS.get(kind, BEACH_KINDS.get(kind, ORCHARD_KINDS.get(kind, {})))


## Everything about gathering one node: KINDS[kind], with TIER2[kind] over it for a tier-2
## node, plus `tier`. Empty for an empty (unknown) node.
static func info(node: Dictionary) -> Dictionary:
	if node.is_empty():
		return {}
	var out: Dictionary = kind_info(str(node.kind)).duplicate()
	var tier := int(node.get("tier", 1))
	if tier >= 2:
		out.merge(TIER2.get(str(node.kind), {}), true)
	out.tier = tier
	return out


static func info_by_id(id: int) -> Dictionary:
	return info(get_by_id(id))


## True when any node's centre is within `radius` metres of `pos` (horizontal distance): the
## same answer as `not near(pos, radius).is_empty()`, in one call, without building or sorting
## the list or checking the config. For scatters that ask it per try on the worker threads
## (ForestScatter, FloraSpots): `all()` must already be built for this world (TryRuns.warm).
static func any_near(pos: Vector3, radius: float) -> bool:
	var r2 := radius * radius
	var x0 := floori((pos.x - radius) / CELL) # _cell inline
	var z0 := floori((pos.z - radius) / CELL)
	var x1 := floori((pos.x + radius) / CELL)
	var z1 := floori((pos.z + radius) / CELL)
	for cx in range(x0, x1 + 1):
		for cz in range(z0, z1 + 1):
			for id in _grid.get(Vector2i(cx, cz), []):
				var p: Vector3 = _nodes[id].pos
				var dx := p.x - pos.x # _flat_dist2 inline
				var dz := p.z - pos.z
				if dx * dx + dz * dz <= r2:
					return true
	return false


## Nodes whose centre is within `radius` metres of `pos` (horizontal distance), nearest
## first. Pass `kind` to only get that kind.
static func near(pos: Vector3, radius: float, kind: String = "") -> Array:
	all()
	var out: Array = []
	var r2 := radius * radius
	var c0 := _cell(pos.x - radius, pos.z - radius)
	var c1 := _cell(pos.x + radius, pos.z + radius)
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for id in _grid.get(Vector2i(cx, cz), []):
				var n: Dictionary = _nodes[id]
				if kind != "" and n.kind != kind:
					continue
				if _flat_dist2(n.pos, pos) <= r2:
					out.append(n)
	out.sort_custom(func(a, b): return _flat_dist2(a.pos, pos) < _flat_dist2(b.pos, pos))
	return out


## The nearest node to `pos` (optionally of one kind), searching outward up to
## `max_radius`. Empty Dictionary if there is none in range.
static func nearest(pos: Vector3, kind: String = "", max_radius: float = 128.0) -> Dictionary:
	var r := CELL
	while true:
		var found := near(pos, minf(r, max_radius), kind)
		if not found.is_empty():
			return found[0]
		if r >= max_radius:
			return {}
		r *= 2.0
	return {}


## True if a player standing at `player_pos` is close enough to gather node `id`.
static func in_range(id: int, player_pos: Vector3) -> bool:
	var n := get_by_id(id)
	if n.is_empty():
		return false
	return _flat_dist2(n.pos, player_pos) <= GATHER_RANGE * GATHER_RANGE


## Builds the list from scratch for the world WorldGen is configured for. Use all() instead;
## this is public for tests. Ashgrove (gen_version 0) keeps its own three passes and ids
## exactly as before; a generated kingdom takes WorldGen's node spots in their order (index =
## id) and then its own tier-2 ring around the kingdom's spawn.
static func generate() -> Array:
	if WorldGen.is_kingdom():
		return _generate_kingdom()
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldDefaults.WORLD_SEED + PLACEMENT_SEED_OFFSET
	var out: Array = []
	var grid := {}
	_place_starter_ring(rng, out, grid)
	_place_wild(rng, out, grid)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = WorldDefaults.WORLD_SEED + TIER2_SEED_OFFSET
	_place_tier2(rng2, out, grid)
	return out


## Pass 1: the starter ring. Evenly spaced angles with a little jitter, on the flat meadow.
static func _place_starter_ring(rng: RandomNumberGenerator, out: Array, grid: Dictionary) -> void:
	var n := STARTER_KINDS.size()
	for i in n:
		for attempt in 20:
			var ang := TAU * float(i) / n + rng.randf_range(-0.25, 0.25)
			var dist := rng.randf_range(STARTER_MIN_RADIUS, STARTER_MAX_RADIUS)
			var x := cos(ang) * dist
			var z := sin(ang) * dist
			if _too_close(grid, out, x, z):
				continue
			_add(out, grid, STARTER_KINDS[i], x, z, rng)
			break


## Pass 2: the wild. Kind follows the land: ash in the warm lowlands (with the odd patch of
## scrub among them), pine on higher flat ground, stone on steep slopes and ridges.
static func _place_wild(rng: RandomNumberGenerator, out: Array, grid: Dictionary) -> void:
	var placed := {}
	var want := 0
	for k in KIND_ORDER:
		placed[k] = 0
		want += TARGETS[k]
	var h := WorldGen.half_size() - EDGE_MARGIN
	var tries := 0
	var done := 0
	while done < want and tries < want * 40:
		tries += 1
		var x := rng.randf_range(-h, h)
		var z := rng.randf_range(-h, h)
		var roll := rng.randf()
		if Vector2(x, z).length() < STARTER_MAX_RADIUS + MIN_SPACING:
			continue # the meadow keeps only its starter ring
		var y := Terrain.height(x, z)
		if y < Terrain.water_level() + 1.0 or y > MAX_HEIGHT:
			continue
		var kind := _kind_for(y, _slope(x, z, y), roll)
		if placed[kind] >= TARGETS[kind] or _too_close(grid, out, x, z):
			continue
		_add(out, grid, kind, x, z, rng)
		placed[kind] += 1
		done += 1


## Pass 3 (appended 2026-11-23, Milestone 1 part 3): the tier-2 ring. Each node tries
## angles near its slot and distances from TIER2_MIN_RADIUS outward until it finds dry,
## not too steep ground with TIER2_SPACING of room. Appends only: ids before it never move.
static func _place_tier2(rng: RandomNumberGenerator, out: Array, grid: Dictionary) -> void:
	var n := TIER2_RING.size()
	for i in n:
		var kind: String = TIER2_RING[i]
		for attempt in 60:
			var ang := TAU * (float(i) + 0.5) / n + rng.randf_range(-0.3, 0.3)
			var dist := lerpf(TIER2_MIN_RADIUS, TIER2_MAX_RADIUS, minf(1.0, attempt / 40.0)) + rng.randf_range(0.0, 6.0)
			var x := cos(ang) * dist
			var z := sin(ang) * dist
			var y := Terrain.height(x, z)
			if y < Terrain.water_level() + 1.0 or y > MAX_HEIGHT:
				continue
			if kind == "ash" and _slope(x, z, y) > 0.8:
				continue # an old tree stands on fairly level ground
			if _too_close(grid, out, x, z, TIER2_SPACING):
				continue
			_add(out, grid, kind, x, z, rng, 2)
			break


## A generated kingdom (gen_version 1, Phase 1 part 3): every spot WorldGen hands out, in its
## order (starter ring on the spawn plot first, then the wild), then the tier-2 ring around
## the kingdom's spawn, so "an axe opens the old ashes" is a short walk on every world.
## Ids are permanent per config once a world runs on it: never reorder; append new passes.
static func _generate_kingdom() -> Array:
	var out: Array = []
	var grid := {}
	for spot in WorldGen.node_spots():
		var p: Vector3 = spot.pos
		_append(out, grid, str(spot.kind), p, float(spot.rot), float(spot.scale), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) + TIER2_SEED_OFFSET
	var sp := WorldGen.spawn_point()
	var n := TIER2_RING.size()
	for i in n:
		var kind: String = TIER2_RING[i]
		for attempt in 80:
			var ang := TAU * (float(i) + 0.5) / n + rng.randf_range(-0.3, 0.3)
			var dist := lerpf(TIER2_MIN_RADIUS, TIER2_MAX_RADIUS * 1.5, minf(1.0, attempt / 60.0)) + rng.randf_range(0.0, 6.0)
			var x := sp.x + cos(ang) * dist
			var z := sp.z + sin(ang) * dist
			if not _kingdom_ground_ok(x, z, kind):
				continue
			if _too_close(grid, out, x, z, TIER2_SPACING):
				continue
			var rot := rng.randf() * TAU
			var scale := rng.randf_range(0.95, 1.05)
			_append(out, grid, kind, Vector3(x, Terrain.height(x, z), z), rot, scale, 2)
			break
	# The starting beaches' pickings (appended 2026-11-26; islands only): every id before
	# them is exactly as before.
	for spot in BeachGen.nodes():
		_append(out, grid, str(spot.kind), spot.pos, float(spot.rot), float(spot.scale), 1)
	# Generator v4's quarries (appended 2026-12-09, after every older pass): rich seams along
	# the foot of the worked face, so the quarry is where you go for stone once you have a
	# stone pickaxe.
	for spot in quarry_seam_spots():
		_append(out, grid, "stone", spot.pos, float(spot.rot), 1.0, 2)
	# Generator v4's orchard windfalls (appended 2026-12-09, after the quarry seams).
	for spot in windfall_spots():
		_append(out, grid, "windfall", spot.pos, float(spot.rot), float(spot.scale), 1)
	return out


## The ids of the starting beaches' pickings: [first, end) in all(). They were the last pass
## until the quarry seams and windfalls (v4) were appended after them, so read them from here,
## not off the end.
static func beach_range() -> Vector2i:
	var end := all().size() - quarry_seam_spots().size() - windfall_spots().size()
	return Vector2i(end - BeachGen.nodes().size(), end)


## The quarry's rich seams, in the site's own frame: along the foot of its face (+z).
const QUARRY_SEAMS := [Vector2(-3.8, 7.4), Vector2(0.0, 8.9), Vector2(3.8, 7.4)]


## Where generator v4's quarry seams stand: [{pos, rot}], site by site. Empty before v4.
static func quarry_seam_spots() -> Array:
	var out: Array = []
	if not WorldGen.is_island() or WorldGen.gen_version() < WorldGen.ISLAND_FINDS:
		return out
	for s in WorldGen.ruin_sites():
		if str(s.kind) != "quarry":
			continue
		for i in QUARRY_SEAMS.size():
			var local: Vector2 = QUARRY_SEAMS[i]
			out.append({"pos": RuinLayout.to_world(s, local), "rot": float(s.get("rot", 0.0)) + float(i) * 1.3})
	return out


## Dry land below the snow, off the king's roads and the river, not inside a ruin, inside
## the border: where a tier-2 node may stand on a kingdom.
static func _kingdom_ground_ok(x: float, z: float, kind: String) -> bool:
	var lim := WorldGen.half_size() - EDGE_MARGIN
	if absf(x) > lim or absf(z) > lim:
		return false
	var y := Terrain.height(x, z)
	if y < Terrain.water_level() + 1.0 or y > WorldGen.SNOW_LINE:
		return false
	if kind == "ash" and _slope(x, z, y) > 0.8:
		return false
	if WorldGen.is_island() and (kind == "ash" or kind == "pine") and WorldGen.near_sand(x, z):
		return false # no trees on an island's beach (owner, 2026-11-27)
	if WorldGen.road_distance(x, z) < WorldGen.ROAD_HALF_WIDTH + 2.5:
		return false
	if WorldGen.river_distance(x, z) < WorldGen.RIVER_HALF_WIDTH + 4.0:
		return false
	for s in WorldGen.clear_sites():
		if Vector2(x - s.pos.x, z - s.pos.z).length() < float(s.radius) + 6.0:
			return false
	return true


static func _kind_for(y: float, slope: float, roll: float) -> String:
	if slope > 1.0 or y > 12.0:
		return "stone"
	if y > 6.0:
		return "pine" if roll < 0.85 else "stone"
	if roll < 0.12:
		return "scrub"
	return "ash" if roll < 0.9 else "pine"


static func _slope(x: float, z: float, y: float) -> float:
	return absf(Terrain.height(x + 1.0, z) - y) + absf(Terrain.height(x, z + 1.0) - y)


static func _add(out: Array, grid: Dictionary, kind: String, x: float, z: float, rng: RandomNumberGenerator, tier: int = 1) -> void:
	var id := out.size()
	# rot and scale are rolled in this order for every node, so tier 1 rolls as before.
	var rot := rng.randf() * TAU
	var scale := rng.randf_range(0.85, 1.2) if tier == 1 else rng.randf_range(0.95, 1.05)
	out.append({
		"id": id,
		"kind": kind,
		"pos": Vector3(x, Terrain.height(x, z), z),
		"rot": rot,
		"scale": scale,
		"tier": tier,
	})
	var c := _cell(x, z)
	if not grid.has(c):
		grid[c] = []
	grid[c].append(id)


## Adds a node with a known place, turn and size (the kingdom path; _add rolls its own).
static func _append(out: Array, grid: Dictionary, kind: String, pos: Vector3, rot: float, scale: float, tier: int) -> void:
	var id := out.size()
	out.append({
		"id": id, "kind": kind, "pos": pos, "rot": rot, "scale": scale, "tier": tier,
	})
	var c := _cell(pos.x, pos.z)
	if not grid.has(c):
		grid[c] = []
	grid[c].append(id)


static func _too_close(grid: Dictionary, out: Array, x: float, z: float, spacing: float = MIN_SPACING) -> bool:
	var p := Vector3(x, 0.0, z)
	var c := _cell(x, z)
	for cx in range(c.x - 1, c.x + 2):
		for cz in range(c.y - 1, c.y + 2):
			for id in grid.get(Vector2i(cx, cz), []):
				if _flat_dist2(out[id].pos, p) < spacing * spacing:
					return true
	return false


static func _index(list: Array) -> Dictionary:
	var grid := {}
	for n in list:
		var c := _cell(n.pos.x, n.pos.z)
		if not grid.has(c):
			grid[c] = []
		grid[c].append(n.id)
	return grid


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


static func _flat_dist2(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return dx * dx + dz * dz


## A short stable text summary of the whole list (or of its first `upto` nodes), used by the
## tests to notice any change.
static func fingerprint(upto: int = -1) -> String:
	var list := all()
	var n_used := list.size() if upto < 0 else mini(upto, list.size())
	var parts := PackedStringArray()
	for i in n_used:
		var n: Dictionary = list[i]
		parts.append("%d:%s:%.2f:%.2f" % [n.id, n.kind, n.pos.x, n.pos.z])
	return "%d-%s" % [n_used, "\n".join(parts).md5_text()]


## Every tier-2 node (Array of nodes), in id order.
static func tier2() -> Array:
	var out: Array = []
	for n in all():
		if int(n.get("tier", 1)) >= 2:
			out.append(n)
	return out


## One line for the server log.
static func describe() -> String:
	var by_kind := {}
	for n in all():
		by_kind[n.kind] = by_kind.get(n.kind, 0) + 1
	var bits := PackedStringArray()
	for k in KIND_ORDER:
		bits.append("%s %d" % [k, by_kind.get(k, 0)])
	for k in BEACH_ORDER:
		if by_kind.has(k):
			bits.append("%s %d" % [k, by_kind[k]])
	return "%d nodes (%s, %d tier 2)" % [count(), ", ".join(bits), tier2().size()]


## Where generator v4's orchard windfalls lie: [{pos, rot, scale}], orchard by orchard. Every
## other live fruit tree in plan order, up to WINDFALLS_PER_ORCHARD, each a step out from its
## trunk on the side its own seed picks. Empty before v4.
static func windfall_spots() -> Array:
	var out: Array = []
	if not WorldGen.is_island() or WorldGen.gen_version() < WorldGen.ISLAND_FINDS:
		return out
	for s in WorldGen.ruin_sites():
		if str(s.kind) != "old_orchard":
			continue
		var live := 0
		var placed := 0
		for piece in RuinLayout.plan(s).pieces:
			if str(piece.piece) != "fruit_tree" or str(piece.get("state", "")) != "live":
				continue
			live += 1
			if live % 2 == 0 or placed >= WINDFALLS_PER_ORCHARD:
				continue
			var seed_v := int(piece.get("seed", 0))
			var a := float(posmod(seed_v, 6283)) * 0.001
			var local: Vector2 = piece.pos + Vector2.from_angle(a) * WINDFALL_OFFSET * float(piece.get("size", 1.0))
			out.append({"pos": RuinLayout.to_world(s, local), "rot": a + float(s.get("rot", 0.0)),
				"scale": 0.9 + float(posmod(seed_v >> 8, 200)) * 0.001})
			placed += 1
	return out
