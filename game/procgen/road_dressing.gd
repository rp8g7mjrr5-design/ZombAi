class_name RoadDressing
## Generator v4: what stands and lies along the king's roads, so a walk between places passes
## something every minute or two: old milestones, wayside crosses on their steps, a signpost
## snapped and its arms in the grass, a cart wheel left against a stone, the bundles someone
## dropped when they ran. Set back off the verge on alternate sides, never on a bridge, in water,
## by the spawn plot or on a site's pad, and never two within MIN_GAP of each other where roads
## run together.
##
## Client only and pure (WorldGen and the roads alone): nothing to loot, nothing the server needs.
## Version 3 and older have none.

const EVERY := Vector2(95.0, 165.0) ## metres along a road between one and the next
const SET_BACK := 1.6 ## metres past the road's edge
const MIN_GAP := 60.0 ## metres between any two
const SPAWN_CLEAR := 40.0
const KINDS := ["milestone", "wayside_cross", "fallen_signpost", "cart_wheel", "dropped_bundles"]
const WEIGHTS := [4.0, 1.5, 1.5, 1.5, 2.0]
const LAYERS := ["RoadRound", "RoadStone", "RoadThatch", "RoadWood"] ## the chunk layers it draws in

static var _cache: Array = []
static var _cache_key := ""


static func enabled() -> bool:
	return WorldGen.is_island() and WorldGen.gen_version() >= WorldGen.ISLAND_FINDS


## Every dressing: [{kind, pos: Vector2, yaw: float (its front faces the road), seed}]. Cached.
static func spots() -> Array:
	if not enabled():
		return []
	var key := str(WorldGen.config())
	if key == _cache_key:
		return _cache
	_cache = _make_spots()
	_cache_key = key
	return _cache


static func _make_spots() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 6577 + 29
	var out: Array = []
	var sites := WorldGen.ruin_sites()
	var sp := WorldGen.spawn_point()
	var total := 0.0
	for w in WEIGHTS:
		total += w
	var side := 1.0
	for road in WorldGen.roads():
		var line: PackedVector2Array = road
		var next := rng.randf_range(EVERY.x * 0.4, EVERY.y)
		var walked := 0.0
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var seg := a.distance_to(b)
			if seg < 0.01:
				continue
			while walked + seg >= next:
				var t := (next - walked) / seg
				var p := a.lerp(b, t)
				var dir := (b - a) / seg
				next += rng.randf_range(EVERY.x, EVERY.y)
				side = -side
				var at := p + dir.orthogonal() * side * (WorldGen.ROAD_HALF_WIDTH + SET_BACK)
				var roll := rng.randf() * total
				var k := 0
				while k < KINDS.size() - 1 and roll > WEIGHTS[k]:
					roll -= WEIGHTS[k]
					k += 1
				var seed := rng.randi()
				if _ok(at, out, sites, sp):
					# Its front (+z) toward the road: (0, 1).rotated(-yaw) == -side * normal.
					var face := -dir.orthogonal() * side
					out.append({"kind": KINDS[k], "pos": at, "yaw": PI * 0.5 - face.angle(), "seed": seed})
			walked += seg
	return out


static func _ok(p: Vector2, taken: Array, sites: Array, sp: Vector3) -> bool:
	var h := WorldGen.height(p.x, p.y)
	if h < WorldGen.water_level() + 1.0:
		return false
	if Vector2(p.x - sp.x, p.y - sp.z).length() < SPAWN_CLEAR:
		return false
	if WorldGen.river_distance(p.x, p.y) < WorldGen.RIVER_HALF_WIDTH + 4.0:
		return false
	if WorldGen.road_distance(p.x, p.y) < WorldGen.ROAD_HALF_WIDTH + 0.6:
		return false # another road runs right here
	for s in sites:
		if Vector2(p.x - s.pos.x, p.y - s.pos.z).length() < float(s.radius) + 4.0:
			return false
	for o in taken:
		if (o.pos as Vector2).distance_to(p) < MIN_GAP:
			return false
	if not ResourceNodes.near(Vector3(p.x, h, p.y), 2.5).is_empty():
		return false
	return true


## Every part of every dressing: Array of {name, layer, xform, color}, in world space.
static func parts() -> Array:
	var out: Array = []
	for s in spots():
		_dress(out, s)
	return out


