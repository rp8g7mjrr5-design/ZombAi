class_name Flora
## Biome variety: birch groves on the lake shores, mossy boulders in the pine forests,
## wildflower patches in the grassy lowlands, on an island, palms on the sea beaches, and in a
## v3 island's marshes, reed clumps on the wet ground and lily pads on the pools.
## All deterministic from the world seed.
##
## This is a second, independent scatter on its own seed, so the existing forest from
## `Props.scatter` is untouched (same trees in the same places). Flora only fills gaps: it
## keeps clear of resource nodes, of the Spawn Meadow, and of decorative trees and rocks.
##
## The roll (`spots()`, `parts()`, `layout()`: pure data, safe headless) is FloraParts, split
## out like NodeParts so the island cache hashes only rolling code; this file draws it:
## `build()` makes the "Flora" node of MultiMeshes.
## Nothing is saved from flora, so changing it never touches player data.

const QUALITY_SCRIPT := "res://client/quality.gd"
const QUALITY_POLL := 0.5 ## seconds between looks at the Graphics setting


## Draws `d` (0..1) of the wildflowers under a Flora node built by `build()`: Low's 0.5 hides
## half the patches, Medium and High's 1.0 shows them all. Cheap (no rebuild), so it can follow
## the Graphics setting live.
static func apply_density(flora_root: Node, d: float) -> void:
	for l in FloraParts.THINNED:
		var layer := flora_root.get_node_or_null(l)
		if layer == null:
			continue
		for c in layer.get_children():
			var mm := (c as MultiMeshInstance3D).multimesh
			var ranks: PackedFloat32Array = c.get_meta("ranks", PackedFloat32Array())
			var n := FloraParts.shown_count(ranks, d)
			var want := -1 if n >= mm.instance_count else n
			if mm.visible_instance_count != want: # a fresh chunk is already -1 (all): no call
				mm.visible_instance_count = want
	flora_root.set_meta("density", d)


## The client's `Quality.flora_density()`, or 1.0 where the client code isn't there. Loaded by
## path, not by class name, because the server export leaves `client/` out and procgen must
## still parse there.
static func quality_density() -> float:
	if not ResourceLoader.exists(QUALITY_SCRIPT):
		return 1.0
	var q: Script = load(QUALITY_SCRIPT)
	return float(q.call("flora_density"))


## The Flora node WorldBuilder adds, drawn from the world's chunk plan (`world_plan`).
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Flora"
	var plan := world_plan()
	var meshes := _meshes()
	for l in FloraParts.LAYERS:
		# Chunked by area with per-layer draw distances and shadows (see `Chunks`): flowers
		# stop at 90 m and cast no shadow, as before; now per chunk instead of per world.
		var p: Dictionary = plan.layers[l]
		var layer := Chunks.build_planned(l, meshes[l], p, layer_material(l))
		if p.has("ranks"):
			# Each chunk of a thinned layer remembers the rank of every instance it holds (the
			# same order as its buffer), so `apply_density` is one visible count a chunk.
			# `build_planned` adds one chunk a key, in key order, so chunk i is child i (no name
			# made and looked up again for each of about 2,000 flower chunks).
			var ranks: Array = p.ranks
			for i in mini(ranks.size(), layer.get_child_count()):
				layer.get_child(i).set_meta("ranks", ranks[i])
		root.add_child(layer)
	var watch := _QualityWatch.new()
	watch.name = "QualityWatch"
	root.add_child(watch)
	apply_density(root, quality_density())
	return root


## Every flora layer's chunks as plain data, ready to draw (Basics 3: putting 28k parts and
## every wildflower into their chunks' buffers was most of the flora's 0.3 s on a 3 km island):
## {"layers": {layer: Chunks.plan(...), and for the THINNED layers "ranks": each chunk's
## instance ranks, in buffer order}}. Built from `FloraParts`' spots and ranked layout.
static func chunk_plan() -> Dictionary:
	# The flowers' parts all go on the THINNED layers, which come from the ranked layout, so the
	# plain layout skips them (the same instances, about 0.2 s less on a 3 km island).
	var lay := FloraParts.layout(FloraParts.spots().filter(func(sp): return sp.kind != "flowers"))
	# Kept in WorldCache's file on a big island, packed (FloraRankPack): only made into
	# instances here, when the file's chunk plan couldn't be used.
	var ranked := FloraRankPack.unpack(FloraParts.world_ranked())
	var layers := {}
	for l in FloraParts.LAYERS:
		var insts: Array = ranked[l] if ranked.has(l) else lay[l]
		var p := Chunks.plan(l, insts)
		if ranked.has(l):
			var by_chunk := Chunks.split(insts, Chunks.size_of(l)) # (keeps input order, as plan does)
			var ranks: Array = []
			for k in p.keys:
				var r := PackedFloat32Array()
				for inst in by_chunk[k]:
					r.append(inst[2])
				ranks.append(r)
			p.ranks = ranks
		layers[l] = p
	return {"layers": layers}


