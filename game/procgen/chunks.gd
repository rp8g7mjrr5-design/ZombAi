class_name Chunks
## Chunked instancing (art bible section 7, "Draw less"). One MultiMesh spanning the whole
## 512 m world can never be culled: the camera draws all of it, and every shadow cascade draws
## all of it again. `Chunks.build` splits one layer's instances into square chunks by area
## (each its own MultiMeshInstance3D under one Node3D named after the layer), so the camera
## and the shadow passes skip chunks they can't see, and a per-layer `visibility_range_end`
## lets distant chunks fade into the haze.
##
## Never moves a prop: every instance keeps its exact transform and colour, only which
## MultiMesh holds it changes (unit test compares). Pure layout (`split`) is separate from
## node building so tests can check it headless.

const SIZE := 128.0 ## metres per chunk side for trees (see CHUNK_SIZES for the small layers)

## Per-layer draw distance in metres (art bible: flowers 90 m, props about 160 m, trees about
## 300 m; past that the haze is nearly solid). 0 = no limit. Layers not listed have no limit.
const RANGES := {
	# the open land's landmarks (v4, CountryDressing): stones and haycocks read from far off
	"CountryStone": 280.0, "CountryThatch": 240.0, "CountryCone": 240.0, "CountryRound": 240.0, "CountryWood": 180.0,
	# scatter forest
	"Trunks": 300.0, "AshCrowns": 300.0, "PineTiers": 300.0, "Rocks": 160.0,
	# flora
	"BirchBark": 300.0, "BirchCrowns": 300.0, "BirchMarks": 160.0,
	"MossRocks": 160.0, "Moss": 160.0, "FlowerStems": 90.0, "FlowerBlooms": 90.0,
	"PalmTrunks": 300.0, "PalmFronds": 300.0, "PalmRings": 160.0, "PalmNuts": 160.0,
	"ReedBlades": 160.0, "ReedHeads": 120.0, "LilyPads": 120.0, "LilyBlooms": 90.0,
	# road dressing (v4): milestones, wayside crosses and what lies by the verge
	"RoadStone": 200.0, "RoadWood": 160.0, "RoadRound": 160.0, "RoadThatch": 120.0,
	# the roads' cart ruts (RoadRuts): flat and thin, gone into the haze well before the road is
	"RoadRuts": 140.0,
	# field walls and hedgerows (v4): low, so they go into the haze before the trees do
	"FieldWalls": 220.0, "Hedges": 260.0,
}

## Chunk side per layer when it differs from SIZE (an island's forest and flora:
## ISLAND_CHUNK_SIZES; ask `size_of`). Visibility range is measured to a chunk, not
## to each prop, so the cut is padded by half the chunk's diagonal (`cut_of`): nothing closer than
## its layer's range ever disappears. Short ranges get small chunks so that padding stays small;
## trees get big ones because every chunk is a draw call in the main pass and in each shadow
## cascade (2026-11-23 spawn shot: 64 m everywhere cut primitives to 525k but cost 326 draw
## calls, over the 300 budget; 128 m trees with smaller chunks for the small layers fit both).
const CHUNK_SIZES := {
	"Rocks": 64.0, "BirchMarks": 64.0, "MossRocks": 64.0, "Moss": 64.0,
	"FlowerStems": 32.0, "FlowerBlooms": 32.0,
	"ReedBlades": 64.0, "ReedHeads": 64.0, "LilyPads": 64.0, "LilyBlooms": 32.0,
	"RoadRuts": 64.0,
}

## The forest's and flora's chunk sides on a generated island, where they differ. The sizes above
## were measured in Ashgrove, whose gatherable trees are a few whole layers; an island also draws
## its ground, nodes and dressing in pieces, and four views went over the 300 draw calls (2026-12-22,
## tests/client_smoke/island_budget.gd: up to 313). These layers are light (a birch chunk is a
## few hundred triangles), so a bigger chunk costs few triangles and saves a call in the camera's
## pass and in each shadow cascade: up to about 40 fewer on the worst views. The forest's trees are
## the heavy ones: 192 m saved no more calls than 160 m and drew up to 37k more triangles.
const ISLAND_CHUNK_SIZES := {
	"Trunks": 160.0, "AshCrowns": 160.0, "PineTiers": 160.0, "Rocks": 128.0,
	"BirchBark": 256.0, "BirchCrowns": 256.0, "BirchMarks": 128.0,
	"MossRocks": 128.0, "Moss": 128.0,
	"ReedBlades": 128.0, "ReedHeads": 128.0, "LilyPads": 128.0,
}

