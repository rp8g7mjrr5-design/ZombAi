class_name RuinKit
## The medieval ruin kit, the burned farmstead, the roadside shrine and the woodcutter's hut
## (Basics 4, grade 1) and the abandoned village's cottages (grade 2): weathered stone walls and rubble, charred and weathered timber frames,
## collapsed thatch, a well, a fence, a cart wreck, a wayside shrine and its kneeling bench, a
## log hut with a stone chimney, a chopping block, a log pile and stumps, and the loot you can
## search (a crate, a chest, a sack, a body under a cloak).
##
## Built from `RuinLayout.plan()` alone, so every island lays its farmsteads out differently
## and gameplay's loot spots sit exactly on the crate, chest, sack and body drawn here.
##
## The far landmark is the farmhouse's stone chimney and its gable end: they still stand when
## the roof and walls have burned, about 7 m tall, and are drawn out to FAR_RANGE so a player
## on the beach sees a dark stack against the sky and walks to it. Everything else fades in
## at NEAR_RANGE. Grounded: stone, char, old timber and rotten straw, no glow (only fire glows,
## and this fire went out long ago).
##
## Split like Workbench: the parts are pure data (`RuinParts`, in game/shared, so the server makes
## the walls solid from them); `build_ruin()` makes one ruin's node from shared materials and
## MultiMesh layers (one per layer and range), and the colours below are what they are drawn in.

const NODE_NAME := "Ruins"
const LAYERS := ["RuinStone", "RuinWood", "RuinThatch", "RuinRound"]
const FAR_RANGE := 900.0 ## metres: the chimney and gable are seen from across the island
const FLAT_PARTS := RuinParts.FLAT_PARTS
const NEAR_RANGE := 220.0 ## metres: walls, timbers, props (art bible section 7, props ~160 m; a ruin is bigger)
const CHIMNEY_HEIGHT := RuinParts.CHIMNEY_HEIGHT
const HUT_CHIMNEY_HEIGHT := RuinParts.HUT_CHIMNEY_HEIGHT
const CHAPEL_WALL_HEIGHT := RuinParts.CHAPEL_WALL_HEIGHT
const HUT_LOG := RuinParts.HUT_LOG
const RAG_TWIG_UP := RuinParts.RAG_TWIG_UP
const JETTY_LIFT := RuinParts.JETTY_LIFT
const JETTY_FREEBOARD := RuinParts.JETTY_FREEBOARD
const FORD_STEP := RuinParts.FORD_STEP
const FORD_FREEBOARD := RuinParts.FORD_FREEBOARD
const FORD_PATH_FAR := RuinParts.FORD_PATH_FAR
const KILN_RADIUS := RuinParts.KILN_RADIUS
const POT_KILN_RADIUS := RuinParts.POT_KILN_RADIUS
const WEIR_ARM := RuinParts.WEIR_ARM
const WEIR_REACH := RuinParts.WEIR_REACH
const KILN_COURSE := RuinParts.KILN_COURSE
const SHRINE_PILLAR_BASE := RuinParts.SHRINE_PILLAR_BASE

