class_name BeachProps
## The starting beaches, drawn (BeachGen has the layout; the gatherable pickings are
## NodeProps'): every landmark, the shells, pebbles and wrack on the sand, the tide pools and
## the far wreck out on the water. Islands only; empty elsewhere.
##
## Built like the scatter forest: every part is one instance of a few shared meshes on the
## shared Emberlight materials (planks and poles on the painted bark, rocks on the painted
## stone, bone, cloth and small things on the plain solid; tide-pool water on the Sea), chunked
## by area with a draw distance per layer (Chunks). No new material, a handful of draw calls
## per beach in view, and no meshes made while playing.
##
## Split like NodeProps: `parts()` is pure data (tested headless); `build()` makes the nodes.
## Grounded (art bible pillars 1 and 4): tarred timber gone grey, salt-bleached bone, rusted
## iron, sea-faded canvas; things are broken the way the sea breaks them, half sunk in the sand.

const LAYERS := ["BeachPlanks", "BeachPoles", "BeachBone", "BeachRocks", "BeachCloth", "BeachBits", "BeachPools", "BeachFar"]
## Draw distance per layer, metres (0 = no limit): landmarks as far as node stones, small
## things only up close, the far wreck always (it is the horizon).
const RANGES := {
	"BeachPlanks": 240.0, "BeachPoles": 240.0, "BeachBone": 200.0, "BeachRocks": 160.0,
	"BeachCloth": 160.0, "BeachBits": 70.0, "BeachPools": 120.0, "BeachFar": 0.0,
}
const CHUNK := 128.0
const NO_SHADOW := ["BeachBits", "BeachPools", "BeachFar"]



## Every part of every beach on the island: Array of {layer, xform, color}. Pure.
static func parts() -> Array:
	var out := landing_parts()
	out.append_array(CoastPack.world_parts()) # the rest of the coast, between the landing beaches
	return out


## The landing beaches' parts (`parts()` without the rest of the coast).
static func landing_parts() -> Array:
	var out: Array = []
	for b in BeachGen.all():
		for lm in b.landmarks:
			out.append_array(landmark_parts(lm, b))
		for p in b.pools:
			out.append_array(_pool(p))
		for d in b.deco:
			out.append_array(_deco(d))
		for f in b.far:
			out.append_array(_far_wreck(f))
	for spot in BeachGen.loot_spots():
		if not bool(spot.drawn):
			out.append_array(loot_parts(spot))
	return out


## One landmark's parts. `b` is its beach (BeachGen.beach), for which way the sea is. Laid out
## in shared BeachLandmarks (the server makes them solid), in the palette's colours.
static func landmark_parts(lm: Dictionary, b: Dictionary) -> Array:
	_sync()
	return BeachLandmarks.parts(lm, b)


## Hands BeachLandmarks the colours the beaches are drawn in (once: it lays its parts out in grey
## until then).
static func _sync() -> void:
	if BeachLandmarks.coloured:
		return
	BeachLandmarks.use_colours({
			"BONE": Palette.BONE, "DEAD_FLESH": Palette.DEAD_FLESH, "DRIFTWOOD": Palette.DRIFTWOOD,
			"HULL_WOOD": Palette.HULL_WOOD, "IRON_RUST": Palette.IRON_RUST, "PLANK": Palette.PLANK,
			"ROPE": Palette.ROPE, "SAILCLOTH": Palette.SAILCLOTH, "SAND": Palette.SAND})