## Small layers that don't cast shadows: their shadow is a few pixels nobody notices, and every
## shadow cascade would draw them again.
const NO_SHADOW := ["FlowerStems", "FlowerBlooms", "BirchMarks", "Moss", "PalmRings", "PalmNuts",
	"ReedHeads", "LilyPads", "LilyBlooms", "RoadRuts"]

## Draw distances on the Low Graphics preset, as a share of each layer's range (qa, 2026-11-23:
## Low thinned only the flowers, which are mostly past their 90 m cut anyway, so the frame drew
## 0.7% less). On Low every chunked layer stops at half its range: scatter trees at 150 m (plus
## the chunk padding, so up to about 240 m), where the haze (fog density 0.006) already hides
## most of them and the whole-world resource-node trees still fill the horizon; rocks, moss and
## birch marks at 80 m, flowers at 45 m, node stones 110 m, cracks 55 m, studs 30 m. Measured on
## the noon spawn shot: 0.7 saved 3% primitives and 15% frame time, 0.5 saves 11% and 25%, and
## the two Low shots look the same. Medium and High are today's look.
const RANGE_SCALES := [0.5, 1.0, 1.0] ## by Quality level: Low, Medium, High
const QUALITY_SCRIPT := "res://client/quality.gd"
const QUALITY_POLL := 0.5 ## seconds between looks at the Graphics setting (RangeWatch)


## `layer`'s chunk side in the world in force, metres.
static func size_of(layer: String) -> float:
	if ISLAND_CHUNK_SIZES.has(layer) and WorldGen.is_island():
		return ISLAND_CHUNK_SIZES[layer]
	return CHUNK_SIZES.get(layer, SIZE)


static func range_of(layer: String) -> float:
	return RANGES.get(layer, 0.0)


## The visibility_range_end a layer's chunks get: its range plus half a chunk diagonal, so a prop
## at the edge of a chunk is still drawn out to the layer's range. 0 = no limit.
static func cut_of(layer: String, scale: float = 1.0) -> float:
	return cut_for(range_of(layer), size_of(layer), scale)


## A chunk's cut from its layer's range, chunk side and the Graphics range scale. The padding
## (half the chunk diagonal) isn't scaled: it is what keeps a prop at a chunk's corner drawn.
static func cut_for(r: float, size: float, scale: float = 1.0) -> float:
	return 0.0 if r <= 0.0 or size <= 0.0 else r * scale + size * 0.7072


## The share of each layer's draw distance that Graphics quality level `level` draws.
static func range_scale(level: int) -> float:
	return RANGE_SCALES[clampi(level, 0, RANGE_SCALES.size() - 1)]


## The range scale for the Graphics setting in use: from the client's `Quality.level`, or 1.0
## where the client code isn't there (server export, bots). Loaded by path, not by class name,
## like `Flora.quality_density`, because the server export leaves `client/` out.
static func quality_range_scale() -> float:
	if not ResourceLoader.exists(QUALITY_SCRIPT):
		return 1.0
	var q: Script = load(QUALITY_SCRIPT)
	return range_scale(int(q.get("level")))


## Marks a chunk with its layer's range and chunk side so `apply_range_scale` can redo its cut,
## and sets its cut for `scale`.
static func set_range(mmi: GeometryInstance3D, r: float, size: float, scale: float) -> void:
	set_cut(mmi, r, size, cut_for(r, size, scale))


## `set_range` with the cut already worked out (`cut_for`): it is the same for every chunk of a
## layer, so a layer's build works it out once instead of once a chunk. A cut of 0 sets nothing.
static func set_cut(mmi: GeometryInstance3D, r: float, size: float, cut: float) -> void:
	if cut <= 0.0:
		return
	mmi.set_meta("range", r)
	mmi.set_meta("chunk", size)
	mmi.visibility_range_end = cut