# Colours: muted naturals from palette.gd (art bible section 2), all under 0.45 saturation.
# Static vars because they are worked out from Palette, which a const can't call.
static var STONE := Palette.ROCK.lightened(0.02) ## field stone walls
static var STONE_DARK := Palette.FIRE_STONE.darkened(0.1) ## the lower courses, damp and old
static var STONE_SOOT := Palette.FIRE_STONE_SOOT ## smoke-blackened stone: the chimney top, the hearth
static var CHAR := Palette.FIRE_CHAR ## burned timber: near soot, never black
static var CHAR_BROWN := Palette.FIRE_LOG.lerp(Palette.FIRE_CHAR, 0.4) ## scorched, not burned through
static var OLD_PLANK := Palette.WORKED_WOOD.lerp(Palette.ROCK, 0.4) ## weathered planks, silvering
static var OLD_TIMBER := OLD_PLANK.darkened(0.15) ## the barn's frame, darker than its planks
static var THATCH_ROT := Palette.SCRUB_DRY.darkened(0.12) ## wet, rotting straw on the barn
static var THATCH_BURNT := Palette.SCRUB_DRY.lerp(Palette.FIRE_CHAR, 0.7) ## the house's fallen, burned thatch
static var CRATE := Palette.WORKED_WOOD.lerp(Palette.BEDROLL, 0.4) ## a nailed crate: weathered pine
static var CHEST := Palette.LEATHER.lerp(Palette.ROCK, 0.3) ## an old oak chest, darker than the crate
static var IRON := Palette.IRON.darkened(0.12) ## bands and hoops: dull, rusting iron
static var SACK := Palette.BEDROLL ## hessian sacking
static var CLOAK := Palette.COAT ## the cloak over the body: dark oiled wool
static var BOOT := Palette.LEATHER_DARK
static var ROPE := Palette.FIBRE
static var CLAY := Palette.BARE_EARTH.lerp(Palette.ROCK, 0.3) ## unglazed offering pots
static var WAX := Palette.LINEN.darkened(0.25) ## old candle stubs, long burned out (no glow)
static var MOSS := Palette.MOSS ## moss on the shrine's damp lower step
static var HUT_LOGS := Palette.TRUNK.lerp(Palette.ROCK, 0.25) ## the hut's walls: bark gone grey with weather
static var SHAKES := Palette.OLD_ASH_BARK.darkened(0.2) ## split-wood roof shingles, dark and wet
static var FRESH_CUT := Palette.WORKED_WOOD.lerp(Palette.ROCK, 0.35) ## split faces and stump tops, greyed a little
static var LIME := STONE.lerp(Palette.LINEN, 0.35).darkened(0.08) ## old limewash on cottage walls, gone grey and patchy
static var DRESSED := STONE.lerp(Palette.LINEN, 0.15).darkened(0.04) ## the chapel's dressed stone: paler, squarer than the cottages'
static var PLASTER := Palette.LINEN.lerp(Palette.ROCK, 0.35).darkened(0.06) ## old lime plaster between a townhouse's timbers, gone grey
static var SOOT_PLASTER := PLASTER.lerp(Palette.FIRE_CHAR, 0.45) ## plaster the fire licked
static var FRAME := Palette.TRUNK.lerp(Palette.FIRE_CHAR, 0.25) ## a townhouse's oak frame: dark, old, not black
static var STREET_EARTH := Palette.BARE_EARTH.lerp(Palette.ROCK, 0.3).darkened(0.12) ## a town street: trodden, damp earth
static var STREET_COBBLE := Palette.BARE_EARTH.lerp(Palette.ROCK, 0.6).darkened(0.08) ## the market place: earth and worn cobbles
static var BELL := Palette.IRON.lerp(Palette.MOSS, 0.4).darkened(0.1) ## the fallen bell: old bronze gone dull green-brown
static var QUARRY_STONE := STONE.lerp(Palette.LINEN, 0.22) ## the quarry's worked face: paler than field stone, the kingdom's walls


## Every part of one ruin in world space (RuinParts.parts), in the colours drawn here. Shared:
## read it, never change it.
static func parts(r: Dictionary) -> Array:
	_sync()
	return RuinParts.parts(r)


## One bridge's parts (RuinParts.bridge_parts), in the colours drawn here.
static func bridge_parts(b: Dictionary) -> Array:
	_sync()
	return RuinParts.bridge_parts(b)


