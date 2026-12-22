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

## Chunk side per layer, metres; 0 = the whole layer is one chunk (centred on spawn). An
## island's trees are chunked too (ISLAND_CHUNK_SIZES): ask `chunk_size`.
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
## Draw distance per chunked layer, metres (a whole layer has none; ask `range_of`). Stones and stumps go as
## far as the big boulders and a bit more; the close-up layers (root flares, bark ridges,
## studs, flecks, 4-6 cm ember cracks) only as far as anyone can make them out.
const RANGES := {"NodeStones": 220.0, "NodeStumps": 220.0, VEIN_LAYER: 110.0, DETAIL_LAYER: 60.0, BOX_LAYER: 220.0}
## The tree parts and glows on a generated island. Left whole there (as on Ashgrove, 512 m across),
## a 3 km island drew every tree on it in every frame and again in both shadow cascades: 1.4M
## triangles of a 1.6M frame against the art bible's 600k (2026-12-21,
## tests/client_smoke/island_budget.gd). Chunked, the camera and the shadows skip what they
## can't see. The range is the farthest any preset draws (Medium and High: 600 m), so no tree
## leaves the horizon; on Low, half of it plus the chunk's padding is still past Low's 400 m.
## 384 m chunks: with the ground in 128 m pieces, the size that keeps every view measured under
## both ceilings. 512 m drew up to 170k more triangles, 256 m about 20 more draw calls.
const ISLAND_CHUNK_SIZES := {
	"NodeTrunks": 384.0, "NodeAshCrowns": 384.0, "NodePineTiers": 384.0, GLOW_LAYER: 384.0,
}
const ISLAND_RANGES := {
	"NodeTrunks": 600.0, "NodeAshCrowns": 600.0, "NodePineTiers": 600.0, GLOW_LAYER: 600.0,
}


## The node that draws every resource node. Call set_depleted() on it to change a look.
static func build(nodes: Array = []) -> Node3D:
	var lay: Dictionary
	var plan: Dictionary
	if nodes.is_empty():
		nodes = ResourceNodes.all()
		lay = NodeParts.world_layout() # kept in WorldCache's file on a big island
		plan = world_plan() # and so are its chunks' buffers (Basics 3)
	else:
		lay = layout(nodes)
		plan = chunk_plan(lay)
	var root := Node3D.new()
	root.name = "ResourceNodes"
	root.set_meta("layout", lay)
	var meshes := _meshes()
	# Where each part lives: layer -> {"chunks": the layer's MultiMeshInstance3Ds, "chunk" and
	# "slot": PackedInt32Arrays by layout index}. Which parts are hidden: layer -> PackedByteArray.
	var where := {}
	var hidden := {} # every node starts live: its depleted parts are written collapsed
	for l in LAYERS:
		var p: Dictionary = plan.layers[l]
		var layer_node := _from_plan(l, meshes[l], p)
		root.add_child(layer_node)
		where[l] = {"chunks": layer_node.get_children(), "chunk": p.chunk, "slot": p.slot}
		hidden[l] = (p.hidden as PackedByteArray).duplicate()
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


## `layer`'s chunk side in the world in force, metres (0 = whole).
static func chunk_size(layer: String) -> float:
	if ISLAND_CHUNK_SIZES.has(layer) and WorldGen.is_island():
		return ISLAND_CHUNK_SIZES[layer]
	return CHUNK_SIZES.get(layer, 0.0)


## `layer`'s draw distance in the world in force, metres (0 = no limit).
static func range_of(layer: String) -> float:
	if ISLAND_RANGES.has(layer) and WorldGen.is_island():
		return ISLAND_RANGES[layer]
	return RANGES.get(layer, 0.0)


## A layer's chunks' visibility_range_end: its range plus half a chunk diagonal, so a part at
## a chunk's corner is still drawn out to the layer's range (as `Chunks.cut_of`). 0 = no limit.
## `scale` is the Graphics range scale (`Chunks.range_scale`: 0.5 on Low).
static func cut_of(layer: String, scale: float = 1.0) -> float:
	return Chunks.cut_for(range_of(layer), chunk_size(layer), scale)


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


