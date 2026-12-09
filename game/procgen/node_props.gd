class_name NodeProps
## The props players gather from: an ash, a pine, a stone outcrop and a patch of scrub at
## every position in ResourceNodes.all(), each with a "depleted" look (a stump, rubble, a
## picked-over patch) for when gathering empties it. The scrub stands where the glowing
## ember-sap seeps stood until the grounded-tools pass (owner direction, 2026-11-26: no magic).
##
## Resource nodes are drawn bigger and brighter than the decorative trees and rocks from
## Props.scatter, so players can tell at a glance what can be gathered.
##
## Split like AvatarBuilder: `parts()` and `layout()` are pure data (no renderer, safe in
## headless tests and bots); `build()` turns the layout into a few MultiMeshes, and
## `set_depleted()` swaps one node between its live and depleted look by showing and hiding
## its MultiMesh instances, so no meshes are created or freed while playing.
##
## Chunked (art bible section 7, "Draw less"): each layer is a Node3D holding one
## MultiMeshInstance3D per chunk of the world ("c<x>_<z>", like `Chunks.build`), so the camera
## and the sun's shadow cascades skip chunks they can't see and far chunks fade out at their
## layer's `RANGES`. Every part of a node goes in the chunk of the node's own position, so a
## tree is never split across chunks. The grid is shifted half a chunk so Spawn Meadow sits in
## the middle of one chunk, not on the corner of four. `layout()` still indexes parts by
## (layer, index) in world space; `build()` records where each one went (`part_xform` /
## `put_xform`), and a chunk whose parts are all hidden (a stump chunk while nothing is felled)
## is hidden as a whole, so it costs no draw call and no triangles.


## The pure data half lives in NodeParts (so WorldCache can hash it alone); these keep the old names.
const LAYERS := NodeParts.LAYERS
const BOX_LAYER := NodeParts.BOX_LAYER
const GLOW_LAYER := NodeParts.GLOW_LAYER
const DETAIL_LAYER := NodeParts.DETAIL_LAYER
const VEIN_LAYER := NodeParts.VEIN_LAYER
const VEIN := NodeParts.VEIN
const VEIN_CRACKS := NodeParts.VEIN_CRACKS
const MAX_VEIN_PARTS := NodeParts.MAX_VEIN_PARTS
const SEEP_LIGHTS := NodeParts.SEEP_LIGHTS
const ASH_NODE_LEAF := NodeParts.ASH_NODE_LEAF
const PINE_NODE := NodeParts.PINE_NODE
const STONE_NODE := NodeParts.STONE_NODE
const STONE_VEIN := NodeParts.STONE_VEIN
const SAP_GLOW := NodeParts.SAP_GLOW
const STUMP_CUT := NodeParts.STUMP_CUT
const SEAM_STUD := NodeParts.SEAM_STUD
const OLD_ASH_LEAF := NodeParts.OLD_ASH_LEAF
const OLD_ASH_BARK := NodeParts.OLD_ASH_BARK
const RICH_STONE := NodeParts.RICH_STONE
const RICH_FLECK := NodeParts.RICH_FLECK
const OLD_ASH_TRUNK := NodeParts.OLD_ASH_TRUNK
const STONE_HALF := NodeParts.STONE_HALF
const STONE_CENTRE_Y := NodeParts.STONE_CENTRE_Y
const SOLID_COLUMNS := NodeParts.SOLID_COLUMNS

static func parts(node: Dictionary, depleted: bool = false) -> Array:
	return NodeParts.parts(node, depleted)

static func tier_of(node: Dictionary) -> int:
	return NodeParts.tier_of(node)

static func trunk_radius(y: float, tier: int = 1) -> float:
	return NodeParts.trunk_radius(y, tier)

static func vein_cracks(kind: String, tier: int = 1) -> int:
	return NodeParts.vein_cracks(kind, tier)

static func solid_columns(kind: String, scale: float = 1.0, tier: int = 1) -> Array:
	return NodeParts.solid_columns(kind, scale, tier)