## Chunk `k`'s node name, "c<x>_<z>" (the same as `"c%d_%d" % [k.x, k.y]`, made a little
## quicker: a big island names about 6,000 chunks on every landing).
static func chunk_name(k: Vector2i) -> String:
	return "c" + String.num_int64(k.x) + "_" + String.num_int64(k.y)


## Redoes the cut of every ranged chunk under `root` for range scale `scale` (Settings change).
## Returns how many chunks it touched. Remembers the scale on `root` as meta "range_scale".
static func apply_range_scale(root: Node, scale: float) -> int:
	if root == null:
		return 0
	var n := _apply_range(root, scale)
	root.set_meta("range_scale", scale)
	return n


static func _apply_range(n: Node, scale: float) -> int:
	var count := 0
	if n is GeometryInstance3D and n.has_meta("range"):
		(n as GeometryInstance3D).visibility_range_end = cut_for(float(n.get_meta("range")), float(n.get_meta("chunk")), scale)
		count += 1
	for c in n.get_children():
		count += _apply_range(c, scale)
	return count


## The centre of chunk `k` on the ground plane (y 0): each chunk's node sits there and holds its
## instances relative to it, so "distance to the chunk" means the same thing to every renderer.
static func centre(k: Vector2i, size: float = SIZE) -> Vector3:
	return Vector3((k.x + 0.5) * size, 0.0, (k.y + 0.5) * size)


## The chunk a world position falls in.
static func key(p: Vector3, size: float = SIZE) -> Vector2i:
	return Vector2i(floori(p.x / size), floori(p.z / size))


## Splits `instances` ([Transform3D, Color] pairs) by the chunk of each transform's origin.
## Returns {Vector2i: Array of [Transform3D, Color]}, keeping the input order inside each chunk.
static func split(instances: Array, size: float = SIZE) -> Dictionary:
	var out := {}
	for inst in instances:
		var k := key((inst[0] as Transform3D).origin, size)
		if not out.has(k):
			out[k] = []
		(out[k] as Array).append(inst)
	return out


## One layer as a Node3D named `layer` holding a MultiMeshInstance3D per chunk ("c<x>_<z>"),
## every chunk sharing `mesh` and `material`. Chunk order is sorted so builds are identical.
static func build(layer: String, mesh: Mesh, instances: Array, material: Material) -> Node3D:
	return build_planned(layer, mesh, plan(layer, instances), material)


## A layer's chunks as plain data, ready to draw: {"keys": the chunk keys (Vector2i) sorted,
## "bufs": each chunk's MultiMesh buffer, its instances relative to its centre, in input order}.
## Plain data, so a big island's can be kept on disk (Flora's, in WorldCache's file).
static func plan(layer: String, instances: Array) -> Dictionary:
	var size := size_of(layer)
	var by_chunk := split(instances, size)
	var keys := by_chunk.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var bufs: Array = []
	for k in keys:
		bufs.append(instance_buffer(by_chunk[k], centre(k, size)))
	return {"keys": keys, "bufs": bufs}


## Whether `p` is a whole layer plan (`plan`): as many buffers as keys, each whole instances.
static func plan_ok(p: Variant) -> bool:
	if not p is Dictionary or not p.get("keys") is Array or not p.get("bufs") is Array:
		return false
	if (p.keys as Array).size() != (p.bufs as Array).size():
		return false
	for k in p.keys:
		if not k is Vector2i:
			return false
	for b in p.bufs:
		if not b is PackedFloat32Array or (b as PackedFloat32Array).size() % 16 != 0:
			return false
	return true


## How many instances a layer plan draws.
static func plan_count(p: Dictionary) -> int:
	var n := 0
	for b in p.bufs:
		n += (b as PackedFloat32Array).size() / 16
	return n