## Every layer of `lay` laid out in its chunks, as plain data (no renderer, so WorldCache can
## keep it in the island's file: Basics 3, about 0.2 s of every landing on a 3 km island).
## {"layers": {layer: {"keys": Array of Vector2i (chunk keys, sorted), "bufs": Array of each
## chunk's MultiMesh buffer, "shown": PackedInt32Array (parts shown per chunk), "chunk" and
## "slot": PackedInt32Array by layout index (which chunk, which instance in it), "hidden":
## PackedByteArray by layout index}}}. Parts go in the chunk of their node's position, in
## layout order inside each chunk; depleted parts are written collapsed (every node starts live).
static func chunk_plan(lay: Dictionary) -> Dictionary:
	lay = NodeLayoutPack.unpack(lay) # a packed layout (WorldCache's file) only lands here when its plan didn't fit
	var index := part_index(lay)
	var layers := {}
	for l in LAYERS:
		var all: Array = lay.layers[l]
		var node_at: Array = index.pos[l]
		var hidden: PackedByteArray = index.hidden[l]
		var by_chunk := {}
		var size := chunk_size(l) # once a layer, not once a part
		var shift := Vector3(size, 0.0, size) * 0.5
		for i in all.size():
			# A part no slot names (NodeLayoutPack left a broken one out) goes in its own spot's chunk.
			var at: Variant = node_at[i]
			var p: Vector3 = at if at is Vector3 else (all[i][0] as Transform3D).origin
			var k := Chunks.key(p + shift, size) if size > 0.0 else Vector2i.ZERO # chunk_key
			if not by_chunk.has(k):
				by_chunk[k] = []
			(by_chunk[k] as Array).append(i)
		var keys := by_chunk.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		var chunk := PackedInt32Array()
		chunk.resize(all.size())
		var slot := PackedInt32Array()
		slot.resize(all.size())
		var bufs: Array = []
		var shown := PackedInt32Array()
		for c in keys.size():
			var at := chunk_centre(l, keys[c])
			var idx: Array = by_chunk[keys[c]]
			var buf := PackedFloat32Array()
			buf.resize(idx.size() * 16)
			var o := 0
			var n := 0
			for j in idx.size():
				var i: int = idx[j]
				var t: Transform3D = all[i][0]
				var b := t.basis
				if hidden[i] != 0:
					b = HIDDEN
				else:
					n += 1
				Chunks.put(buf, o, b, t.origin - at, all[i][1])
				o += 16
				chunk[i] = c
				slot[i] = j
			bufs.append(buf)
			shown.append(n)
		layers[l] = {"keys": keys, "bufs": bufs, "shown": shown, "chunk": chunk, "slot": slot, "hidden": hidden}
	return {"layers": layers}


static var _world_plan := {}
static var _world_plan_for: Variant = null


