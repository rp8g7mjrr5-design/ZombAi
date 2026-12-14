class_name FieldWalls
## Generator v4: the old field walls and hedgerows of the farmland, so the open country reads as
## a kingdom's fields gone wild and not an empty plain (owner 2026-12-07: "I feel like im running
## around in a field of nothing"). A jittered grid of fields, turned to its own angle, laid over
## the island; some of the field edges are kept, and where a kept edge runs through farmland it
## becomes a low dry-stone wall or a hedgerow, broken where a road, river,
## site, spawn plot, resource node or steep ground is, with a gate gap in each run and here and
## there a stretch tumbled.
##
## Pure: built from WorldGen alone, so every client draws the same walls. Where the runs stand
## is plain data in FieldRuns (game/shared), which the server reads only through CountrySpots;
## nothing collides with them (only the camera's own solids, and these are low enough to look
## over). Version 3 and older have none.

const CELL := FieldRuns.CELL
const JITTER := FieldRuns.JITTER
const KEEP := FieldRuns.KEEP
const STONE_STEP := FieldRuns.STONE_STEP
const HEDGE_STEP := 2.1 ## metres per hedge clump
const PROBE := FieldRuns.PROBE
const SPAWN_CLEAR := FieldRuns.SPAWN_CLEAR
const SITE_CLEAR := FieldRuns.SITE_CLEAR
const NODE_CLEAR := 2.2 ## metres round a resource node kept open, so it can be reached
const STEEP := FieldRuns.STEEP
const GATE := FieldRuns.GATE
const TUMBLED := 0.09 ## share of wall stones fallen out of the line
const LAYERS := ["FieldWalls", "Hedges"] ## the chunked layers, in draw order

static var _cache: Array = []
static var _cache_key := ""


static func enabled() -> bool:
	return FieldRuns.enabled()


## Every run: [{kind: "wall"|"hedge", a: Vector2, b: Vector2}], straight pieces of a field edge
## that stand. Cached per world.
static func runs() -> Array:
	if not enabled():
		return []
	var key := str(WorldGen.config())
	if key == _cache_key:
		return _cache
	_cache = _make_runs()
	_cache_key = key
	return _cache


static func _make_runs() -> Array:
	return FieldRuns.make() # the plain data lives in game/shared, so the server can read it


## Every stone and clump as [Transform3D, Color], by layer ("FieldWalls", "Hedges").
static func layout() -> Dictionary:
	var out := {"FieldWalls": [], "Hedges": []}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().get("seed", 0)) * 7349 + 3
	for run in runs():
		if run.kind == "wall":
			_wall(out.FieldWalls, run, rng)
		else:
			_hedge(out.Hedges, run, rng)
	return out


## Whether a stone or clump may stand at `p`: off every resource node (so it can be reached),
## and off the roads and river even between the run's looks.
static func _clear_of_nodes(p: Vector2) -> bool:
	if WorldGen.road_distance(p.x, p.y) < WorldGen.ROAD_HALF_WIDTH + 1.0 or WorldGen.river_distance(p.x, p.y) < WorldGen.RIVER_HALF_WIDTH + 1.5:
		return false
	return ResourceNodes.near(Vector3(p.x, 0.0, p.y), NODE_CLEAR).is_empty()


## A dry-stone wall about knee to thigh high: a broad lower course of rough stones and a
## narrower upper course across their joints, each stone its own size and shade, here and there
## the upper one tumbled out into the grass.
static func _wall(out: Array, run: Dictionary, rng: RandomNumberGenerator) -> void:
	var a: Vector2 = run.a
	var b: Vector2 = run.b
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var yaw := Basis(Vector3.UP, -dir.angle())
	var n := maxi(1, int(round(length / STONE_STEP)))
	var step := length / float(n)
	for i in n:
		var p := a + dir * (step * (float(i) + 0.5))
		if not _clear_of_nodes(p):
			continue
		var h := WorldGen.height(p.x, p.y)
		var c := RuinKit.STONE.lerp(RuinKit.MOSS, rng.randf_range(0.05, 0.3)).darkened(rng.randf_range(0.0, 0.14))
		var low := rng.randf_range(0.45, 0.6)
		var up := rng.randf_range(0.28, 0.42)
		if rng.randf() < TUMBLED:
			var side := Vector2(-dir.y, dir.x) * rng.randf_range(0.8, 1.6) * (-1.0 if rng.randf() < 0.5 else 1.0)
			var q := p + side
			out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3(step * 0.6, 0.4, 0.55)),
				Vector3(q.x, WorldGen.height(q.x, q.y) + 0.12, q.y)), c])
			up = 0.0 # the upper stone is the one in the grass
		# The lower course: broad, set into the turf, each stone its own width and a hair off line.
		out.append([Transform3D(yaw * Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)) * Basis(Vector3.BACK, rng.randf_range(-0.04, 0.04))
			* Basis.from_scale(Vector3(step * rng.randf_range(0.92, 1.04), low, rng.randf_range(0.62, 0.75))), Vector3(p.x, h + low * 0.5 - 0.1, p.y)), c])
		# The upper course: narrower, shorter stones laid across the joints below (half a step on).
		if up > 0.0 and i < n - 1:
			var q := p + dir * step * 0.5
			out.append([Transform3D(yaw * Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08))
				* Basis.from_scale(Vector3(step * rng.randf_range(0.6, 0.95), up, rng.randf_range(0.45, 0.58))), Vector3(q.x, h + low - 0.1 + up * 0.5, q.y)),
				c.lerp(RuinKit.STONE, 0.3).darkened(rng.randf_range(-0.04, 0.06))])