## `build` from a layer's `plan`: the same nodes, nothing worked out per instance.
static func build_planned(layer: String, mesh: Mesh, p: Dictionary, material: Material) -> Node3D:
	var root := Node3D.new()
	root.name = layer
	# Everything that is the same for the whole layer is worked out once, and the loop calls
	# nothing it doesn't need: on a return landing this loop makes about 5,000 chunks (flora,
	# scatter, roads, country), and the per-chunk calls were a third of its time (Basics 3).
	var size := size_of(layer)
	var r := range_of(layer)
	var cut := cut_for(r, size, quality_range_scale())
	var no_shadow := NO_SHADOW.has(layer)
	var keys: Array = p.keys
	var bufs: Array = p.bufs
	for i in keys.size():
		var k: Vector2i = keys[i]
		var buf: PackedFloat32Array = bufs[i]
		# _multimesh_of and set_cut, written out: a GDScript call a chunk is not free.
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = buf.size() / 16
		mm.buffer = buf # (copied: a kept plan is never written through)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material
		mmi.name = "c" + String.num_int64(k.x) + "_" + String.num_int64(k.y) # chunk_name(k)
		mmi.position = Vector3((k.x + 0.5) * size, 0.0, (k.y + 0.5) * size) # centre(k, size)
		if cut > 0.0:
			mmi.set_meta("range", r)
			mmi.set_meta("chunk", size)
			mmi.visibility_range_end = cut
		if no_shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root


## Every [Transform3D, Color] instance under a layer built by `build`, in world space (colours
## as stored, i.e. linear), chunk by chunk. Needs a renderer that keeps MultiMesh data (the
## headless dummy one doesn't).
static func instances_of(layer_node: Node) -> Array:
	var out: Array = []
	for c in layer_node.get_children():
		var mm := (c as MultiMeshInstance3D).multimesh
		for i in mm.instance_count:
			out.append([(c as Node3D).transform * mm.get_instance_transform(i), mm.get_instance_color(i)])
	return out


## The first drawn piece of a layer node (or the node itself if it's a GeometryInstance3D),
## for code that tweaks the layer's shared material (Lamps.apply_glow).
static func first_geometry(n: Node) -> GeometryInstance3D:
	if n is GeometryInstance3D:
		return n as GeometryInstance3D
	if n == null:
		return null
	for c in n.get_children():
		if c is GeometryInstance3D:
			return c as GeometryInstance3D
	return null


## A MultiMesh buffer (TRANSFORM_3D with colours: 12 floats of a 3x4 row-major transform,
## then the linear colour) for [[Transform3D, Color, ...], ...], each origin taken relative to
## `at` (where the chunk's node sits). Written in one go: a set_instance_transform and a
## set_instance_color call a part were most of a big island's layer builds.
static func instance_buffer(instances: Array, at: Vector3 = Vector3.ZERO) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(instances.size() * 16)
	var o := 0
	for e in instances:
		var t: Transform3D = e[0]
		put(buf, o, t.basis, t.origin - at, e[1])
		o += 16
	return buf


## One instance into `buf` at float `o`: basis `b` and origin `p` (3x4 row-major), then colour
## `col` (sRGB, written linear).
static func put(buf: PackedFloat32Array, o: int, b: Basis, p: Vector3, col: Color) -> void:
	var c := col.srgb_to_linear()
	buf[o] = b.x.x; buf[o + 1] = b.y.x; buf[o + 2] = b.z.x; buf[o + 3] = p.x
	buf[o + 4] = b.x.y; buf[o + 5] = b.y.y; buf[o + 6] = b.z.y; buf[o + 7] = p.y
	buf[o + 8] = b.x.z; buf[o + 9] = b.y.z; buf[o + 10] = b.z.z; buf[o + 11] = p.z
	buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = c.a


static func _multimesh_of(mesh: Mesh, buf: PackedFloat32Array, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = buf.size() / 16
	mm.buffer = buf # (copied: a kept plan is never written through)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	return mmi


## Follows the Graphics setting while the game runs: picking Low in Settings pulls every chunked
## layer's draw distance in within half a second (and Medium or High puts it back), no restart.
## WorldBuilder adds one to the world root; it rescales every ranged chunk under its parent.
class RangeWatch:
	extends Node
	var _wait := 0.0

	func _process(delta: float) -> void:
		_wait -= delta
		if _wait > 0.0:
			return
		_wait = Chunks.QUALITY_POLL
		var root := get_parent()
		var s := Chunks.quality_range_scale()
		if root != null and not is_equal_approx(float(root.get_meta("range_scale", -1.0)), s):
			Chunks.apply_range_scale(root, s)