## The chunk plan of the world's own layout (`NodeParts.world_layout()`), worked out once per
## world (or read back from WorldCache's file with `set_world_plan`).
static func world_plan() -> Dictionary:
	var lay := NodeParts.world_layout()
	if _world_plan_for != WorldGen.config() or not plan_fits(_world_plan, lay):
		_world_plan = chunk_plan(lay)
		_world_plan_for = WorldGen.config()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now. False (and
## nothing changed) unless it is whole and fits the world's layout part for part.
static func set_world_plan(plan: Variant) -> bool:
	if not plan is Dictionary or not plan_fits(plan, NodeParts.world_layout()):
		return false
	_world_plan = plan
	_world_plan_for = WorldGen.config()
	return true


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = null


## Whether `plan` has every layer, shaped for `lay`'s parts (a cheap check, not a re-roll).
static func plan_fits(plan: Dictionary, lay: Dictionary) -> bool:
	if not plan.get("layers") is Dictionary:
		return false
	for l in LAYERS:
		var p: Variant = plan.layers.get(l)
		if not p is Dictionary:
			return false
		var n := NodeLayoutPack.part_count(lay, l)
		for k in ["chunk", "slot", "hidden"]:
			if not k in p or p[k].size() != n:
				return false
		if not p.get("keys") is Array or not p.get("bufs") is Array or not p.get("shown") is PackedInt32Array:
			return false
		var chunks: int = p.keys.size()
		if p.bufs.size() != chunks or p.shown.size() != chunks:
			return false
		var drawn := 0
		for b in p.bufs:
			if not b is PackedFloat32Array:
				return false
			drawn += (b as PackedFloat32Array).size()
		if drawn != n * 16:
			return false
	return true


## Layer `l` as a Node3D of chunk MultiMeshes, straight from its plan (one MultiMesh buffer
## set per chunk, nothing per part).
static func _from_plan(l: String, mesh: Mesh, p: Dictionary) -> Node3D:
	var layer_node := Node3D.new()
	layer_node.name = l
	# The layer's material, range cut and chunk side are worked out once, not once a chunk
	# (about 840 chunks on a 3 km island, every landing; Basics 3).
	var r := range_of(l)
	var size := chunk_size(l)
	var cut := Chunks.cut_for(r, size, Chunks.quality_range_scale())
	var mat := layer_material(l)
	var keys: Array = p.keys
	var bufs: Array = p.bufs
	var shown_by: Array = p.shown
	var no_shadow := l == GLOW_LAYER or l == DETAIL_LAYER or l == VEIN_LAYER
	# chunk_centre(l, k) is Chunks' grid shifted back by half a chunk (0 for a whole layer).
	var half := size * 0.5 if size > 0.0 else 0.0
	for c in keys.size():
		var k: Vector2i = keys[c]
		var buf: PackedFloat32Array = bufs[c]
		# _multimesh_from and Chunks.set_cut, written out: a GDScript call a chunk is not free.
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = buf.size() / 16
		mm.buffer = buf
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		if no_shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "c" + String.num_int64(k.x) + "_" + String.num_int64(k.y) # Chunks.chunk_name(k)
		mmi.position = Vector3((k.x + 0.5) * size - half, 0.0, (k.y + 0.5) * size - half) if size > 0.0 else Vector3.ZERO
		if cut > 0.0:
			mmi.set_meta("range", r)
			mmi.set_meta("chunk", size)
			mmi.visibility_range_end = cut
		var shown: int = shown_by[c]
		mmi.set_meta("shown", shown)
		mmi.visible = shown > 0 # a chunk with nothing to show costs nothing
		layer_node.add_child(mmi)
	return layer_node


## Draw part (`layer`, `index`) of the layout at world transform `xf` (NodeFx's shakes).
static func put_xform(root: Node3D, layer: String, index: int, xf: Transform3D) -> void:
	var mmi := part_chunk(root, layer, index)
	mmi.multimesh.set_instance_transform(part_slot(root, layer, index), Transform3D(xf.basis, xf.origin - mmi.position))


## The world transform part (`layer`, `index`) is drawn at right now (hidden parts collapsed).
static func part_xform(root: Node3D, layer: String, index: int) -> Transform3D:
	var mmi := part_chunk(root, layer, index)
	return mmi.transform * mmi.multimesh.get_instance_transform(part_slot(root, layer, index))


## Whether part (`layer`, `index`) is shown (its chunk tracks how many of its parts are).
static func part_shown(root: Node3D, layer: String, index: int) -> bool:
	var hidden: Dictionary = root.get_meta("hidden", {})
	return not hidden.has(layer) or (hidden[layer] as PackedByteArray)[index] == 0


## How many parts are hidden right now, on every layer.
static func hidden_count(root: Node3D) -> int:
	var n := 0
	var hidden: Dictionary = root.get_meta("hidden", {})
	for l in hidden:
		n += (hidden[l] as PackedByteArray).count(1)
	return n


## The MultiMeshInstance3D chunk that draws part (`layer`, `index`).
static func part_chunk(root: Node3D, layer: String, index: int) -> MultiMeshInstance3D:
	var w: Dictionary = root.get_meta("where")[layer]
	return w.chunks[(w.chunk as PackedInt32Array)[index]] as MultiMeshInstance3D


## Which instance of its chunk's MultiMesh draws part (`layer`, `index`).
static func part_slot(root: Node3D, layer: String, index: int) -> int:
	return (root.get_meta("where")[layer].slot as PackedInt32Array)[index]


## Switch node `id` between its live and depleted look. Returns false for an unknown id.
## The same state again is a no-op (true): `build()` starts every node live with an empty
## "depleted" record and every change comes through here, so the record is the look. The
## login's pass over every node (client `_on_nodes_depleted`, about 4,000 on the island) then
## only touches the few that are empty, not every live one (Basics 3, follow-up from #713).
static func set_depleted(root: Node3D, id: int, depleted: bool) -> bool:
	var lay: Dictionary = root.get_meta("layout", {})
	if not NodeLayoutPack.has(lay, id):
		return false
	var dead: Dictionary = root.get_meta("depleted", {})
	if dead.has(id) == depleted:
		return true
	var slot: Dictionary = NodeLayoutPack.slot(lay, id)
	_show(root, slot.live, not depleted)
	_show(root, slot.depleted, depleted)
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
		var xf: Transform3D = NodeLayoutPack.xform(lay, e[0], e[1])
		put_xform(root, e[0], e[1], xf if visible else Transform3D(HIDDEN, xf.origin))
		var h: PackedByteArray = hidden[e[0]]
		if (h[e[1]] != 0) != visible:
			continue # already in that state
		var mmi := part_chunk(root, e[0], e[1])
		var shown: int = mmi.get_meta("shown") + (1 if visible else -1)
		mmi.set_meta("shown", shown)
		mmi.visible = shown > 0 # a chunk with nothing to show costs nothing
		h[e[1]] = 0 if visible else 1
		hidden[e[0]] = h # PackedByteArray is a value: write it back
	root.set_meta("hidden", hidden)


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


## A MultiMesh buffer for [[Transform3D, Color], ...] (Chunks.instance_buffer).
static func instance_buffer(instances: Array) -> PackedFloat32Array:
	return Chunks.instance_buffer(instances)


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