## Hands RuinParts the colours the kit is drawn in (once: it lays its parts out in grey until then).
static func _sync() -> void:
	if RuinParts.coloured:
		return
	RuinParts.use_colours({
			"STONE": STONE, "STONE_DARK": STONE_DARK, "STONE_SOOT": STONE_SOOT, "CHAR": CHAR,
			"CHAR_BROWN": CHAR_BROWN, "OLD_PLANK": OLD_PLANK, "OLD_TIMBER": OLD_TIMBER,
			"THATCH_ROT": THATCH_ROT, "THATCH_BURNT": THATCH_BURNT, "CRATE": CRATE, "CHEST": CHEST,
			"IRON": IRON, "SACK": SACK, "CLOAK": CLOAK, "BOOT": BOOT, "ROPE": ROPE, "CLAY": CLAY,
			"WAX": WAX, "MOSS": MOSS, "HUT_LOGS": HUT_LOGS, "SHAKES": SHAKES, "FRESH_CUT": FRESH_CUT,
			"LIME": LIME, "DRESSED": DRESSED, "PLASTER": PLASTER, "SOOT_PLASTER": SOOT_PLASTER,
			"FRAME": FRAME, "STREET_EARTH": STREET_EARTH, "STREET_COBBLE": STREET_COBBLE, "BELL": BELL,
			"QUARRY_STONE": QUARRY_STONE}, {
			"BARE_EARTH": Palette.BARE_EARTH, "BEDROLL": Palette.BEDROLL, "BONE": Palette.BONE,
			"CLOTH": Palette.CLOTH, "COAT": Palette.COAT, "DRIFTWOOD": Palette.DRIFTWOOD,
			"DRY_GRASS": Palette.DRY_GRASS, "FIBRE": Palette.FIBRE, "FIRE_ASH": Palette.FIRE_ASH,
			"FIRE_CHAR": Palette.FIRE_CHAR, "FIRE_LOG": Palette.FIRE_LOG, "FIRE_STONE": Palette.FIRE_STONE,
			"FIRE_STONE_SOOT": Palette.FIRE_STONE_SOOT, "GRASS": Palette.GRASS,
			"HIDE_FLESH": Palette.HIDE_FLESH, "HIDE_FUR": Palette.HIDE_FUR, "HULL_WOOD": Palette.HULL_WOOD,
			"IRON": Palette.IRON, "IRON_RUST": Palette.IRON_RUST, "LAKEBED": Palette.LAKEBED,
			"LEATHER": Palette.LEATHER, "LEATHER_DARK": Palette.LEATHER_DARK, "LINEN": Palette.LINEN,
			"MAP_HEATH": Palette.MAP_HEATH, "MARSH": Palette.MARSH, "MOSS": Palette.MOSS,
			"MUD": Palette.MUD, "OLD_ASH_BARK": Palette.OLD_ASH_BARK, "PALM_FROND": Palette.PALM_FROND,
			"PEAT": Palette.PEAT, "REED": Palette.REED, "REED_DRY": Palette.REED_DRY,
			"RICH_STONE": Palette.RICH_STONE, "ROCK": Palette.ROCK, "ROPE": Palette.ROPE,
			"SAILCLOTH": Palette.SAILCLOTH, "SCRUB_DRY": Palette.SCRUB_DRY,
			"SCRUB_LEAF": Palette.SCRUB_LEAF, "SOOT": Palette.SOOT, "TRUNK": Palette.TRUNK,
			"WATER": Palette.WATER, "WOOL": Palette.WOOL, "WORKED_WOOD": Palette.WORKED_WOOD})


## Pieces of the kit the world's other dressing and the tests build with (RuinParts).
static func _along(d: Vector3) -> Basis:
	_sync()
	return RuinParts._along(d)


static func _roll_parts(r: Dictionary) -> Array:
	_sync()
	return RuinParts._roll_parts(r)


static func _wellhead(out: Array, r: Dictionary, piece: Dictionary) -> void:
	_sync()
	RuinParts._wellhead(out, r, piece)


## {"<layer>" or "<layer>Far": Array of [Transform3D, Color]}, only the ones with parts.
static func layout(r: Dictionary) -> Dictionary:
	var layers := {}
	for part in parts(r):
		if part.has("spin"):
			continue # drawn on its own turning node (spin_layout)
		var key: String = part.layer + ("Far" if part.far else "")
		if not layers.has(key):
			layers[key] = []
		layers[key].append([part.xform, part.color])
	return layers