## A hedgerow: clumps of dense, dark leaf, uneven in height and set a little off the line, with
## an old hawthorn standing out of it now and then.
static func _hedge(out: Array, run: Dictionary, rng: RandomNumberGenerator) -> void:
	var a: Vector2 = run.a
	var b: Vector2 = run.b
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var across := Vector2(-dir.y, dir.x)
	var yaw := Basis(Vector3.UP, -dir.angle())
	var n := maxi(1, int(round(length / HEDGE_STEP)))
	var step := length / float(n)
	for i in n:
		var p := a + dir * (step * (float(i) + 0.5)) + across * rng.randf_range(-0.25, 0.25)
		if not _clear_of_nodes(p):
			continue
		var h := WorldGen.height(p.x, p.y)
		var tall := rng.randf_range(1.1, 1.7)
		var c := Palette.SCRUB_LEAF.lerp(Palette.MOSS, 0.4).lerp(Palette.SCRUB_DRY, rng.randf_range(0.0, 0.15)).darkened(rng.randf_range(0.0, 0.12))
		out.append([Transform3D(yaw * Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)) * Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08))
			* Basis.from_scale(Vector3(step + 0.5, tall, rng.randf_range(1.0, 1.4))), Vector3(p.x, h + tall * 0.5 - 0.1, p.y)), c])
		if rng.randf() < 0.07:
			var t := tall + rng.randf_range(1.0, 1.8)
			out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(1.6, t * 0.55, 1.5)),
				Vector3(p.x, h + t - t * 0.27, p.y)), c.darkened(0.06)])


## The "FieldWalls" node WorldBuilder adds: one chunked layer per kind, drawn to 220 m, from
## the world's plan (`world_plan`), so a return landing reads it from WorldCache's file.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "FieldWalls"
	if not enabled():
		return root
	var p := world_plan()
	var meshes := RuinKit._meshes()
	for layer in LAYERS:
		if Chunks.plan_count(p[layer]) == 0:
			continue
		root.add_child(Chunks.build_planned(layer, meshes["RuinStone" if layer == "FieldWalls" else "RuinThatch"], p[layer], Emberlight.material("solid")))
	return root


## The walls as plain data, ready to draw: {"runs": `runs()`, "FieldWalls" and "Hedges": each
## layer's `Chunks.plan`}. Walking every field edge over the ground (about 0.23 s on a 3 km v4
## island), laying about 9,000 stones and clumps (0.1 s) and filling their buffers was about a
## third of a second of every v4 landing (Basics 3); a big island keeps this in WorldCache's file
## instead. The runs ride along because CountryDressing keeps its scatter off them.
static func plan() -> Dictionary:
	var lay := layout()
	var out := {"runs": runs()}
	for layer in LAYERS:
		out[layer] = Chunks.plan(layer, lay[layer])
	return out


static var _world_plan := {}
static var _world_plan_for: Variant = null ## the WorldGen.config() the plan was made for


## The plan of the world in force (`plan`), worked out once per world, or read back from
## WorldCache's file with `set_world_plan`. The walls come from the world's config alone (its
## fields, ground, roads, sites and resource nodes), so a new config plans again.
static func world_plan() -> Dictionary:
	if _world_plan.is_empty() or _world_plan_for != WorldGen.config():
		_world_plan = plan()
		_world_plan_for = WorldGen.config()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now, and its runs with
## it (so CountryDressing doesn't walk the fields again). False (and nothing changed) unless it
## is whole (`plan_fits`).
static func set_world_plan(p: Variant) -> bool:
	if not plan_fits(p):
		return false
	_world_plan = p
	_world_plan_for = WorldGen.config()
	_cache = p.runs
	_cache_key = str(WorldGen.config())
	return true


## Whether `p` is a whole wall plan for the world in force: both layers' buffers whole, every run
## a wall or hedge between two points, and nothing at all on a world without field walls or where
## no run stands (a cheap check, not a re-roll: the file's key already says the same code made
## it from the same world).
static func plan_fits(p: Variant) -> bool:
	if not p is Dictionary or not p.get("runs") is Array:
		return false
	for layer in LAYERS:
		if not Chunks.plan_ok(p.get(layer)):
			return false
	for run in p.runs:
		if not run is Dictionary or not ["wall", "hedge"].has(run.get("kind")) or not run.get("a") is Vector2 or not run.get("b") is Vector2:
			return false
	if not enabled() and not (p.runs as Array).is_empty():
		return false
	if (p.runs as Array).is_empty():
		for layer in LAYERS:
			if Chunks.plan_count(p[layer]) > 0:
				return false
	return true


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = null