## True if `p` is inside node's prop, or within `margin` of it (by its solid columns). For
## the action camera: keep it outside every nearby node with a margin and it never sees
## inside a trunk, crown, pine tier or stone.
## Decorative solids from `WorldSolids` (kind "deco") work here too, so the camera can be
## handed nodes and decoration in one list.
static func inside_solid(p: Vector3, node: Dictionary, margin: float = 0.0) -> bool:
	if node.has("columns"):
		return WorldSolids.inside(p, node, margin)
	var base: Vector3 = node.pos
	var dx := p.x - base.x
	var dz := p.z - base.z
	var h := p.y - base.y
	for c in solid_columns(str(node.kind), float(node.get("scale", 1.0)), tier_of(node)):
		var r: float = c[0] + margin
		if h >= c[1] - margin and h <= c[2] + margin and dx * dx + dz * dz <= r * r:
			return true
	return false

static func layout(nodes: Array) -> Dictionary:
	return NodeParts.layout(nodes)


const LIT_KINDS: Array[String] = [] ## node kinds that get a seep light: none since the seeps went
const SEEP_LIGHT_HEIGHT := 0.7 ## m above the seep's ground: just over the shards
const SEEP_LIGHT_RANGE := 6.0
const SEEP_LIGHT_ENERGY := 1.6 ## at full night
const SEEP_LIGHT_FADE := 45.0 ## m from the camera where a seep's light starts fading out
const SEEP_LIGHT_COLOR := SAP_GLOW ## the sap's own hot orange: redder than a lantern flame

## A collapsed basis hides a MultiMesh instance without resizing the MultiMesh.
const HIDDEN := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

## Chunk side per layer, metres; 0 = the whole layer is one chunk (centred on spawn).
## Measured on the client smoke test's spawn shot (2026-11-23, night; before: one MultiMesh
## per layer, 277 draw calls, 625k primitives): 128 m chunks everywhere gave 345k primitives
## but 335 draw calls, 256 m 388k / 302. Chunks pay where a layer is heavy and short-ranged,
## and cost a draw call per chunk per pass everywhere else, so: the close-up layers (detail,
## veins: 64k triangles of 4-12 cm boxes) get 128 m chunks and a short range; stones and
## stumps (54k, big) get 256 m chunks; the tree parts and glows (50k, seen from far off as
## landmarks) stay whole. That gives 461k / 286.
const CHUNK_SIZES := {
	"NodeTrunks": 0.0, "NodeAshCrowns": 0.0, "NodePineTiers": 0.0, GLOW_LAYER: 0.0,
	"NodeStones": 256.0, "NodeStumps": 256.0, VEIN_LAYER: 128.0, DETAIL_LAYER: 128.0,
	BOX_LAYER: 256.0,
}
## Draw distance per chunked layer, metres (a whole layer has none). Stones and stumps go as
## far as the big boulders and a bit more; the close-up layers (root flares, bark ridges,
## studs, flecks, 4-6 cm ember cracks) only as far as anyone can make them out.
const RANGES := {"NodeStones": 220.0, "NodeStumps": 220.0, VEIN_LAYER: 110.0, DETAIL_LAYER: 60.0, BOX_LAYER: 220.0}


## The node that draws every resource node. Call set_depleted() on it to change a look.
static func build(nodes: Array = []) -> Node3D:
	var lay: Dictionary
	if nodes.is_empty():
		nodes = ResourceNodes.all()
		lay = NodeParts.world_layout() # kept in WorldCache's file on a big island
	else:
		lay = layout(nodes)
	var root := Node3D.new()
	root.name = "ResourceNodes"
	root.set_meta("layout", lay)
	var meshes := _meshes()
	# Where each part lives: layer -> Array (by layout index) of [chunk, index in its MultiMesh].
	var where := {}
	var index := part_index(lay)
	var hidden := {} # every node starts live: its depleted parts are written collapsed
	for l in LAYERS:
		where[l] = []
		(where[l] as Array).resize((lay.layers[l] as Array).size())
		root.add_child(_chunked(l, meshes[l], lay, where[l], index, hidden))
	root.set_meta("where", where)
	root.set_meta("hidden", hidden)
	root.set_meta("depleted", {})
	var fx := NodeFx.new()
	root.add_child(fx)
	fx.setup(root, meshes)
	root.add_child(_seep_lights(nodes))
	return root