## What you can search in a landmark (BeachGen.loot_spots), drawn on the very point gameplay
## fills, in the spot's own frame (+Z its front). Salt-worn like the rest of the beach: a
## tarred sea chest with rusted bands half in the sand, a hessian sack, and a body wrapped in
## sailcloth like the one in the shack, a hand out from under it. No glow (direction 11).
static func loot_parts(spot: Dictionary) -> Array:
	var out: Array = []
	var origin: Vector3 = spot.pos
	var turn := Basis(Vector3.UP, float(spot.rot))
	var put := func(layer: String, local_basis: Basis, local_pos: Vector3, size: Vector3, color: Color) -> void:
		out.append({"layer": layer, "xform": Transform3D(turn * local_basis * Basis.from_scale(size), origin + turn * local_pos), "color": color})
	match str(spot.kind):
		"chest":
			var wood := Palette.HULL_WOOD.lightened(0.1)
			var tilt := Basis(Vector3.FORWARD, 0.08) # settled crooked in the sand
			put.call("BeachPlanks", tilt, Vector3(0, 0.2, 0), Vector3(0.9, 0.48, 0.55), wood)
			put.call("BeachPlanks", tilt, Vector3(0, 0.47, 0), Vector3(0.94, 0.09, 0.59), wood.darkened(0.12)) # the lid
			for x in [-0.3, 0.3]:
				put.call("BeachCloth", tilt, Vector3(x, 0.26, 0), Vector3(0.06, 0.56, 0.6), Palette.IRON_RUST)
			put.call("BeachCloth", tilt, Vector3(0, 0.38, 0.29), Vector3(0.12, 0.13, 0.04), Palette.IRON_RUST.darkened(0.15)) # the hasp
		"sack":
			put.call("BeachBits", Basis(Vector3.FORWARD, 0.25), Vector3(0, 0.22, 0), Vector3(0.55, 0.44, 0.45), Palette.BEDROLL)
			put.call("BeachBits", Basis(Vector3.FORWARD, 1.1), Vector3(0.28, 0.36, 0), Vector3(0.18, 0.2, 0.18), Palette.BEDROLL.darkened(0.08))
		"body":
			# Face down, a scrap of sail over the back: a long low shape, the head, the boots.
			put.call("BeachCloth", Basis(Vector3.FORWARD, 0.06), Vector3(0, 0.13, 0), Vector3(0.58, 0.24, 1.2), Palette.SAILCLOTH.darkened(0.12))
			put.call("BeachCloth", Basis(Vector3.UP, 0.25), Vector3(0.05, 0.03, 0.1), Vector3(1.0, 0.04, 0.9), Palette.SAILCLOTH.darkened(0.05)) # the sail's edge on the sand
			put.call("BeachBits", Basis.IDENTITY, Vector3(0, 0.12, 0.74), Vector3(0.26, 0.22, 0.28), Palette.LEATHER_DARK.lightened(0.08)) # the head, hair dark with the sea
			for sx in [-0.12, 0.12]:
				put.call("BeachCloth", Basis.IDENTITY, Vector3(sx, 0.07, -0.86), Vector3(0.12, 0.14, 0.28), Palette.LEATHER_DARK)
			put.call("BeachCloth", Basis(Vector3.UP, 0.4), Vector3(0.42, 0.05, 0.45), Vector3(0.18, 0.08, 0.1), Palette.DEAD_FLESH)
	return out


# ---------------------------------------------------------------------------------------

## A tide pool: a ring of weed-dark rocks round a still disc of water, a shell or two in it.
static func _pool(p: Dictionary) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.seed)
	var c: Vector3 = p.pos
	var r: float = p.r
	var n := rng.randi_range(6, 9)
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.2, 0.2)
		var s := rng.randf_range(0.5, 0.95)
		var at := c + Vector3(cos(a) * r, 0.08, sin(a) * r)
		var col := Palette.PEBBLE.darkened(0.1 + rng.randf() * 0.12).lerp(Palette.KELP, 0.25 if i % 3 == 0 else 0.0)
		out.append({"layer": "BeachRocks", "xform": Transform3D(Basis(Vector3.UP, a).scaled(Vector3(s * 1.2, s * 0.55, s)), at), "color": col})
	# Alpha 0.2: a still pool, only a faint wet edge, no surf (Sea reads the instance alpha).
	out.append({"layer": "BeachPools", "xform": Transform3D(Basis.from_scale(Vector3(r * 1.9, 1.0, r * 1.9)), c + Vector3(0, 0.1, 0)), "color": Palette.STILL_WATER})
	for i in 2:
		var a := rng.randf() * TAU
		out.append({"layer": "BeachBits", "xform": Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.14, 0.05, 0.11)), c + Vector3(cos(a), 0.02, sin(a)) * r * 0.45), "color": Palette.SHELL})
	return out