static var _world_plan := {}
static var _world_plan_for: Array = [] ## [config, spots, ranked] the plan was made from


## The chunk plan of the world in force (`chunk_plan`), worked out once per world (or read
## back from WorldCache's file with `set_world_plan`). Made again if the spots or the ranked
## layout it came from were rolled or read anew.
static func world_plan() -> Dictionary:
	if _world_plan.is_empty() or not _made_from_now():
		_world_plan = chunk_plan()
		_world_plan_for = _now()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now. False (and
## nothing changed) unless it is whole: every layer, every chunk's buffer whole, the flowers'
## ranks a chunk each and as many as the ranked layout's (a cheap check, not a re-roll; the
## file's key already says the same code made it from the same world).
static func set_world_plan(plan: Variant) -> bool:
	if not plan_fits(plan):
		return false
	_world_plan = plan
	_world_plan_for = _now()
	return true


## Whether `plan` is a whole flora plan for the world in force (see `set_world_plan`).
static func plan_fits(plan: Variant) -> bool:
	if not plan is Dictionary or not plan.get("layers") is Dictionary:
		return false
	var ranked := FloraParts.world_ranked() # either shape (FloraRankPack): only counted here
	for l in FloraParts.LAYERS:
		var p: Variant = plan.layers.get(l)
		if not Chunks.plan_ok(p):
			return false
		if not FloraRankPack.has(ranked, l):
			continue
		if not p.get("ranks") is Array or (p.ranks as Array).size() != (p.bufs as Array).size():
			return false
		for i in (p.ranks as Array).size():
			if not p.ranks[i] is PackedFloat32Array or (p.ranks[i] as PackedFloat32Array).size() * 16 != (p.bufs[i] as PackedFloat32Array).size():
				return false
		if Chunks.plan_count(p) != FloraRankPack.count(ranked, l):
			return false
	return true


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = []


static func _now() -> Array:
	return [WorldGen.config(), FloraParts.spots(), FloraParts.world_ranked()]


static func _made_from_now() -> bool:
	if _world_plan_for.size() != 3 or _world_plan_for[0] != WorldGen.config():
		return false
	return is_same(_world_plan_for[1], FloraParts.spots()) and is_same(_world_plan_for[2], FloraParts.world_ranked())


## Follows the Graphics setting while the game runs: when the player picks Low, Medium or
## High in Settings, the wildflowers thin or fill in within half a second, no restart.
class _QualityWatch:
	extends Node
	var _wait := 0.0

	func _process(delta: float) -> void:
		_wait -= delta
		if _wait > 0.0:
			return
		_wait = Flora.QUALITY_POLL
		var d := Flora.quality_density()
		var root := get_parent()
		if root != null and not is_equal_approx(float(root.get_meta("density", -1.0)), d):
			Flora.apply_density(root, d)


static func _meshes() -> Dictionary:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.35
	trunk.bottom_radius = 0.5
	trunk.height = 1.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var band := CylinderMesh.new()
	band.top_radius = 0.5
	band.bottom_radius = 0.5
	band.height = 1.0
	band.radial_segments = 6
	band.rings = 1
	var crown := SphereMesh.new() # tall, narrow birch crowns
	crown.radius = 0.5
	crown.height = 1.0
	crown.radial_segments = 6
	crown.rings = 3
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 6
	rock.rings = 2
	var moss := SphereMesh.new()
	moss.radius = 0.5
	moss.height = 1.0
	moss.radial_segments = 6
	moss.rings = 2
	moss.is_hemisphere = true
	var stem := CylinderMesh.new()
	stem.top_radius = 0.5
	stem.bottom_radius = 0.5
	stem.height = 1.0
	stem.radial_segments = 4
	stem.rings = 1
	var bloom := SphereMesh.new()
	bloom.radius = 0.5
	bloom.height = 1.0
	bloom.radial_segments = 5
	bloom.rings = 2
	var nut := SphereMesh.new()
	nut.radius = 0.5
	nut.height = 1.0
	nut.radial_segments = 5
	nut.rings = 2
	var blade := CylinderMesh.new() # a reed blade: a thin three-sided spike
	blade.top_radius = 0.0
	blade.bottom_radius = 0.5
	blade.height = 1.0
	blade.radial_segments = 3
	blade.rings = 0
	blade.cap_top = false
	blade.cap_bottom = false
	var head := CylinderMesh.new()
	head.top_radius = 0.42
	head.bottom_radius = 0.5
	head.height = 1.0
	head.radial_segments = 4
	head.rings = 0
	var pad := CylinderMesh.new()
	pad.top_radius = 0.5
	pad.bottom_radius = 0.5
	pad.height = 1.0
	pad.radial_segments = 7
	pad.rings = 0
	pad.cap_bottom = false
	# Baked vertex colours (Emberlight): dark at the foot, lighter up the height. Same
	# vertices, so WorldSolids (which reads these meshes) is unchanged.
	return {
		"BirchBark": Emberlight.bake(trunk, 0.40, 1.6),
		"BirchMarks": Emberlight.bake(band, 0.0),
		"BirchCrowns": Emberlight.bake(crown, 0.30),
		"MossRocks": Emberlight.bake(rock, 0.40, 1.5),
		"Moss": Emberlight.bake(moss, 0.20),
		"FlowerStems": Emberlight.bake(stem, 0.30),
		"FlowerBlooms": bloom,
		"PalmTrunks": Emberlight.bake(trunk, 0.18),
		"PalmRings": Emberlight.bake(band, 0.0),
		"PalmFronds": Emberlight.bake(_frond_mesh(), 0.25),
		"PalmNuts": Emberlight.bake(nut, 0.3),
		"ReedBlades": Emberlight.bake(blade, 0.45, 1.4),
		"ReedHeads": Emberlight.bake(head, 0.15),
		"LilyPads": Emberlight.bake(pad, 0.0),
		"LilyBlooms": bloom,
	}


## One palm frond, 1 long (along +Z) and 1 wide, rising a little then drooping: a midrib with
## leaflets hanging either side in a shallow upside-down V, cut in five faceted pieces that
## narrow to the tip. Both faces are built (the shared material culls back faces) so a frond
## seen from underneath, as from the beach, is still there.
static func _frond_mesh() -> ArrayMesh:
	const N := 5
	var widths := [0.12, 0.50, 0.50, 0.40, 0.22, 0.0]
	var spine: Array = []
	var left: Array = []
	var right: Array = []
	for k in N + 1:
		var z := float(k) / N
		var y := 0.30 * z - 0.85 * z * z
		var w: float = widths[k]
		spine.append(Vector3(0, y, z))
		left.append(Vector3(w * 0.5, y - 0.10 * w, z - 0.04 * w))
		right.append(Vector3(-w * 0.5, y - 0.10 * w, z - 0.04 * w))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
		var d := Vector3(0, -0.012, 0) # the underside, a hair below, wound the other way
		st.add_vertex(c + d)
		st.add_vertex(b + d)
		st.add_vertex(a + d)
	for k in N:
		tri.call(spine[k], spine[k + 1], left[k + 1])
		tri.call(spine[k], left[k + 1], left[k])
		tri.call(spine[k], right[k + 1], spine[k + 1])
		tri.call(spine[k], right[k], right[k + 1])
	st.generate_normals()
	return st.commit()


## Which shared Emberlight material each flora layer uses: birch bark and mossy rocks share the
## painted bark and stone materials with the scatter forest; the reeds and the birch crowns
## sway on the world-metre foliage materials (reed_material); the rest share `solid`.
static func layer_material(layer: String) -> ShaderMaterial:
	match layer:
		"ReedBlades", "ReedHeads", "BirchCrowns":
			return reed_material(layer) # the birch crowns bend from their foot like a blade
		"BirchBark", "PalmTrunks":
			return Emberlight.painted("bark")
		"MossRocks":
			return Emberlight.painted("stone")
	return Emberlight.material("solid")


## How far a reed's tip (and a birch crown's top) sways in the wind, in metres (world units,
## whatever its size).
const REED_SWAY := 0.14
## A seed head sits 0.72 of the way up its blade, so it moves as the blade does there (t²).
const REED_HEAD_SWAY := 0.72 * 0.72


## The reeds' own foliage materials: their sway is in world metres (Emberlight `sway_world`),
## because a blade is a unit spike scaled to 9 cm by 2 m, so a mesh-unit sway would barely
## move it sideways. The heads move with the blade at their height, so they never come off.
static func reed_material(layer: String) -> ShaderMaterial:
	var m := Emberlight.material("foliage", "reed_heads" if layer == "ReedHeads" else "reeds")
	m.set_shader_parameter("sway_world", REED_SWAY)
	m.set_shader_parameter("sway_foot", -0.5)
	m.set_shader_parameter("sway_tip", 0.5)
	m.set_shader_parameter("sway_fixed", REED_HEAD_SWAY if layer == "ReedHeads" else -1.0)
	return m