static func _dress(out: Array, s: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed)
	var o: Vector2 = s.pos
	var yaw: float = s.yaw
	var base := WorldGen.height(o.x, o.y)
	var turn := Basis(Vector3.UP, yaw)
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		var w := Vector2(local.x, local.z).rotated(-yaw)
		var g := o + w
		out.append({"name": n, "layer": layer, "color": c,
			"xform": Transform3D(turn * tilt * Basis.from_scale(sz), Vector3(g.x, WorldGen.height(g.x, g.y) + local.y, g.y))})
	var stone := RuinKit.STONE.lerp(RuinKit.MOSS, rng.randf_range(0.1, 0.35)).darkened(rng.randf_range(0.0, 0.1))
	match str(s.kind):
		"milestone":
			# A squat post of dressed stone with a rounded head, leaning where the verge gave.
			var lean := Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08))
			put.call("milestone", "RuinStone", lean * Vector3(0.0, 0.45, 0.0), Vector3(0.42, 0.95, 0.3), RuinKit.DRESSED.lerp(RuinKit.MOSS, 0.2).darkened(rng.randf_range(0.0, 0.1)), lean)
			put.call("milestone_head", "RuinRound", lean * Vector3(0.0, 0.93, 0.0), Vector3(0.42, 0.3, 0.3), RuinKit.DRESSED.darkened(0.06), lean * Basis(Vector3.FORWARD, PI * 0.5))
		"wayside_cross":
			# Two worn steps, a tall shaft and its arms; the head broken off on some.
			put.call("cross_step", "RuinStone", Vector3(0.0, 0.15, 0.0), Vector3(1.6, 0.35, 1.6), stone)
			put.call("cross_step", "RuinStone", Vector3(0.0, 0.42, 0.0), Vector3(1.0, 0.3, 1.0), stone.darkened(0.05))
			var broken := rng.randf() < 0.35
			var shaft := 1.3 if broken else 2.1
			put.call("cross_shaft", "RuinStone", Vector3(0.0, 0.57 + shaft * 0.5, 0.0), Vector3(0.24, shaft, 0.22), RuinKit.DRESSED.darkened(rng.randf_range(0.0, 0.08)))
			if broken:
				put.call("cross_head", "RuinStone", Vector3(rng.randf_range(0.8, 1.3), 0.14, rng.randf_range(-0.6, 0.6)), Vector3(0.24, 0.9, 0.22), RuinKit.DRESSED.darkened(0.1),
					Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5))
				put.call("cross_arm", "RuinStone", Vector3(rng.randf_range(0.7, 1.2), 0.1, rng.randf_range(-0.7, 0.7)), Vector3(0.8, 0.2, 0.2), RuinKit.DRESSED.darkened(0.12),
					Basis(Vector3.UP, rng.randf() * TAU))
			else:
				put.call("cross_arm", "RuinStone", Vector3(0.0, 2.25, 0.0), Vector3(0.85, 0.2, 0.2), RuinKit.DRESSED.darkened(rng.randf_range(0.0, 0.08)))
		"fallen_signpost":
			# The post snapped a hand above the grass; the upper part and its two arms lie by it.
			var wood := RuinKit.OLD_TIMBER.darkened(rng.randf_range(0.0, 0.1))
			put.call("sign_stump", "RuinWood", Vector3(0.0, 0.3, 0.0), Vector3(0.16, 0.6, 0.16), wood, Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.1)))
			var fall := rng.randf() * TAU
			var along := Vector3(cos(fall), 0.0, sin(fall))
			put.call("sign_post", "RuinWood", Vector3(0.0, 0.1, 0.0) + along * 1.35, Vector3(0.15, 2.2, 0.15), wood,
				Basis(Vector3.UP, -fall) * Basis(Vector3.BACK, PI * 0.5))
			for k in 2:
				var at := along * rng.randf_range(1.7, 2.6) + along.cross(Vector3.UP) * rng.randf_range(-0.7, 0.7)
				put.call("sign_arm", "RuinWood", at + Vector3(0.0, 0.04, 0.0), Vector3(0.9, 0.05, 0.22), RuinKit.OLD_PLANK.darkened(rng.randf_range(0.0, 0.12)),
					Basis(Vector3.UP, rng.randf() * TAU))
		"cart_wheel":
			# A spoked wheel off a cart, leaning on a stone at the verge.
			put.call("verge_stone", "RuinStone", Vector3(0.0, 0.22, -0.2), Vector3(0.8, 0.5, 0.6), stone, Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)))
			var tilt := Basis(Vector3.RIGHT, PI * 0.5 - 0.35)
			put.call("wheel_rim", "RuinRound", Vector3(0.0, 0.5, 0.25), Vector3(1.1, 0.1, 1.1), RuinKit.OLD_TIMBER.darkened(0.1), tilt)
			put.call("wheel_hub", "RuinRound", Vector3(0.0, 0.5, 0.28), Vector3(0.26, 0.22, 0.26), RuinKit.OLD_TIMBER.darkened(0.18), tilt)
			for k in 3:
				# Across the wheel's face: in the rim's own frame its face is x-z, its axle y.
				put.call("wheel_spoke", "RuinWood", Vector3(0.0, 0.5, 0.25), Vector3(1.0, 0.05, 0.06), RuinKit.OLD_PLANK.darkened(0.1),
					tilt * Basis(Vector3.UP, PI * float(k) / 3.0))
		"dropped_bundles":
			# What someone dropped when they ran: a bedroll, a bundle of cloth, a pack on its side.
			put.call("bundle_roll", "RuinRound", Vector3(rng.randf_range(-0.4, 0.4), 0.16, 0.0), Vector3(0.3, 0.9, 0.3), Palette.BEDROLL.darkened(rng.randf_range(0.05, 0.15)),
				Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5))
			put.call("bundle_cloth", "RuinThatch", Vector3(rng.randf_range(0.5, 0.9), 0.14, rng.randf_range(-0.5, 0.5)), Vector3(0.55, 0.28, 0.45),
				Palette.SAILCLOTH.lerp(Palette.CLOTH[rng.randi() % Palette.CLOTH.size()], 0.3).darkened(rng.randf_range(0.05, 0.15)), Basis(Vector3.UP, rng.randf() * TAU))
			put.call("bundle_pack", "RuinThatch", Vector3(rng.randf_range(-0.9, -0.5), 0.2, rng.randf_range(-0.4, 0.4)), Vector3(0.45, 0.4, 0.3), Palette.LEATHER.lerp(Palette.ROCK, 0.25),
				Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5))