## One unlit OmniLight per ember-sap seep, named "Seep<id>", for `Lamps.apply_glow` to light.
static func _seep_lights(nodes: Array) -> Node3D:
	var lights := Node3D.new()
	lights.name = SEEP_LIGHTS
	for n in nodes:
		if not LIT_KINDS.has(str(n.kind)):
			continue
		var omni := OmniLight3D.new()
		omni.name = "Seep%d" % n.id
		omni.position = (n.pos as Vector3) + Vector3.UP * SEEP_LIGHT_HEIGHT
		omni.light_color = SEEP_LIGHT_COLOR
		omni.light_energy = 0.0
		omni.omni_range = SEEP_LIGHT_RANGE
		omni.omni_attenuation = 1.8
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = SEEP_LIGHT_FADE
		omni.distance_fade_length = 15.0
		omni.visible = false
		lights.add_child(omni)
	return lights


## The light over seep `id`, or null (not a seep, or a world built without lights).
static func seep_light(root: Node, id: int) -> OmniLight3D:
	return root.get_node_or_null("%s/Seep%d" % [SEEP_LIGHTS, id]) as OmniLight3D if root else null


## The chunk key of a world position for `layer`: Chunks' grid shifted by half a chunk, so
## the world origin (Spawn Meadow) is the middle of chunk (0, 0). A whole layer is all (0, 0).
static func chunk_key(layer: String, p: Vector3) -> Vector2i:
	var size := chunk_size(layer)
	if size <= 0.0:
		return Vector2i.ZERO
	return Chunks.key(p + Vector3(size, 0.0, size) * 0.5, size)


## The centre of `layer`'s chunk `k` on the ground plane (the origin for a whole layer).
static func chunk_centre(layer: String, k: Vector2i) -> Vector3:
	var size := chunk_size(layer)
	if size <= 0.0:
		return Vector3.ZERO
	return Chunks.centre(k, size) - Vector3(size, 0.0, size) * 0.5


static func chunk_size(layer: String) -> float:
	return CHUNK_SIZES.get(layer, 0.0)


## A layer's chunks' visibility_range_end: its range plus half a chunk diagonal, so a part at
## a chunk's corner is still drawn out to the layer's range (as `Chunks.cut_of`). 0 = no limit.
## `scale` is the Graphics range scale (`Chunks.range_scale`: 0.5 on Low).
static func cut_of(layer: String, scale: float = 1.0) -> float:
	return Chunks.cut_for(RANGES.get(layer, 0.0), chunk_size(layer), scale)


## Layer `l` as a Node3D of chunk MultiMeshes. Parts go in the chunk of their node's position,
## in layout order inside each chunk; `where` (one entry per layout index) is filled in.
## Each part's node position and whether it starts hidden (a depleted look, while every node
## starts live), in one pass over the slots: {"pos": {layer: Array by layout index},
## "hidden": {layer: PackedByteArray}}. (A pass per layer cost about 9 ms a layer on a
## 1,000-node island.)
static func part_index(lay: Dictionary) -> Dictionary:
	var pos := {}
	var hid := {}
	for l in lay.layers:
		var a: Array = []
		a.resize((lay.layers[l] as Array).size())
		pos[l] = a
		var h := PackedByteArray()
		h.resize(a.size())
		hid[l] = h
	for id in lay.slots:
		var slot: Dictionary = lay.slots[id]
		var at: Vector3 = slot.pos
		for e in slot.live:
			(pos[e[0]] as Array)[e[1]] = at
		for e in slot.depleted:
			(pos[e[0]] as Array)[e[1]] = at
			var h: PackedByteArray = hid[e[0]]
			h[e[1]] = 1
			hid[e[0]] = h # PackedByteArray is a value: write it back
	return {"pos": pos, "hidden": hid}