static func _deco(d: Dictionary) -> Array:
	var s: float = d.scale
	var b := Basis(Vector3.UP, float(d.rot))
	var p: Vector3 = d.pos
	match str(d.kind):
		"shell":
			return [{"layer": "BeachBits", "xform": Transform3D(b.scaled(Vector3(0.16, 0.06, 0.12) * s), p + Vector3(0, 0.02, 0)), "color": Palette.SHELL.lightened(fmod(float(d.rot), 0.1))}]
		"pebble":
			return [{"layer": "BeachBits", "xform": Transform3D(b.scaled(Vector3(0.22, 0.12, 0.17) * s), p + Vector3(0, 0.03, 0)), "color": Palette.PEBBLE.darkened(fmod(float(d.rot), 0.15))}]
		"wrack":
			return [{"layer": "BeachBits", "xform": Transform3D(b.scaled(Vector3(0.9, 0.05, 0.22) * s), p + Vector3(0, 0.02, 0)), "color": Palette.KELP.darkened(0.1)}]
		_:
			return [{"layer": "BeachBits", "xform": Transform3D(b.scaled(Vector3(0.75, 0.05, 0.05) * s), p + Vector3(0, 0.03, 0)), "color": Palette.DRIFTWOOD}]


## A wreck out on the water, far off: a hull's dark back heeled over and a leaning mast.
static func _far_wreck(f: Dictionary) -> Array:
	var out: Array = []
	var s: float = f.scale
	var b := Basis(Vector3.UP, float(f.rot))
	var p: Vector3 = f.pos
	var c := Palette.HULL_WOOD.darkened(0.25)
	out.append({"layer": "BeachFar", "xform": Transform3D(b * Basis(Vector3.RIGHT, 0.5) * Basis.from_scale(Vector3(16.0, 3.2, 4.2) * s), p + Vector3(0, 0.6, 0)), "color": c})
	out.append({"layer": "BeachFar", "xform": Transform3D(b * Basis(Vector3.BACK, 0.12) * Basis(Vector3.RIGHT, 0.45) * Basis.from_scale(Vector3(5.0, 2.0, 3.6) * s), p + b * Vector3(5.5 * s, 1.6, 0)), "color": c})
	out.append({"layer": "BeachFar", "xform": Transform3D(b * Basis(Vector3.RIGHT, 0.55) * Basis.from_scale(Vector3(0.5, 12.0, 0.5) * s), p + b * Vector3(-1.0 * s, 5.2 * s, 2.6 * s)), "color": c.lightened(0.05)})
	return out


# ---------------------------------------------------------------------------------------

static func meshes() -> Dictionary:
	var box := BoxMesh.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.5
	pole.bottom_radius = 0.5
	pole.height = 1.0
	pole.radial_segments = 6
	pole.rings = 1
	var bone := CylinderMesh.new()
	bone.top_radius = 0.38
	bone.bottom_radius = 0.5
	bone.height = 1.0
	bone.radial_segments = 6
	bone.rings = 1
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 6
	rock.rings = 3
	var bit := SphereMesh.new()
	bit.radius = 0.5
	bit.height = 1.0
	bit.radial_segments = 5
	bit.rings = 2
	var pool := CylinderMesh.new()
	pool.top_radius = 0.5
	pool.bottom_radius = 0.5
	pool.height = 0.02
	pool.radial_segments = 10
	pool.rings = 1
	return {
		"BeachPlanks": Emberlight.bake(box, 0.35),
		"BeachPoles": Emberlight.bake(pole, 0.4, 1.4),
		"BeachBone": Emberlight.bake(bone, 0.3),
		"BeachRocks": Emberlight.bake(rock, 0.4, 1.5),
		"BeachCloth": Emberlight.bake(box, 0.25),
		"BeachBits": Emberlight.bake(bit, 0.2),
		"BeachPools": pool,
		"BeachFar": Emberlight.bake(box, 0.2),
	}


static func layer_material(layer: String) -> Material:
	match layer:
		"BeachPlanks", "BeachPoles":
			return Emberlight.painted("bark")
		"BeachRocks":
			return Emberlight.painted("stone")
		"BeachPools":
			return Sea.material()
		_:
			return Emberlight.material("solid")


## The beaches as one node of chunked layers (empty on a world with no beaches), drawn from the
## world's chunk plan (`world_plan`): on a return landing that is the island file's, so nothing
## is worked out part by part.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Beaches"
	var plan := world_plan()
	var layers: Dictionary = plan.layers
	var any := false
	for l in LAYERS:
		any = any or not (layers[l].keys as Array).is_empty()
	if not any:
		return root
	var ms := meshes()
	var scale := Chunks.quality_range_scale()
	for l in LAYERS:
		var p: Dictionary = layers[l]
		var keys: Array = p.keys
		if keys.is_empty():
			continue
		var layer_node := Node3D.new()
		layer_node.name = l
		var mat := layer_material(l)
		var r := float(RANGES.get(l, 0.0))
		var cut := Chunks.cut_for(r, CHUNK, scale)
		for i in keys.size():
			var k: Vector2i = keys[i]
			var buf: PackedFloat32Array = p.bufs[i]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = ms[l]
			mm.instance_count = buf.size() / 16
			mm.buffer = buf # (copied: a kept plan is never written through)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = Chunks.chunk_name(k)
			mmi.multimesh = mm
			mmi.material_override = mat
			mmi.position = Chunks.centre(k, CHUNK)
			Chunks.set_cut(mmi, r, CHUNK, cut)
			if NO_SHADOW.has(l):
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			layer_node.add_child(mmi)
		root.add_child(layer_node)
	return root