## The "RoadDressing" node WorldBuilder adds: one chunked layer per mesh, drawn to 200 m, from
## the world's plan (`world_plan`), so a return landing reads it from WorldCache's file.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "RoadDressing"
	if not enabled():
		return root
	var layers: Dictionary = world_plan().layers
	var meshes := RuinKit._meshes()
	var keys := layers.keys()
	keys.sort()
	for layer in keys:
		root.add_child(Chunks.build_planned(layer, meshes["Ruin" + str(layer).trim_prefix("Road")], layers[layer], Emberlight.material("solid")))
	return root


## Every part's [xform, color] by chunk layer ("RoadStone", "RoadRound"...), the instances the
## old build drew.
static func layout() -> Dictionary:
	var by_layer := {}
	for p in parts():
		var layer := "Road" + str(p.layer).trim_prefix("Ruin")
		if not by_layer.has(layer):
			by_layer[layer] = []
		by_layer[layer].append([p.xform, p.color])
	return by_layer


## The dressing as plain data, ready to draw: {"spots": `spots()`, "layers": {layer: its
## `Chunks.plan`}}. Walking every road for its spots (a height, river, road and node lookup at
## each try) was about 36 ms of every v4 landing on a 3 km island (Basics 3, measured
## 2026-12-17); a big island keeps this in WorldCache's file instead. The spots ride along so
## anything reading them doesn't walk the roads again.
static func plan() -> Dictionary:
	var layers := {}
	var lay := layout()
	for layer in lay:
		layers[layer] = Chunks.plan(layer, lay[layer])
	return {"spots": spots(), "layers": layers}


static var _world_plan := {}
static var _world_plan_for: Variant = null ## the WorldGen.config() the plan was made for


## The plan of the world in force (`plan`), worked out once per world, or read back from
## WorldCache's file with `set_world_plan`. The dressing comes from the world's config alone (its
## roads, ground, rivers, sites and resource nodes), so a new config plans again.
static func world_plan() -> Dictionary:
	if _world_plan.is_empty() or _world_plan_for != WorldGen.config():
		_world_plan = plan()
		_world_plan_for = WorldGen.config()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now, and its spots with
## it. False (and nothing changed) unless it is whole (`plan_fits`).
static func set_world_plan(p: Variant) -> bool:
	if not plan_fits(p):
		return false
	_world_plan = p
	_world_plan_for = WorldGen.config()
	_cache = p.spots
	_cache_key = str(WorldGen.config())
	return true


## Whether `p` is a whole dressing plan for the world in force: every layer a road layer with its
## buffers whole, every spot a known kind at a point, and nothing at all on a world without the
## dressing or where no spot stands (a cheap check, not a re-roll: the file's key already says the
## same code made it from the same world).
static func plan_fits(p: Variant) -> bool:
	if not p is Dictionary or not p.get("spots") is Array or not p.get("layers") is Dictionary:
		return false
	for layer in p.layers:
		if not layer is String or not LAYERS.has(layer) or not Chunks.plan_ok(p.layers[layer]):
			return false
	for s in p.spots:
		if not s is Dictionary or not KINDS.has(s.get("kind")) or not s.get("pos") is Vector2 or not s.get("yaw") is float or not s.get("seed") is int:
			return false
	if not enabled() and not (p.spots as Array).is_empty():
		return false
	if (p.spots as Array).is_empty() != (p.layers as Dictionary).is_empty():
		return false
	return true


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = null
