class_name CountrySpots
## Where generator v4's things out in the open land stand, as plain data: the spots the
## country dressing draws (game/procgen/country_dressing.gd keeps the look, the caches and the
## client's plan). One chance per cell of a jittered grid, the kind by the ground it falls on;
## never on a road, river, water, the spawn plot, a site's pad, a field wall or a resource node.
## Pure (WorldGen alone) and art-free, so the server can read it: the feeding grounds are where
## a hound pack idles at night (Gloam.feeding_grounds). Version 3 and older have none.

const CELL := 66.0 ## metres: the grid one candidate is drawn from per cell
const KEEP := 0.6 ## share of cells that get one
const SPAWN_CLEAR := 50.0
const SITE_CLEAR := 8.0 ## metres past a site's pad
const WALL_CLEAR := 4.0 ## metres from a field wall or hedge
## What stands where, with weights, by biome. A biome not listed gets nothing.
const BY_BIOME := {
	"farmland": [["haycocks", 4.0], ["scarecrow", 2.0], ["plough", 1.0], ["skeps", 0.6], ["broken_fence", 1.5], ["wayside_cross", 1.2], ["dead_tree", 1.4]], # the tall ones read over the grass
	"moor": [["standing_stone", 3.0], ["barrow", 2.0], ["stone_circle", 0.7], ["boulders", 1.5], ["wayside_cross", 0.5], ["dead_tree", 2.0], ["peat_cuttings", 1.0]],
	"forest": [["fallen_log", 3.0], ["stumps", 2.0], ["dead_tree", 1.0], ["lean_to", 1.2], ["feeding_ground", 1.0]],
	"pine_hills": [["fallen_log", 2.0], ["stumps", 1.5], ["boulders", 1.0], ["standing_stone", 1.0], ["dead_tree", 1.0], ["lean_to", 0.8], ["rock_shelter", 0.6]],
	"stone_hills": [["boulders", 2.5], ["standing_stone", 1.5], ["dead_tree", 1.0], ["rock_shelter", 2.0], ["scree", 1.5]],
	"marsh": [["dead_tree", 2.0], ["fallen_log", 1.0], ["peat_cuttings", 2.5], ["sunk_cart", 1.0]],
}
const KINDS := ["haycocks", "scarecrow", "plough", "skeps", "standing_stone", "barrow", "stone_circle", "dead_tree", "fallen_log",
	"broken_fence", "stumps", "boulders", "wayside_cross", "peat_cuttings", "sunk_cart", "lean_to", "feeding_ground", "rock_shelter", "scree"]
## How far each kind reaches from its spot (metres), for the clearances.
const REACH := {"haycocks": 4.0, "scarecrow": 1.0, "plough": 2.0, "skeps": 1.5, "standing_stone": 1.5,
	"barrow": 6.0, "stone_circle": 9.0, "dead_tree": 2.5, "fallen_log": 4.0,
	"broken_fence": 3.8, "stumps": 4.0, "boulders": 4.0, "wayside_cross": 1.0,
	"peat_cuttings": 4.5, "sunk_cart": 3.0, "lean_to": 3.0, "feeding_ground": 3.5, "rock_shelter": 3.5, "scree": 4.5}


static func enabled() -> bool:
	return WorldGen.is_island() and WorldGen.gen_version() >= WorldGen.ISLAND_FINDS


## Only the spots of `kind`, the same as make(walls) filtered but without checking the other
## kinds' cells (the server's feeding grounds). `walls` is FieldRuns.make() (or its cache).
static func spots_of(kind: String, walls: Array) -> Array:
	if not enabled():
		return []
	return make(walls, kind)


## Every spot: [{kind, pos: Vector2, yaw, seed}] (only `only`'s when given), kept clear of
## `walls` (FieldRuns.make()). Not cached: the country dressing caches it for the client.
static func make(walls: Array, only: String = "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7019 + 43
	var half := WorldGen.half_size()
	var n := int(ceil(half * 2.0 / CELL))
	var sites := WorldGen.ruin_sites()
	var sp := WorldGen.spawn_point()
	var out: Array = []
	for i in n:
		for j in n:
			# Every draw happens whether the cell is kept or not, so cells never shift each other.
			var p := Vector2(-half + (float(i) + rng.randf_range(0.15, 0.85)) * CELL, -half + (float(j) + rng.randf_range(0.15, 0.85)) * CELL)
			var keep := rng.randf() < KEEP
			var roll := rng.randf()
			var yaw := rng.randf() * TAU
			var seed := rng.randi()
			if not keep:
				continue
			var h := WorldGen.height(p.x, p.y)
			if h < WorldGen.water_level() + 1.0:
				continue
			var table: Array = BY_BIOME.get(WorldGen.biome_at(p.x, p.y), [])
			if table.is_empty():
				continue
			var kind := _pick(table, roll)
			if only != "" and kind != only:
				continue
			if kind == "scree":
				yaw = _downhill_yaw(p, yaw) # the fan spills down the slope (+z downhill)
			if _ok(p, float(REACH[kind]), sites, sp, walls):
				out.append({"kind": kind, "pos": p, "yaw": yaw, "seed": seed})
	return out


## The yaw that points a piece's +z down the slope at p; `fallback` where the ground is flat.
static func _downhill_yaw(p: Vector2, fallback: float) -> float:
	var gx := WorldGen.height(p.x + 2.0, p.y) - WorldGen.height(p.x - 2.0, p.y)
	var gz := WorldGen.height(p.x, p.y + 2.0) - WorldGen.height(p.x, p.y - 2.0)
	var down := -Vector2(gx, gz)
	if down.length() < 0.05:
		return fallback
	return atan2(down.x, down.y) # +z of Basis(UP, yaw) is (sin yaw, cos yaw)


static func _pick(table: Array, roll: float) -> String:
	var total := 0.0
	for e in table:
		total += float(e[1])
	var r := roll * total
	for e in table:
		r -= float(e[1])
		if r <= 0.0:
			return str(e[0])
	return str(table[table.size() - 1][0])


static func _ok(p: Vector2, reach: float, sites: Array, sp: Vector3, walls: Array) -> bool:
	if Vector2(p.x - sp.x, p.y - sp.z).length() < SPAWN_CLEAR:
		return false
	# Cheapest first: the sites, then the walls, the roads and rivers, then the ground itself.
	for s in sites:
		if Vector2(p.x - s.pos.x, p.y - s.pos.z).length() < float(s.radius) + SITE_CLEAR + reach:
			return false
	for w in walls:
		if _seg_dist(p, w.a, w.b) < WALL_CLEAR + reach:
			return false
	if WorldGen.road_distance(p.x, p.y) < WorldGen.ROAD_HALF_WIDTH + reach + 2.0:
		return false
	if WorldGen.river_distance(p.x, p.y) < WorldGen.RIVER_HALF_WIDTH + reach + 3.0:
		return false
	for k in 6: # the whole of it on dry land
		var q := p + Vector2.from_angle(TAU * k / 6.0) * reach
		if WorldGen.height(q.x, q.y) < WorldGen.water_level() + 0.6:
			return false
	var h := WorldGen.height(p.x, p.y)
	if not ResourceNodes.near(Vector3(p.x, h, p.y), reach + 2.5).is_empty():
		return false
	return true


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