## A ruin's turning parts (a windmill's sails), grouped by what they turn about: Array of
## {pivot, axis, seed, layers}, with each layer's [xform, color] relative to the pivot.
static func spin_layout(r: Dictionary) -> Array:
	var groups := {}
	for part in parts(r):
		if not part.has("spin"):
			continue
		var sp: Dictionary = part.spin
		var k := str(sp.pivot)
		if not groups.has(k):
			groups[k] = {"pivot": sp.pivot, "axis": sp.axis, "seed": int(sp.seed), "layers": {}}
		var key: String = part.layer + ("Far" if part.far else "")
		var layers: Dictionary = groups[k].layers
		if not layers.has(key):
			layers[key] = []
		var xf: Transform3D = part.xform
		layers[key].append([Transform3D(xf.basis, xf.origin - (sp.pivot as Vector3)), part.color])
	return groups.values()


## The "Ruins" node the client adds to the world: every set piece on the map (none on Ashgrove),
## and from generator v4 the bridges where roads cross rivers ("Bridges"). Drawn from
## `world_plan()`, so a returning player's ruins come out of WorldCache's file, not a re-roll.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = NODE_NAME
	var p := world_plan()
	var meshes := _meshes() # one set for every ruin (they were baked again for each)
	for rp in p.ruins:
		root.add_child(_build_planned(rp, meshes))
	# One node per bridge, like a ruin: visibility ranges count from each one's own bounds.
	var bridges: Array = p.bridges
	if not bridges.is_empty():
		var node := Node3D.new()
		node.name = "Bridges"
		for i in bridges.size():
			var one := Node3D.new()
			one.name = "Bridge%d" % i
			for key in bridges[i]:
				var mmi := Chunks._multimesh_of(meshes[key], bridges[i][key], Emberlight.material("solid"))
				mmi.name = key
				mmi.visibility_range_end = FAR_RANGE
				mmi.visibility_range_end_margin = 20.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				one.add_child(mmi)
			node.add_child(one)
		root.add_child(node)
	return root


## One ruin's node ("Ruin<id>"), or null for a kind without a set piece.
static func build_ruin(r: Dictionary) -> Node3D:
	if not RuinLayout.has_plan(str(r.kind)):
		return null
	return _build_planned(ruin_plan(r), _meshes())


## One ruin's draw as plain data: {id, kind, layers: {"<layer>" or "<layer>Far": instance
## buffer}, spins: [{pivot, axis, seed, layers}]}. The buffers are `Chunks.instance_buffer`'s
## (world space, colours linear), what `_multimesh` used to fill instance by instance.
static func ruin_plan(r: Dictionary) -> Dictionary:
	var layers := {}
	var lay := layout(r)
	for key in lay:
		layers[key] = Chunks.instance_buffer(lay[key])
	var spins: Array = []
	for group in spin_layout(r):
		var g := {}
		for key in group.layers:
			g[key] = Chunks.instance_buffer(group.layers[key])
		spins.append({"pivot": group.pivot, "axis": group.axis, "seed": int(group.seed), "layers": g})
	return {"id": int(r.id), "kind": str(r.kind), "layers": layers, "spins": spins}