## One layer as chunks: a MultiMeshInstance3D per chunk, every part written straight into its
## buffer (parts in `hidden` written collapsed and recorded in `hidden_keys`, as `_show` would),
## `where` filled with each part's [chunk, index]. `index` is part_index(lay); without it the
## layer works it out alone.
static func _chunked(l: String, mesh: Mesh, lay: Dictionary, where: Array, index: Dictionary = {},
		hidden_keys: Dictionary = {}) -> Node3D:
	if index.is_empty():
		index = part_index(lay)
	var node_at: Array = index.pos[l]
	var hidden: PackedByteArray = index.hidden[l]
	var by_chunk := {}
	var all: Array = lay.layers[l]
	for i in all.size():
		var k := chunk_key(l, node_at[i])
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(i)
	var keys := by_chunk.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var layer_node := Node3D.new()
	layer_node.name = l
	var r: float = RANGES.get(l, 0.0)
	var scale := Chunks.quality_range_scale()
	for k in keys:
		var at := chunk_centre(l, k)
		var idx: Array = by_chunk[k]
		var buf := PackedFloat32Array()
		buf.resize(idx.size() * 16)
		var o := 0
		var shown := 0
		for i in idx:
			var t: Transform3D = all[i][0]
			var b := t.basis
			if hidden[i] != 0:
				b = HIDDEN
				hidden_keys[_part_key(l, i)] = true
			else:
				shown += 1
			_put(buf, o, b, t.origin - at, all[i][1])
			o += 16
		var mmi := _multimesh_from("c%d_%d" % [k.x, k.y], mesh, idx.size(), buf, l)
		mmi.position = at
		Chunks.set_range(mmi, r, chunk_size(l), scale)
		mmi.set_meta("shown", shown)
		mmi.visible = shown > 0 # a chunk with nothing to show costs nothing
		layer_node.add_child(mmi)
		for j in idx.size():
			where[idx[j]] = [mmi, j]
	return layer_node


## Draw part (`layer`, `index`) of the layout at world transform `xf` (NodeFx's shakes).
static func put_xform(root: Node3D, layer: String, index: int, xf: Transform3D) -> void:
	var w: Array = root.get_meta("where")[layer][index]
	var mmi := w[0] as MultiMeshInstance3D
	mmi.multimesh.set_instance_transform(w[1], Transform3D(xf.basis, xf.origin - mmi.position))


## The world transform part (`layer`, `index`) is drawn at right now (hidden parts collapsed).
static func part_xform(root: Node3D, layer: String, index: int) -> Transform3D:
	var w: Array = root.get_meta("where")[layer][index]
	var mmi := w[0] as MultiMeshInstance3D
	return mmi.transform * mmi.multimesh.get_instance_transform(w[1])


## Whether part (`layer`, `index`) is shown (its chunk tracks how many of its parts are).
static func part_shown(root: Node3D, layer: String, index: int) -> bool:
	var hidden: Dictionary = root.get_meta("hidden", {})
	return not hidden.has(_part_key(layer, index))


## The MultiMeshInstance3D chunk that draws part (`layer`, `index`).
static func part_chunk(root: Node3D, layer: String, index: int) -> MultiMeshInstance3D:
	return root.get_meta("where")[layer][index][0] as MultiMeshInstance3D


