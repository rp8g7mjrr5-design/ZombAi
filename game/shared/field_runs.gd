class_name FieldRuns
## Where generator v4's old field walls and hedgerows stand, as plain data: the runs the
## field walls draw (game/procgen/field_walls.gd keeps the look, the caches and the client's
## plan). Pure (WorldGen alone) and art-free, so the server can read it too: CountrySpots keeps
## its things clear of the walls, and the server needs those spots (the feeding grounds' packs).

const CELL := 62.0 ## metres: a field's side before jitter
const JITTER := 14.0 ## metres each field corner moves
const KEEP := 0.3 ## share of field edges that ever had a wall or hedge
const STONE_STEP := 1.5 ## metres per wall stone along the run
const PROBE := 6.0 ## metres between ground checks along an edge
const SPAWN_CLEAR := 48.0 ## metres round the spawn plot kept open
const SITE_CLEAR := 4.0 ## metres past a site's pad kept open
const STEEP := 0.75 ## metres of rise over one step past which a run breaks
const GATE := 3.6 ## metres: the gate gap in each run


static func enabled() -> bool:
	return WorldGen.is_island() and WorldGen.gen_version() >= WorldGen.ISLAND_FINDS


## Every run: [{kind: "wall"|"hedge", a: Vector2, b: Vector2}], straight pieces of a field edge
## that stand. Not cached (game/procgen/field_walls.gd caches it for the client, Gloam for the server).
static func make() -> Array:
	var cfg := WorldGen.config()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.seed) * 5113 + 7
	var half := WorldGen.half_size()
	var turn := rng.randf() * PI * 0.5
	var n := int(ceil(half * 2.0 / CELL)) + 2
	# Field corners on a jittered, turned grid.
	var corners := {}
	for i in range(-n / 2 - 1, n / 2 + 2):
		for j in range(-n / 2 - 1, n / 2 + 2):
			var g := Vector2(float(i), float(j)) * CELL + Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER))
			corners[Vector2i(i, j)] = g.rotated(turn)
	var style := FastNoiseLite.new()
	style.seed = int(cfg.seed) + 911
	style.frequency = 1.0 / 420.0
	var sites := WorldGen.ruin_sites()
	var sp := WorldGen.spawn_point()
	var out: Array = []
	var keys := corners.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for k in keys:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var k2: Vector2i = k + d
			if not corners.has(k2):
				continue
			var keep := rng.randf() < KEEP
			var gate_at := rng.randf_range(0.15, 0.85)
			if not keep:
				continue
			var a: Vector2 = corners[k]
			var b: Vector2 = corners[k2]
			if absf(a.x) > half - 20.0 or absf(a.y) > half - 20.0 or absf(b.x) > half - 20.0 or absf(b.y) > half - 20.0:
				continue
			var mid := (a + b) * 0.5
			# Most edges cross no farmland at all: three looks before walking one.
			if not (_farm(a) or _farm(mid) or _farm(b)):
				continue
			var kind := "hedge" if style.get_noise_2d(mid.x, mid.y) > 0.12 else "wall"
			_cut(out, kind, a, b, gate_at, sites, sp)
	return out


## Walks one field edge, keeping the stretches where a `kind` run may stand, minus a gate.
static func _cut(out: Array, kind: String, a: Vector2, b: Vector2, gate_at: float, sites: Array, sp: Vector3) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var steps := maxi(1, int(ceil(length / PROBE)))
	var gate_lo := gate_at * length - GATE * 0.5
	var gate_hi := gate_at * length + GATE * 0.5
	var run_from := -1.0
	var last_ok := -1.0
	var last_h := INF
	for s in steps + 1:
		var t := minf(float(s) * PROBE, length)
		var p := a + dir * t
		var ok := t < gate_lo or t > gate_hi
		if ok:
			ok = _ground_ok(kind, p, last_h, sites, sp)
		last_h = WorldGen.height(p.x, p.y)
		if ok:
			if run_from < 0.0:
				run_from = t
			last_ok = t
		elif run_from >= 0.0:
			_add_run(out, kind, a + dir * run_from, a + dir * last_ok) # ends at its last good look
			run_from = -1.0
	if run_from >= 0.0:
		_add_run(out, kind, a + dir * run_from, a + dir * last_ok)


static func _farm(p: Vector2) -> bool:
	return WorldGen.biome_at(p.x, p.y) == "farmland"


static func _add_run(out: Array, kind: String, a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) >= 4.0:
		out.append({"kind": kind, "a": a, "b": b})


static func _ground_ok(kind: String, p: Vector2, last_h: float, sites: Array, sp: Vector3) -> bool:
	var h := WorldGen.height(p.x, p.y)
	if h < WorldGen.water_level() + 1.2:
		return false
	if is_finite(last_h) and absf(h - last_h) > STEEP * PROBE / STONE_STEP:
		return false
	if WorldGen.biome_at(p.x, p.y) != "farmland":
		return false
	if Vector2(p.x - sp.x, p.y - sp.z).length() < SPAWN_CLEAR:
		return false
	if WorldGen.road_distance(p.x, p.y) < WorldGen.ROAD_HALF_WIDTH + 2.0:
		return false
	if WorldGen.river_distance(p.x, p.y) < WorldGen.RIVER_HALF_WIDTH + 3.0:
		return false
	for s in sites:
		if Vector2(p.x - s.pos.x, p.y - s.pos.z).length() < float(s.radius) + SITE_CLEAR:
			return false
	return true