static func _build_planned(rp: Dictionary, meshes: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Ruin%d" % int(rp.id)
	root.set_meta("kind", str(rp.kind))
	for key in rp.layers:
		root.add_child(_planned_layer(key, meshes, rp.layers[key]))
	for group in rp.spins:
		var sails := MillSails.new()
		sails.name = "MillSails"
		sails.position = group.pivot
		sails.axis = (group.axis as Vector3).normalized()
		sails.phase = float(int(group.seed) % 997) * 0.37
		for key in group.layers:
			sails.add_child(_planned_layer(key, meshes, group.layers[key]))
		root.add_child(sails)
	return root


static func _planned_layer(key: String, meshes: Dictionary, buf: PackedFloat32Array) -> MultiMeshInstance3D:
	var mmi := Chunks._multimesh_of(meshes[key.trim_suffix("Far")], buf, Emberlight.material("solid"))
	mmi.name = key
	mmi.visibility_range_end = FAR_RANGE if key.ends_with("Far") else NEAR_RANGE
	mmi.visibility_range_end_margin = 20.0
	# No fade: with FADE_SELF a layer vanished whenever the camera stood inside its bounds
	# (walk into a village and only its shadows stayed), so a ruin just pops at its range.
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	return mmi


## Every set piece's and bridge's draw as plain data, ready to build: {ruins: [ruin_plan, in
## Ruins.all() order, kinds with a set piece only], bridges: [{layer: instance buffer}]}.
## Laying every ruin out (RuinParts) was about 0.25 s of a v4 return landing on a 3 km island
## (Basics 3); a big island keeps this in WorldCache's file instead.
static func plan() -> Dictionary:
	var ruins: Array = []
	for r in Ruins.all():
		if RuinLayout.has_plan(str(r.kind)):
			ruins.append(ruin_plan(r))
	var bridges: Array = []
	for b in WorldGen.bridges():
		var layers := {}
		for part in bridge_parts(b):
			if not layers.has(part.layer):
				layers[part.layer] = []
			layers[part.layer].append([part.xform, part.color])
		var bufs := {}
		for key in layers:
			bufs[key] = Chunks.instance_buffer(layers[key])
		bridges.append(bufs)
	return {"ruins": ruins, "bridges": bridges}


static var _world_plan := {}
static var _world_plan_for: Variant = null ## the WorldGen.config() the plan was made for


## The plan of the world in force (`plan`), worked out once per world, or read back from
## WorldCache's file with `set_world_plan`. Ruins and bridges come from the world's config
## alone (its layout), so a new config plans again.
static func world_plan() -> Dictionary:
	if _world_plan.is_empty() or _world_plan_for != WorldGen.config():
		_world_plan = plan()
		_world_plan_for = WorldGen.config()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now. False (and nothing
## changed) unless it fits (`plan_fits`).
static func set_world_plan(p: Variant) -> bool:
	if not plan_fits(p):
		return false
	_world_plan = p
	_world_plan_for = WorldGen.config()
	return true


## Whether `p` is a whole plan for the world in force: one entry per set piece, in order with
## matching ids and kinds, one per bridge, every layer a whole instance buffer on a mesh the kit
## has (a cheap check, not a re-roll: the file's key already says the same code made it).
static func plan_fits(p: Variant) -> bool:
	if not p is Dictionary or not p.get("ruins") is Array or not p.get("bridges") is Array:
		return false
	var want: Array = []
	for r in Ruins.all():
		if RuinLayout.has_plan(str(r.kind)):
			want.append(r)
	var ruins: Array = p.ruins
	if ruins.size() != want.size() or (p.bridges as Array).size() != WorldGen.bridges().size():
		return false
	for i in ruins.size():
		var rp: Variant = ruins[i]
		if not rp is Dictionary or rp.get("id") != int(want[i].id) or rp.get("kind") != str(want[i].kind):
			return false
		if not _layers_ok(rp.get("layers")) or not rp.get("spins") is Array:
			return false
		for g in rp.spins:
			if not g is Dictionary or not g.get("pivot") is Vector3 or not g.get("axis") is Vector3:
				return false
			if not g.get("seed") is int or not _layers_ok(g.get("layers")):
				return false
	for b in p.bridges:
		if not _layers_ok(b):
			return false
	return true


static func _layers_ok(layers: Variant) -> bool:
	if not layers is Dictionary:
		return false
	for key in layers:
		if not key is String or not MESH_LAYERS.has((key as String).trim_suffix("Far")):
			return false
		var buf: Variant = layers[key]
		if not buf is PackedFloat32Array or (buf as PackedFloat32Array).size() % 16 != 0:
			return false
	return true


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = null


# --- parts ------------------------------------------------------------------------------

const MESH_LAYERS := ["RuinStone", "RuinWood", "RuinThatch", "RuinRound"] ## the meshes `_meshes` makes


static func _meshes() -> Dictionary:
	var box := BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	# Baked like the rest of the world: darker toward each part's foot (art bible section 2).
	return {"RuinStone": Emberlight.bake(box, 0.35, 1.4), "RuinWood": Emberlight.bake(box, 0.25),
		"RuinThatch": Emberlight.bake(box, 0.3), "RuinRound": Emberlight.bake(cyl, 0.25)}


# --- the old battlefield (v4) ------------------------------------------------------------