## Switch node `id` between its live and depleted look. Returns false for an unknown id.
static func set_depleted(root: Node3D, id: int, depleted: bool) -> bool:
	var lay: Dictionary = root.get_meta("layout", {})
	if not lay.get("slots", {}).has(id):
		return false
	var slot: Dictionary = lay.slots[id]
	_show(root, slot.live, not depleted)
	_show(root, slot.depleted, depleted)
	var dead: Dictionary = root.get_meta("depleted", {})
	if depleted:
		dead[id] = true
	else:
		dead.erase(id)
	root.set_meta("depleted", dead)
	var fx := root.get_node_or_null("Fx") as NodeFx
	if fx:
		fx.refresh(id)
	# A felled ash or dry seep stops breathing sparks (if it glows ember, you can use it).
	Motes.set_dark(root.get_parent(), id, depleted)
	# ...and a dried-out seep goes dark: no light without the glow.
	var omni := seep_light(root, id)
	if omni:
		omni.set_meta("dry", depleted)
		omni.visible = not depleted and float(omni.get_meta("steady_energy", 0.0)) > 0.0
	return true


## Softly light node `id` (the one in reach / under the reticle) with a warm rim glow, or
## turn it off. One node is lit at a time: lighting another moves the glow. Cheap to call
## every frame (the same node again is a no-op). Returns false for an unknown id.
static func set_highlight(root: Node3D, id: int, on: bool) -> bool:
	var fx := root.get_node_or_null("Fx") as NodeFx
	return fx != null and fx.set_highlight(id, on)


## The id lit by set_highlight, or -1.
static func highlighted(root: Node3D) -> int:
	var fx := root.get_node_or_null("Fx") as NodeFx
	return fx.highlighted() if fx else -1


## One gather's reaction on node `id`: an ash or pine shudders and sheds a few leaves or
## needles, an outcrop jolts and throws stone chips, a scrub patch shakes and sheds a few
## stalks. Call it once per gather result (for anyone's gather nearby). Returns
## false for an unknown id.
static func play_hit(root: Node3D, id: int) -> bool:
	var fx := root.get_node_or_null("Fx") as NodeFx
	return fx != null and fx.play_hit(id)


static func _show(root: Node3D, entries: Array, visible: bool) -> void:
	var lay: Dictionary = root.get_meta("layout")
	var hidden: Dictionary = root.get_meta("hidden", {})
	for e in entries:
		var xf: Transform3D = lay.layers[e[0]][e[1]][0]
		put_xform(root, e[0], e[1], xf if visible else Transform3D(HIDDEN, xf.origin))
		var key := _part_key(e[0], e[1])
		if hidden.has(key) != visible:
			continue # already in that state
		var mmi := part_chunk(root, e[0], e[1])
		var shown: int = mmi.get_meta("shown") + (1 if visible else -1)
		mmi.set_meta("shown", shown)
		mmi.visible = shown > 0 # a chunk with nothing to show costs nothing
		if visible:
			hidden.erase(key)
		else:
			hidden[key] = true
	root.set_meta("hidden", hidden)


static func _part_key(layer: String, index: int) -> String:
	return "%s:%d" % [layer, index]


static func _meshes() -> Dictionary:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.24
	trunk.bottom_radius = 0.36
	trunk.height = 2.8
	trunk.radial_segments = 6
	trunk.rings = 1
	var crown := SphereMesh.new()
	crown.radius = 1.9
	crown.height = 3.0
	crown.radial_segments = 7
	crown.rings = 3
	var tier := CylinderMesh.new()
	tier.top_radius = 0.0
	tier.bottom_radius = 1.6
	tier.height = 2.5
	tier.radial_segments = 7
	tier.rings = 1
	var stone := SphereMesh.new()
	stone.radius = 0.5
	stone.height = 1.0
	stone.radial_segments = 5
	stone.rings = 2
	var pool := SphereMesh.new()
	pool.radius = 0.5
	pool.height = 1.0
	pool.radial_segments = 8
	pool.rings = 2
	var stump := CylinderMesh.new()
	stump.top_radius = 0.34
	stump.bottom_radius = 0.42
	stump.height = 0.5
	stump.radial_segments = 6
	stump.rings = 1
	var detail := BoxMesh.new()
	var vein := BoxMesh.new()
	# Baked vertex colours (Emberlight): dark where the part meets the ground, lighter up its
	# height. Same vertices, so the solid columns and NodeFx's shells are unchanged.
	return {
		"NodeTrunks": Emberlight.bake(trunk, 0.45, 1.6),
		"NodeAshCrowns": Emberlight.bake(crown, 0.35),
		"NodePineTiers": Emberlight.bake(tier, 0.40),
		"NodeStones": Emberlight.bake(stone, 0.40, 1.5),
		"NodeSapPools": pool,
		"NodeStumps": Emberlight.bake(stump, 0.35),
		DETAIL_LAYER: Emberlight.bake(detail, 0.25),
		VEIN_LAYER: vein,
		BOX_LAYER: Emberlight.bake(BoxMesh.new(), 0.3),
	}