## Every beach layer's chunks as plain data, ready to draw (Basics 3: sorting about 20,000 parts
## into their chunks and filling the buffers was 40 to 53 ms of every return landing on a 3 km
## island): {"layers": {layer: {"keys": sorted chunk keys (Vector2i), "bufs": a
## PackedFloat32Array a chunk (Chunks.instance_buffer, relative to the chunk's centre)}}}, every
## layer in LAYERS (an empty one has no keys). The landing beaches' parts first, then the rest of
## the coast, in the order `parts()` gives them, so each chunk holds the very instances in the
## very slots the parts did.
static func chunk_plan() -> Dictionary:
	var by_layer := {}
	for l in LAYERS:
		by_layer[l] = []
	for p in landing_parts():
		(by_layer[p.layer] as Array).append([p.xform, p.color])
	# The rest of the coast (about 20,000 parts on a 3 km island): straight from the packed
	# arrays when the island's file gave them (CoastPack), so they're never made Dictionaries.
	if CoastPack.held():
		var c := CoastPack.world_packed()
		var lists: Array = []
		for name in c.names:
			lists.append(by_layer[name])
		var layer: PackedByteArray = c.layer
		var colors: PackedColorArray = c.colors
		for i in layer.size():
			(lists[layer[i]] as Array).append([CoastPack.xform(c, i), colors[i]])
	else:
		for p in CoastDress.parts():
			(by_layer[p.layer] as Array).append([p.xform, p.color])
	var layers := {}
	for l in LAYERS:
		var split := Chunks.split(by_layer[l], CHUNK)
		var keys := split.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		var bufs: Array = []
		for k in keys:
			bufs.append(Chunks.instance_buffer(split[k], Chunks.centre(k, CHUNK)))
		layers[l] = {"keys": keys, "bufs": bufs}
	return {"layers": layers}


static var _world_plan := {}
static var _world_plan_for: Array = [] ## [config, beaches, coast] the plan was made from


## The chunk plan of the world in force (`chunk_plan`), worked out once per world, or read back
## from WorldCache's file with `set_world_plan`. Made again if the beaches or the coast it came
## from were rolled or read anew.
static func world_plan() -> Dictionary:
	if _world_plan.is_empty() or not _made_from_now():
		_world_plan = chunk_plan()
		_world_plan_for = _now()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now. False (and nothing
## changed) unless it is whole (`plan_fits`).
static func set_world_plan(plan: Variant) -> bool:
	if not plan_fits(plan):
		return false
	_world_plan = plan
	_world_plan_for = _now()
	return true


## Whether `plan` is a whole beach plan for the world in force: every layer, every chunk's
## buffer whole, and parts in it exactly when this world has beaches (a cheap check, not a
## re-roll: the file's key already says the same code made it from the same world).
static func plan_fits(plan: Variant) -> bool:
	if not plan is Dictionary or not plan.get("layers") is Dictionary:
		return false
	var n := 0
	for l in LAYERS:
		var p: Variant = plan.layers.get(l)
		if not Chunks.plan_ok(p):
			return false
		n += Chunks.plan_count(p)
	var beaches := not BeachGen.all().is_empty()
	return (n > 0) == beaches


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = []


## What a plan is made from, by identity: never rolls anything (the coast is the file's packed
## one when held, otherwise whatever CoastDress has rolled so far).
static func _now() -> Array:
	return [WorldGen.config(), BeachGen.all(), CoastPack._world if CoastPack.held() else CoastDress._parts]


static func _made_from_now() -> bool:
	if _world_plan_for.size() != 3 or _world_plan_for[0] != WorldGen.config():
		return false
	var now := _now()
	return is_same(_world_plan_for[1], now[1]) and is_same(_world_plan_for[2], now[2])
