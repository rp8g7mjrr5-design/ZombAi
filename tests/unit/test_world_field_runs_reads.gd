extends TestCase
## World stream, basics 3 (fast to load): the field walls' runs with fewer ground reads. Each look
## along a field edge reads the ground once (it used to read it three times: its own height, the
## biome's, and the next look's slope), a corner's height is read once for every edge that meets
## it, and a look only measures the ruin sites whose keep-clear ring reaches its edge. Not one run
## may move by a bit: this holds FieldRuns.make() to a frozen copy of the old walk on three v4
## islands. Puts the world back to Ashgrove.

const CONFIGS := [[1126, 3000.0], [7, 2000.0], [42, 1500.0]]


func test_same_runs_as_the_old_walk() -> void:
	for cfg in CONFIGS:
		WorldGen.configure(cfg[0], cfg[1], WorldGen.ISLAND_FINDS)
		var label := "seed %d %d m" % [cfg[0], cfg[1]]
		check(FieldRuns.enabled(), "%s: v4 has field walls" % label)
		var want := _frozen_make()
		check(want.size() > 50, "%s: many runs compared (%d)" % [label, want.size()])
		check(var_to_bytes(FieldRuns.make()) == var_to_bytes(want), "%s: every run bit for bit the old one" % label)
	WorldGen.reset()


func test_no_walls_where_none_stand() -> void:
	WorldGen.configure(5, 2000.0, WorldGen.ISLAND_HILLS)
	check(not FieldRuns.enabled() and FieldRuns.make().is_empty(), "a v3 island has no field walls, and the walk isn't made")
	WorldGen.reset()
	check(FieldRuns.make().is_empty(), "Ashgrove has no field walls")


# ---- the old walk, frozen (game/shared/field_runs.gd before ws/builder/field-runs-reads) ----

static func _frozen_make() -> Array:
	var cfg := WorldGen.config()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.seed) * 5113 + 7
	var half := WorldGen.half_size()
	var turn := rng.randf() * PI * 0.5
	var n := int(ceil(half * 2.0 / FieldRuns.CELL)) + 2
	# Field corners on a jittered, turned grid.
	var corners := {}
	for i in range(-n / 2 - 1, n / 2 + 2):
		for j in range(-n / 2 - 1, n / 2 + 2):
			var g := Vector2(float(i), float(j)) * FieldRuns.CELL + Vector2(rng.randf_range(-FieldRuns.JITTER, FieldRuns.JITTER), rng.randf_range(-FieldRuns.JITTER, FieldRuns.JITTER))
			corners[Vector2i(i, j)] = g.rotated(turn)
	var style := FastNoiseLite.new()
	style.seed = int(cfg.seed) + 911
	style.frequency = 1.0 / 420.0
	var sites := WorldGen.clear_sites()
	var sp := WorldGen.spawn_point()
	var out: Array = []
	var keys := corners.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for k in keys:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var k2: Vector2i = k + d
			if not corners.has(k2):
				continue
			var keep := rng.randf() < FieldRuns.KEEP
			var gate_at := rng.randf_range(0.15, 0.85)
			if not keep:
				continue
			var a: Vector2 = corners[k]
			var b: Vector2 = corners[k2]
			if absf(a.x) > half - 20.0 or absf(a.y) > half - 20.0 or absf(b.x) > half - 20.0 or absf(b.y) > half - 20.0:
				continue
			var mid := (a + b) * 0.5
			# Most edges cross no farmland at all: three looks before walking one.
			if not (_frozen_farm(a) or _frozen_farm(mid) or _frozen_farm(b)):
				continue
			var kind := "hedge" if style.get_noise_2d(mid.x, mid.y) > 0.12 else "wall"
			_frozen_cut(out, kind, a, b, gate_at, sites, sp)
	return out


## Walks one field edge, keeping the stretches where a `kind` run may stand, minus a gate.
static func _frozen_cut(out: Array, kind: String, a: Vector2, b: Vector2, gate_at: float, sites: Array, sp: Vector3) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var steps := maxi(1, int(ceil(length / FieldRuns.PROBE)))
	var gate_lo := gate_at * length - FieldRuns.GATE * 0.5
	var gate_hi := gate_at * length + FieldRuns.GATE * 0.5
	var run_from := -1.0
	var last_ok := -1.0
	var last_h := INF
	for s in steps + 1:
		var t := minf(float(s) * FieldRuns.PROBE, length)
		var p := a + dir * t
		var ok := t < gate_lo or t > gate_hi
		if ok:
			ok = _frozen_ground_ok(kind, p, last_h, sites, sp)
		last_h = WorldGen.height(p.x, p.y)
		if ok:
			if run_from < 0.0:
				run_from = t
			last_ok = t
		elif run_from >= 0.0:
			_frozen_add_run(out, kind, a + dir * run_from, a + dir * last_ok) # ends at its last good look
			run_from = -1.0
	if run_from >= 0.0:
		_frozen_add_run(out, kind, a + dir * run_from, a + dir * last_ok)


static func _frozen_farm(p: Vector2) -> bool:
	return WorldGen.biome_at(p.x, p.y) == "farmland"


static func _frozen_add_run(out: Array, kind: String, a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) >= 4.0:
		out.append({"kind": kind, "a": a, "b": b})


static func _frozen_ground_ok(kind: String, p: Vector2, last_h: float, sites: Array, sp: Vector3) -> bool:
	var h := WorldGen.height(p.x, p.y)
	if h < WorldGen.water_level() + 1.2:
		return false
	if is_finite(last_h) and absf(h - last_h) > FieldRuns.STEEP * FieldRuns.PROBE / FieldRuns.STONE_STEP:
		return false
	if WorldGen.biome_at(p.x, p.y) != "farmland":
		return false
	if Vector2(p.x - sp.x, p.y - sp.z).length() < FieldRuns.SPAWN_CLEAR:
		return false
	if WorldGen.road_distance(p.x, p.y) < WorldGen.ROAD_HALF_WIDTH + 2.0:
		return false
	if WorldGen.river_distance(p.x, p.y) < WorldGen.RIVER_HALF_WIDTH + 3.0:
		return false
	for s in sites:
		if Vector2(p.x - s.pos.x, p.y - s.pos.z).length() < float(s.radius) + FieldRuns.SITE_CLEAR:
			return false
	return true
