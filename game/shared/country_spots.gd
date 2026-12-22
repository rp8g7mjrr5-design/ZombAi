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
const MAX_REACH := 9.0 ## the biggest REACH (the stone circle); make()'s near lists cover it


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
## Each look reads the ground once (WorldGen.height's one IslandGen call, spots only exist on
## islands) and hands it to the biome and the checks, and a spot only measures the sites and
## walls listed for its grid cell (`_near_lists`); every spot the same as the full walk
## (test_world_country_spots_calls, basics 3, builder 2026-12-21).
static func make(walls: Array, only: String = "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7019 + 43
	var half := WorldGen.half_size()
	var n := int(ceil(half * 2.0 / CELL))
	var sites := WorldGen.ruin_sites()
	var sp := WorldGen.spawn_point()
	var L: Dictionary = WorldGen._L # built by spawn_point()
	var water := WorldGen.water_level()
	ResourceNodes.all() # any_near reads the node grid without building it
	var near_sites := _near_lists(n, half, sites.map(func(s: Dictionary) -> Rect2: return Rect2(s.pos.x, s.pos.z, 0.0, 0.0).grow(float(s.radius) + SITE_CLEAR)))
	var near_walls := _near_lists(n, half, walls.map(func(w: Dictionary) -> Rect2: return Rect2(w.a, Vector2.ZERO).expand(w.b).grow(WALL_CLEAR)))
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
			var h := IslandGen.ground(L, p.x, p.y)
			if h < water + 1.0:
				continue
			var table: Array = BY_BIOME.get(IslandGen.biome_for(L, p.x, p.y, h), [])
			if table.is_empty():
				continue
			var kind := _pick(table, roll)
			if only != "" and kind != only:
				continue
			if kind == "scree":
				yaw = _downhill_yaw(p, yaw) # the fan spills down the slope (+z downhill)
			var c := i * n + j
			if _ok_at(L, p, h, water, float(REACH[kind]), _pick_sites(sites, near_sites[c]), sp, _pick_sites(walls, near_walls[c])):
				out.append({"kind": kind, "pos": p, "yaw": yaw, "seed": seed})
	return out


## For each cell of make()'s grid (index i * n + j), the indices of the `rects` (a site's or a
## wall's keep-clear box, before a kind's reach) that come within the biggest reach of it, plus
## a metre of slack. A spot drawn in a cell lies inside the cell, so a site or wall left off its
## list is farther than any kind's reach: it could never turn the spot down.
static func _near_lists(n: int, half: float, rects: Array) -> Array:
	var out: Array = []
	out.resize(n * n)
	for c in n * n:
		out[c] = PackedInt32Array()
	var grow := MAX_REACH + 1.0
	for k in rects.size():
		var r: Rect2 = rects[k].grow(grow)
		var i0 := maxi(0, int(floor((r.position.x + half) / CELL)) - 1)
		var i1 := mini(n - 1, int(floor((r.end.x + half) / CELL)) + 1)
		var j0 := maxi(0, int(floor((r.position.y + half) / CELL)) - 1)
		var j1 := mini(n - 1, int(floor((r.end.y + half) / CELL)) + 1)
		for i in range(i0, i1 + 1):
			for j in range(j0, j1 + 1):
				out[i * n + j].append(k)
	return out


static func _pick_sites(all: Array, idx: PackedInt32Array) -> Array:
	var out: Array = []
	for k in idx:
		out.append(all[k])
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


## Whether a `reach`-wide piece may stand at `p` (ground height `h`). `sites` and `walls` need
## only hold the ones near p (make()'s lists). Every check is pure, so the cheap ones go first.
static func _ok_at(L: Dictionary, p: Vector2, h: float, water: float, reach: float, sites: Array, sp: Vector3, walls: Array) -> bool:
	if Vector2(p.x - sp.x, p.y - sp.z).length() < SPAWN_CLEAR:
		return false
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
		if IslandGen.ground(L, q.x, q.y) < water + 0.6:
			return false
	return not ResourceNodes.any_near(Vector3(p.x, h, p.y), reach + 2.5)


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