## Which shared Emberlight material each node layer uses (docs/art_bible.md, section 7):
## trunks and stumps share the painted bark material, stones the painted stone, with the scatter
## forest; pine tiers share its
## `foliage`; node ash leaves have their own named foliage material (they glow brighter at
## night than the decorative ones, from one number in Lamps.apply_glow); the sap pools a
## named glow material (a whole-surface glow, swelling with the heartbeat); veins the plain
## `glow` material, where instance alpha marks the vein.
static func layer_material(layer: String) -> ShaderMaterial:
	match layer:
		"NodeAshCrowns":
			var leaf := Emberlight.material("foliage", "node_ash_leaf")
			if not leaf.has_meta("configured"): # once: apply_glow changes the energy later
				leaf.set_meta("configured", true)
				leaf.set_shader_parameter("emission_color", Lamps.EMBER)
				leaf.set_shader_parameter("sway", 0.03) # gentler, so NodeFx's still glow shell keeps up
			return leaf
		"NodePineTiers":
			return Emberlight.material("foliage")
		GLOW_LAYER:
			var sap := Emberlight.material("glow", "sap")
			if not sap.has_meta("configured"):
				sap.set_meta("configured", true)
				sap.set_shader_parameter("emission_color", SAP_GLOW)
				sap.set_shader_parameter("emission_energy", Lamps.SAP_DAY)
				sap.set_shader_parameter("pulse_depth", 0.35)
			return sap
		VEIN_LAYER:
			var vein := Emberlight.material("glow")
			# A touch under the shader's default, so a vein reads ember orange with a hot core on
			# the beat rather than clipping to white in the noon sun.
			vein.set_shader_parameter("vein_energy", 1.4)
			return vein
		"NodeTrunks", "NodeStumps", BOX_LAYER:
			return Emberlight.painted("bark")
		"NodeStones":
			return Emberlight.painted("stone")
		_:
			return Emberlight.material("solid")


## A MultiMesh buffer (TRANSFORM_3D with colours: 12 floats of a 3x4 row-major transform,
## then the linear colour) for [[Transform3D, Color], ...], written in one go: one
## set_instance_* call a part was most of a big island's node build.
static func instance_buffer(instances: Array) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(instances.size() * 16)
	var o := 0
	for e in instances:
		var t: Transform3D = e[0]
		_put(buf, o, t.basis, t.origin, e[1])
		o += 16
	return buf


## One instance into `buf` at float `o`: basis `b` and origin `at` (3x4 row-major), then colour
## `col` (sRGB, written linear).
static func _put(buf: PackedFloat32Array, o: int, b: Basis, at: Vector3, col: Color) -> void:
	var c := col.srgb_to_linear()
	buf[o] = b.x.x; buf[o + 1] = b.y.x; buf[o + 2] = b.z.x; buf[o + 3] = at.x
	buf[o + 4] = b.x.y; buf[o + 5] = b.y.y; buf[o + 6] = b.z.y; buf[o + 7] = at.y
	buf[o + 8] = b.x.z; buf[o + 9] = b.y.z; buf[o + 10] = b.z.z; buf[o + 11] = at.z
	buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = c.a


static func _multimesh_from(node_name: String, mesh: Mesh, count: int, buf: PackedFloat32Array, layer: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = buf
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = layer_material(layer)
	if layer == GLOW_LAYER or layer == DETAIL_LAYER or layer == VEIN_LAYER:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi
